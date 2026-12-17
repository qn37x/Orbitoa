import Foundation
import SwiftData
import XCTest

@testable import OrbitoaApp

final class CalendarsCustomFeedBoundaryTests: XCTestCase {
    private var suiteName: String = ""

    override func setUp() {
        super.setUp()
        suiteName = "group.com.orbitoa.customfeed.\(UUID().uuidString)"
    }

    override func tearDown() {
        if !suiteName.isEmpty {
            UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName)
        }
        suiteName = ""
        super.tearDown()
    }

    @MainActor
    func testAddCustomCalendarDefaultsColorNormalizationAndProviderSeparation() throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let viewModel = CalendarsViewModel(
            appleClient: MockAppleCalendarClient(),
            googleClient: MockGoogleCalendarClient(),
            sharedDefaults: OrbitoaSharedDefaults(suiteName: suiteName)
        )

        viewModel.isShowingAddCalendarSheet = true
        let appleAdded = viewModel.addCustomCalendar(
            draft: CustomCalendarDraft(
                title: "  Studio  ",
                provider: .appleEventKit,
                accountEmail: "   ",
                colorHex: "not-hex",
                isVisibleInTimeline: true
            ),
            in: context
        )
        XCTAssertTrue(appleAdded)
        XCTAssertFalse(viewModel.isShowingAddCalendarSheet)
        XCTAssertEqual(viewModel.statusMessage, "Added Studio to your calendars.")

        let googleAdded = viewModel.addCustomCalendar(
            draft: CustomCalendarDraft(
                title: "Studio",
                provider: .googleCalendar,
                accountEmail: "",
                colorHex: "#47c983",
                isVisibleInTimeline: true
            ),
            in: context
        )
        XCTAssertTrue(googleAdded)

        let dupWhitespace = viewModel.addCustomCalendar(
            draft: CustomCalendarDraft(
                title: "  Studio ",
                provider: .appleEventKit,
                accountEmail: "iCloud"
            ),
            in: context
        )
        XCTAssertFalse(dupWhitespace)
        XCTAssertEqual(
            viewModel.errorMessage,
            "A calendar feed with that name and account already exists."
        )

        let saved = try context.fetch(FetchDescriptor<CalendarConnection>())
        XCTAssertEqual(saved.count, 2)
        let appleFeed = saved.first(where: { $0.provider == .appleEventKit })
        let googleFeed = saved.first(where: { $0.provider == .googleCalendar })
        XCTAssertEqual(appleFeed?.accountEmail, "iCloud")
        XCTAssertEqual(appleFeed?.colorHex, "#8B78FF")
        XCTAssertEqual(appleFeed?.isEnabled, true)
        XCTAssertNil(appleFeed?.lastSyncedAt)
        XCTAssertEqual(googleFeed?.accountEmail, "personal@gmail.com")
        XCTAssertEqual(googleFeed?.colorHex, "#47C983")

        let trophies = try context.fetch(FetchDescriptor<TrophyRecord>())
        XCTAssertEqual(trophies.first(where: { $0.kind == .calendarPro })?.isUnlocked, true)
    }

    @MainActor
    func testToggleRemoveStatusMessagesAndDisconnectEmailIsolation() async throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let google = MockGoogleCalendarClient()
        let viewModel = CalendarsViewModel(
            appleClient: MockAppleCalendarClient(),
            googleClient: google,
            sharedDefaults: OrbitoaSharedDefaults(suiteName: suiteName)
        )

        let appleConn = CalendarConnection(
            provider: .appleEventKit, accountEmail: "alex@icloud.com",
            calendarIdentifier: "a-1", calendarTitle: "Home"
        )
        let googleA = CalendarConnection(
            provider: .googleCalendar, accountEmail: "a@gmail.com",
            calendarIdentifier: "g-a", calendarTitle: "Work A"
        )
        let googleB = CalendarConnection(
            provider: .googleCalendar, accountEmail: "b@gmail.com",
            calendarIdentifier: "g-b", calendarTitle: "Work B"
        )
        context.insert(appleConn)
        context.insert(googleA)
        context.insert(googleB)
        try context.save()

        viewModel.toggleEnabled(appleConn, in: context)
        XCTAssertEqual(viewModel.statusMessage, "Home paused.")
        viewModel.toggleEnabled(appleConn, in: context)
        XCTAssertEqual(viewModel.statusMessage, "Home enabled.")

        viewModel.toggleTimelineVisibility(appleConn, in: context)
        XCTAssertEqual(viewModel.statusMessage, "Home hidden from Today.")
        viewModel.toggleTimelineVisibility(appleConn, in: context)
        XCTAssertEqual(viewModel.statusMessage, "Home shown on Today.")

        viewModel.removeConnection(appleConn, in: context)
        XCTAssertEqual(viewModel.statusMessage, "Removed Home.")
        await Task.yield()
        XCTAssertTrue(google.disconnectedEmails.isEmpty)

        viewModel.removeConnection(googleA, in: context)
        XCTAssertEqual(viewModel.statusMessage, "Removed Work A.")
        try await waitForDisconnectedEmails(["a@gmail.com"], on: google)
        XCTAssertEqual(google.disconnectedEmails, ["a@gmail.com"])
    }

    @MainActor
    private func waitForDisconnectedEmails(
        _ expected: [String],
        on client: MockGoogleCalendarClient,
        maxAttempts: Int = 50
    ) async throws {
        for _ in 0..<maxAttempts {
            if client.disconnectedEmails == expected {
                return
            }
            try await Task.sleep(for: .milliseconds(10))
        }
    }
}
