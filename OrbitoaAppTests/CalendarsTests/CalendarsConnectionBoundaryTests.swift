import Foundation
import SwiftData
import XCTest

@testable import OrbitoaApp

private enum ConnectionTestError: LocalizedError {
    case boom

    var errorDescription: String? { "Boom" }
}

@MainActor
private final class BusyFlagBox {
    var value = false
}

private final class ProbeAppleClient: AppleCalendarClientProtocol, @unchecked Sendable {
    private let lock = NSLock()
    var status: CalendarAuthorizationStatus = .notDetermined
    var nextStatusAfterRequest: CalendarAuthorizationStatus?
    var accessResult: Result<Bool, Error> = .success(true)
    var calendarsResult: Result<[ExternalCalendarDescriptor], Error> = .success([])
    var onRequestAccess: (@MainActor @Sendable () -> Void)?

    func authorizationStatus() -> CalendarAuthorizationStatus {
        lock.withLock { status }
    }

    func requestFullAccess() async throws -> Bool {
        let hook = lock.withLock { onRequestAccess }
        if let hook {
            await MainActor.run { hook() }
        }
        return try lock.withLock {
            let granted = try accessResult.get()
            status = nextStatusAfterRequest ?? (granted ? .authorized : .denied)
            return granted
        }
    }

    func fetchCalendars() async throws -> [ExternalCalendarDescriptor] {
        try lock.withLock { try calendarsResult.get() }
    }

    func fetchEvents(
        calendarIDs: [String],
        from start: Date,
        to end: Date
    ) async throws -> [ExternalCalendarEvent] {
        []
    }
}

private final class ProbeGoogleClient: GoogleCalendarClientProtocol, @unchecked Sendable {
    private let lock = NSLock()
    var connectResult: Result<[ExternalCalendarDescriptor], Error> = .success([])
    var onConnect: (@MainActor @Sendable () -> Void)?
    private(set) var connectCalls: [String] = []
    private(set) var disconnectedEmails: [String] = []

    func connectAccount(email: String) async throws -> [ExternalCalendarDescriptor] {
        let hook = lock.withLock { onConnect }
        if let hook {
            await MainActor.run { hook() }
        }
        return try lock.withLock {
            connectCalls.append(email)
            return try connectResult.get()
        }
    }

    func fetchEvents(
        accountEmail: String,
        calendarIDs: [String],
        from start: Date,
        to end: Date
    ) async throws -> [ExternalCalendarEvent] {
        []
    }

    func disconnectAccount(email: String) async {
        lock.withLock { disconnectedEmails.append(email) }
    }
}

final class CalendarsConnectionBoundaryTests: XCTestCase {
    private var suiteName: String = ""

    override func setUp() {
        super.setUp()
        suiteName = "group.com.orbitoa.connboundary.\(UUID().uuidString)"
    }

    override func tearDown() {
        if !suiteName.isEmpty {
            UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName)
        }
        suiteName = ""
        super.tearDown()
    }

    @MainActor
    func testRefreshStatusIsBusyLifecycleAndAppleStatusMessages() async throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let apple = ProbeAppleClient()
        let viewModel = CalendarsViewModel(
            appleClient: apple,
            googleClient: ProbeGoogleClient(),
            sharedDefaults: OrbitoaSharedDefaults(suiteName: suiteName)
        )

        XCTAssertEqual(viewModel.appleStatus, .notDetermined)
        apple.status = .restricted
        viewModel.refreshAppleAuthorizationStatus()
        XCTAssertEqual(viewModel.appleStatus, .restricted)

        let busyBox = BusyFlagBox()
        apple.onRequestAccess = { busyBox.value = viewModel.isBusy }
        apple.accessResult = .success(true)
        apple.nextStatusAfterRequest = .authorized
        apple.calendarsResult = .success([])
        viewModel.errorMessage = "Stale error"
        viewModel.statusMessage = "Stale status"

        await viewModel.connectAppleCalendar(in: context)
        XCTAssertTrue(busyBox.value)
        XCTAssertFalse(viewModel.isBusy)
        XCTAssertNil(viewModel.errorMessage)
        XCTAssertEqual(
            viewModel.statusMessage,
            "Apple Calendar access granted. No event calendars were found."
        )

        apple.calendarsResult = .success([
            ExternalCalendarDescriptor(
                id: "a-1", provider: .appleEventKit, accountEmail: "alex@icloud.com", title: "Home"
            )
        ])
        await viewModel.connectAppleCalendar(in: context)
        XCTAssertEqual(viewModel.statusMessage, "Connected 1 Apple calendar.")

        apple.calendarsResult = .success([
            ExternalCalendarDescriptor(
                id: "a-1", provider: .appleEventKit, accountEmail: "alex@icloud.com", title: "Home"
            ),
            ExternalCalendarDescriptor(
                id: "a-2", provider: .appleEventKit, accountEmail: "alex@icloud.com", title: "Work"
            )
        ])
        await viewModel.connectAppleCalendar(in: context)
        XCTAssertEqual(viewModel.statusMessage, "Connected 2 Apple calendars.")
    }

    @MainActor
    func testAppleRestrictedDenialAndFetchCalendarsFailure() async throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let apple = ProbeAppleClient()
        apple.accessResult = .success(false)
        apple.nextStatusAfterRequest = .restricted

        let viewModel = CalendarsViewModel(
            appleClient: apple,
            googleClient: ProbeGoogleClient(),
            sharedDefaults: OrbitoaSharedDefaults(suiteName: suiteName)
        )

        await viewModel.connectAppleCalendar(in: context)
        XCTAssertEqual(viewModel.appleStatus, .restricted)
        XCTAssertEqual(
            viewModel.errorMessage,
            "Apple Calendar access was not granted. Enable access in Settings to overlay events."
        )
        XCTAssertFalse(viewModel.isBusy)

        apple.accessResult = .success(true)
        apple.nextStatusAfterRequest = .authorized
        apple.calendarsResult = .failure(CalendarClientError.permissionDenied)
        await viewModel.connectAppleCalendar(in: context)
        XCTAssertEqual(viewModel.errorMessage, CalendarClientError.permissionDenied.localizedDescription)
        XCTAssertFalse(viewModel.isBusy)
        XCTAssertTrue(try context.fetch(FetchDescriptor<CalendarConnection>()).isEmpty)
        XCTAssertTrue(try context.fetch(FetchDescriptor<TrophyRecord>()).isEmpty)
    }

    @MainActor
    func testUpsertPreservesFlagsAndTrophyUnlockHandlesExistingAndUnlockedRecords() async throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let syncDate = Date(timeIntervalSince1970: 1_700_000_500)
        let earlierDate = Date(timeIntervalSince1970: 1_699_000_000)

        let existingConn = CalendarConnection(
            provider: .appleEventKit,
            accountEmail: "old@icloud.com",
            calendarIdentifier: "shared-cal",
            calendarTitle: "Old Title",
            colorHex: "#8B78FF",
            isEnabled: false,
            isVisibleInTimeline: false,
            lastSyncedAt: earlierDate
        )
        let lockedTrophy = TrophyRecord(kind: .calendarPro, progressCount: 0, isUnlocked: false)
        context.insert(existingConn)
        context.insert(lockedTrophy)
        try context.save()

        let apple = ProbeAppleClient()
        apple.calendarsResult = .success([
            ExternalCalendarDescriptor(
                id: "shared-cal", provider: .appleEventKit, accountEmail: "new@icloud.com",
                title: "New Title", colorHex: "#47c983"
            )
        ])
        let google = ProbeGoogleClient()
        google.connectResult = .success([
            ExternalCalendarDescriptor(
                id: "shared-cal", provider: .googleCalendar, accountEmail: "alex@gmail.com",
                title: "Google Same ID", colorHex: "#5b8cff"
            )
        ])

        let viewModel = CalendarsViewModel(
            appleClient: apple,
            googleClient: google,
            sharedDefaults: OrbitoaSharedDefaults(suiteName: suiteName),
            now: { syncDate }
        )

        await viewModel.connectAppleCalendar(in: context)
        XCTAssertEqual(existingConn.accountEmail, "new@icloud.com")
        XCTAssertEqual(existingConn.calendarTitle, "New Title")
        XCTAssertEqual(existingConn.colorHex, "#47C983")
        XCTAssertFalse(existingConn.isEnabled)
        XCTAssertFalse(existingConn.isVisibleInTimeline)
        XCTAssertEqual(existingConn.lastSyncedAt, earlierDate)

        let trophies = try context.fetch(FetchDescriptor<TrophyRecord>())
        XCTAssertEqual(trophies.count, 1)
        XCTAssertTrue(lockedTrophy.isUnlocked)
        XCTAssertEqual(lockedTrophy.progressCount, 1)
        XCTAssertEqual(lockedTrophy.unlockedAt, syncDate)

        let connected = await viewModel.connectGoogleCalendar(email: "alex@gmail.com", in: context)
        XCTAssertTrue(connected)
        XCTAssertEqual(try context.fetch(FetchDescriptor<CalendarConnection>()).count, 2)
        XCTAssertEqual(try context.fetch(FetchDescriptor<TrophyRecord>()).count, 1)
        XCTAssertEqual(lockedTrophy.progressCount, 1)
        XCTAssertEqual(lockedTrophy.unlockedAt, syncDate)
    }

    @MainActor
    func testGoogleConnectValidationSheetClosureAndGenericError() async throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let google = ProbeGoogleClient()
        let busyBox = BusyFlagBox()
        let viewModel = CalendarsViewModel(
            appleClient: ProbeAppleClient(),
            googleClient: google,
            sharedDefaults: OrbitoaSharedDefaults(suiteName: suiteName)
        )
        google.onConnect = { busyBox.value = viewModel.isBusy }

        viewModel.isShowingGoogleSheet = true
        let emptyResult = await viewModel.connectGoogleCalendar(email: "   ", in: context)
        XCTAssertFalse(emptyResult)
        XCTAssertEqual(viewModel.errorMessage, AuthEmailValidationError.empty.message)
        XCTAssertTrue(google.connectCalls.isEmpty)
        XCTAssertTrue(viewModel.isShowingGoogleSheet)

        google.connectResult = .failure(ConnectionTestError.boom)
        let genericFail = await viewModel.connectGoogleCalendar(email: "alex@gmail.com", in: context)
        XCTAssertFalse(genericFail)
        XCTAssertEqual(viewModel.errorMessage, "Boom")
        XCTAssertTrue(viewModel.isShowingGoogleSheet)
        XCTAssertFalse(viewModel.isBusy)

        google.connectResult = .success([])
        let success = await viewModel.connectGoogleCalendar(email: " Alex@Gmail.com ", in: context)
        XCTAssertTrue(success)
        XCTAssertTrue(busyBox.value)
        XCTAssertFalse(viewModel.isBusy)
        XCTAssertFalse(viewModel.isShowingGoogleSheet)
        XCTAssertEqual(viewModel.statusMessage, "Connected Google Calendar for alex@gmail.com.")
    }
}
