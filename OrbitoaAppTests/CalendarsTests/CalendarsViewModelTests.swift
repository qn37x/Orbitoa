import Foundation
import SwiftData
import XCTest

@testable import OrbitoaApp

final class MockAppleCalendarClient: AppleCalendarClientProtocol, @unchecked Sendable {
    private let lock = NSLock()
    var status: CalendarAuthorizationStatus = .notDetermined
    var accessResult: Result<Bool, Error> = .success(true)
    var calendarsResult: Result<[ExternalCalendarDescriptor], Error> = .success([])
    var eventsResult: Result<[ExternalCalendarEvent], Error> = .success([])
    private(set) var fetchEventsCallCount = 0

    func authorizationStatus() -> CalendarAuthorizationStatus {
        lock.withLock { status }
    }

    func requestFullAccess() async throws -> Bool {
        try lock.withLock {
            let granted = try accessResult.get()
            status = granted ? .authorized : .denied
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
        try lock.withLock {
            fetchEventsCallCount += 1
            return try eventsResult.get()
        }
    }
}

final class MockGoogleCalendarClient: GoogleCalendarClientProtocol, @unchecked Sendable {
    private let lock = NSLock()
    var connectResult: Result<[ExternalCalendarDescriptor], Error> = .success([])
    var eventsResult: Result<[ExternalCalendarEvent], Error> = .success([])
    private(set) var connectedEmails: [String] = []
    private(set) var disconnectedEmails: [String] = []

    func connectAccount(email: String) async throws -> [ExternalCalendarDescriptor] {
        try lock.withLock {
            connectedEmails.append(email)
            return try connectResult.get()
        }
    }

    func fetchEvents(
        accountEmail: String,
        calendarIDs: [String],
        from start: Date,
        to end: Date
    ) async throws -> [ExternalCalendarEvent] {
        try lock.withLock { try eventsResult.get() }
    }

    func disconnectAccount(email: String) async {
        lock.withLock {
            disconnectedEmails.append(email)
        }
    }
}

final class CalendarsViewModelTests: XCTestCase {
    private var suiteName: String = ""

    override func setUp() {
        super.setUp()
        suiteName = "group.com.orbitoa.calendartests.\(UUID().uuidString)"
    }

    override func tearDown() {
        if !suiteName.isEmpty {
            UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName)
        }
        suiteName = ""
        super.tearDown()
    }

    @MainActor
    func testConnectAppleCalendarGrantedPersistsFeedsPreventsDuplicatesAndUnlocksTrophy() async throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let appleMock = MockAppleCalendarClient()
        appleMock.accessResult = .success(true)
        appleMock.calendarsResult = .success([
            ExternalCalendarDescriptor(
                id: "apple-1", provider: .appleEventKit, accountEmail: "alex@icloud.com",
                title: "Home", colorHex: "#8B78FF", isPrimary: true
            ),
            ExternalCalendarDescriptor(
                id: "apple-2", provider: .appleEventKit, accountEmail: "alex@icloud.com",
                title: "Errands", colorHex: "#47C983", isPrimary: false
            )
        ])

        let viewModel = CalendarsViewModel(
            appleClient: appleMock,
            googleClient: MockGoogleCalendarClient(),
            sharedDefaults: OrbitoaSharedDefaults(suiteName: suiteName)
        )

        await viewModel.connectAppleCalendar(in: context)
        XCTAssertEqual(viewModel.appleStatus, .authorized)
        XCTAssertEqual(viewModel.discoveredAppleCalendars.count, 2)
        XCTAssertNil(viewModel.errorMessage)
        XCTAssertFalse(viewModel.isBusy)

        let connections = try context.fetch(FetchDescriptor<CalendarConnection>())
        XCTAssertEqual(connections.count, 2)

        let trophies = try context.fetch(FetchDescriptor<TrophyRecord>())
        let calendarPro = try XCTUnwrap(trophies.first(where: { $0.kind == .calendarPro }))
        XCTAssertTrue(calendarPro.isUnlocked)

        appleMock.calendarsResult = .success([
            ExternalCalendarDescriptor(
                id: "apple-1", provider: .appleEventKit, accountEmail: "alex@icloud.com",
                title: "Home Updated", colorHex: "#5B8CFF", isPrimary: true
            )
        ])
        await viewModel.connectAppleCalendar(in: context)
        let afterReconnect = try context.fetch(FetchDescriptor<CalendarConnection>())
        XCTAssertEqual(afterReconnect.count, 2)
        XCTAssertEqual(afterReconnect.first(where: { $0.calendarIdentifier == "apple-1" })?.calendarTitle, "Home Updated")
    }

    @MainActor
    func testConnectAppleCalendarDeniedAndFailureHandleGracefully() async throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let appleMock = MockAppleCalendarClient()
        appleMock.accessResult = .success(false)

        let viewModel = CalendarsViewModel(
            appleClient: appleMock,
            googleClient: MockGoogleCalendarClient(),
            sharedDefaults: OrbitoaSharedDefaults(suiteName: suiteName)
        )

        await viewModel.connectAppleCalendar(in: context)
        XCTAssertEqual(viewModel.appleStatus, .denied)
        XCTAssertNotNil(viewModel.errorMessage)
        XCTAssertTrue(try context.fetch(FetchDescriptor<CalendarConnection>()).isEmpty)
        XCTAssertTrue(try context.fetch(FetchDescriptor<TrophyRecord>()).isEmpty)

        appleMock.accessResult = .failure(CalendarClientError.providerUnavailable)
        await viewModel.connectAppleCalendar(in: context)
        XCTAssertEqual(viewModel.errorMessage, CalendarClientError.providerUnavailable.localizedDescription)
        XCTAssertFalse(viewModel.isBusy)
    }

    @MainActor
    func testConnectGoogleCalendarValidInvalidAndErrorPaths() async throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let googleClient = LocalGoogleCalendarClient()
        let viewModel = CalendarsViewModel(
            appleClient: MockAppleCalendarClient(),
            googleClient: googleClient,
            sharedDefaults: OrbitoaSharedDefaults(suiteName: suiteName)
        )

        let invalidResult = await viewModel.connectGoogleCalendar(email: "bad-email", in: context)
        XCTAssertFalse(invalidResult)
        XCTAssertNotNil(viewModel.errorMessage)
        XCTAssertTrue(try context.fetch(FetchDescriptor<CalendarConnection>()).isEmpty)

        let validResult = await viewModel.connectGoogleCalendar(email: " Alex@Gmail.com ", in: context)
        XCTAssertTrue(validResult)
        XCTAssertNil(viewModel.errorMessage)
        XCTAssertEqual(viewModel.googleEmailInput, "alex@gmail.com")
        XCTAssertEqual(viewModel.discoveredGoogleCalendars.count, 3)

        let saved = try context.fetch(FetchDescriptor<CalendarConnection>())
        XCTAssertEqual(saved.count, 3)

        let trophies = try context.fetch(FetchDescriptor<TrophyRecord>())
        XCTAssertEqual(trophies.first(where: { $0.kind == .calendarPro })?.isUnlocked, true)

        let secondResult = await viewModel.connectGoogleCalendar(email: "alex@gmail.com", in: context)
        XCTAssertTrue(secondResult)
        XCTAssertEqual(try context.fetch(FetchDescriptor<CalendarConnection>()).count, 3)

        let failingMock = MockGoogleCalendarClient()
        failingMock.connectResult = .failure(CalendarClientError.syncFailed("Offline"))
        let failingVM = CalendarsViewModel(
            appleClient: MockAppleCalendarClient(),
            googleClient: failingMock,
            sharedDefaults: OrbitoaSharedDefaults(suiteName: suiteName)
        )
        let errorResult = await failingVM.connectGoogleCalendar(email: "alex@gmail.com", in: context)
        XCTAssertFalse(errorResult)
        XCTAssertEqual(failingVM.errorMessage, "Offline")
    }

    @MainActor
    func testAddCustomCalendarValidationSuccessAndDuplicatePrevention() throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let viewModel = CalendarsViewModel(
            appleClient: MockAppleCalendarClient(),
            googleClient: MockGoogleCalendarClient(),
            sharedDefaults: OrbitoaSharedDefaults(suiteName: suiteName)
        )

        let emptyTitle = viewModel.addCustomCalendar(
            draft: CustomCalendarDraft(title: "   ", provider: .appleEventKit, accountEmail: ""),
            in: context
        )
        XCTAssertFalse(emptyTitle)
        XCTAssertNotNil(viewModel.errorMessage)

        let badEmail = viewModel.addCustomCalendar(
            draft: CustomCalendarDraft(title: "Studio", provider: .googleCalendar, accountEmail: "invalid"),
            in: context
        )
        XCTAssertFalse(badEmail)
        XCTAssertNotNil(viewModel.errorMessage)

        let added = viewModel.addCustomCalendar(
            draft: CustomCalendarDraft(
                title: "Studio Schedule",
                provider: .appleEventKit,
                accountEmail: "Alex@iCloud.com",
                colorHex: "#47c983",
                isVisibleInTimeline: false
            ),
            in: context
        )
        XCTAssertTrue(added)
        XCTAssertNil(viewModel.errorMessage)

        let connections = try context.fetch(FetchDescriptor<CalendarConnection>())
        XCTAssertEqual(connections.count, 1)
        XCTAssertEqual(connections.first?.colorHex, "#47C983")
        XCTAssertEqual(connections.first?.isVisibleInTimeline, false)

        let duplicate = viewModel.addCustomCalendar(
            draft: CustomCalendarDraft(
                title: "Studio Schedule",
                provider: .appleEventKit,
                accountEmail: "alex@icloud.com"
            ),
            in: context
        )
        XCTAssertFalse(duplicate)
        XCTAssertEqual(try context.fetch(FetchDescriptor<CalendarConnection>()).count, 1)
    }
}
