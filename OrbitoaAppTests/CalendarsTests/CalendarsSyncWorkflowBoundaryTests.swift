import Foundation
import SwiftData
import XCTest

@testable import OrbitoaApp

private final class MultiAccountGoogleStub: GoogleCalendarClientProtocol, @unchecked Sendable {
    private let lock = NSLock()
    var eventsByEmail: [String: Result<[ExternalCalendarEvent], Error>] = [:]
    private(set) var fetchRequests: [(email: String, ids: [String])] = []

    func connectAccount(email: String) async throws -> [ExternalCalendarDescriptor] {
        []
    }

    func fetchEvents(
        accountEmail: String,
        calendarIDs: [String],
        from start: Date,
        to end: Date
    ) async throws -> [ExternalCalendarEvent] {
        try lock.withLock {
            fetchRequests.append((email: accountEmail, ids: calendarIDs.sorted()))
            return try (eventsByEmail[accountEmail] ?? .success([])).get()
        }
    }

    func disconnectAccount(email: String) async {}
}

final class CalendarsSyncWorkflowBoundaryTests: XCTestCase {
    private var suiteName: String = ""

    private var utcCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        return calendar
    }

    override func setUp() {
        super.setUp()
        suiteName = "group.com.orbitoa.syncworkflow.\(UUID().uuidString)"
    }

    override func tearDown() {
        if !suiteName.isEmpty {
            UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName)
        }
        suiteName = ""
        super.tearDown()
    }

    @MainActor
    func testSyncVisibleCalendarsDisabledOnlyMultiGoogleAndInsertedFields() async throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let calendar = utcCalendar
        let syncNow = Date(timeIntervalSince1970: 1_700_000_500)
        let dayStart = calendar.startOfDay(for: syncNow)
        let tenAM = try XCTUnwrap(calendar.date(bySettingHour: 10, minute: 0, second: 0, of: dayStart))

        let apple = MockAppleCalendarClient()
        let google = MultiAccountGoogleStub()
        let viewModel = CalendarsViewModel(
            appleClient: apple,
            googleClient: google,
            sharedDefaults: OrbitoaSharedDefaults(suiteName: suiteName),
            calendar: calendar,
            now: { syncNow }
        )

        let disabledApple = CalendarConnection(
            provider: .appleEventKit, accountEmail: "alex@icloud.com",
            calendarIdentifier: "a-off", calendarTitle: "Paused", isEnabled: false, isVisibleInTimeline: true
        )
        context.insert(disabledApple)
        try context.save()

        let emptySummary = await viewModel.syncVisibleCalendars(for: dayStart, in: context)
        XCTAssertEqual(emptySummary.syncedAt, syncNow)
        XCTAssertEqual(apple.fetchEventsCallCount, 0)
        XCTAssertEqual(viewModel.statusMessage, "No visible calendars enabled for sync.")

        let googleOne = CalendarConnection(
            provider: .googleCalendar, accountEmail: "one@gmail.com",
            calendarIdentifier: "g-1", calendarTitle: "One", colorHex: "#47C983"
        )
        let googleTwo = CalendarConnection(
            provider: .googleCalendar, accountEmail: "two@gmail.com",
            calendarIdentifier: "g-2", calendarTitle: "Two", colorHex: "#5B8CFF"
        )
        context.insert(googleOne)
        context.insert(googleTwo)
        context.insert(OrbitoaTask(title: "Manual", scheduledDate: dayStart, startTime: tenAM, sortOrder: 5))
        try context.save()

        google.eventsByEmail["one@gmail.com"] = .success([
            ExternalCalendarEvent(
                eventIdentifier: "evt-one", calendarIdentifier: "g-1", provider: .googleCalendar,
                title: "Client Call", notes: "Agenda", startDate: tenAM, endDate: tenAM.addingTimeInterval(1_800)
            )
        ])
        viewModel.errorMessage = "Old sync error"

        let summary = await viewModel.syncVisibleCalendars(for: dayStart, in: context)
        XCTAssertNil(viewModel.errorMessage)
        XCTAssertEqual(summary.importedCount, 1)
        XCTAssertEqual(viewModel.statusMessage, "Synced 1 new, 0 updated.")
        XCTAssertEqual(google.fetchRequests.count, 2)

        let inserted = try context.fetch(FetchDescriptor<OrbitoaTask>())
            .first(where: { $0.calendarEventIdentifier == "google:evt-one" })
        XCTAssertEqual(inserted?.sortOrder, 6)
        XCTAssertEqual(inserted?.emoji, "🗓️")
        XCTAssertEqual(inserted?.badgeColor, .mint)
        XCTAssertEqual(inserted?.section, .morning)
        XCTAssertEqual(inserted?.priority, .medium)
        XCTAssertEqual(inserted?.categoryName, "One")
        XCTAssertEqual(inserted?.createdAt, syncNow)

        let secondSummary = await viewModel.syncVisibleCalendars(for: dayStart, in: context)
        XCTAssertEqual(secondSummary.skippedCount, 1)
        XCTAssertEqual(viewModel.statusMessage, "Timeline is up to date (1 unchanged).")
    }

    @MainActor
    func testSyncAppliesAllEightUpdateFieldsAndOrdersWidgetSnapshots() async throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let defaults = OrbitoaSharedDefaults(suiteName: suiteName)
        let calendar = utcCalendar
        let syncNow = Date(timeIntervalSince1970: 1_700_000_500)
        let dayStart = calendar.startOfDay(for: syncNow)
        let nineAM = try XCTUnwrap(calendar.date(bySettingHour: 9, minute: 0, second: 0, of: dayStart))
        let twoPM = try XCTUnwrap(calendar.date(bySettingHour: 14, minute: 0, second: 0, of: dayStart))
        let nextDay = try XCTUnwrap(calendar.date(byAdding: .day, value: 1, to: dayStart))
        let nextNineAM = try XCTUnwrap(calendar.date(bySettingHour: 9, minute: 0, second: 0, of: nextDay))

        let conn = CalendarConnection(
            provider: .appleEventKit, accountEmail: "alex@icloud.com",
            calendarIdentifier: "a-main", calendarTitle: "Updated Cat", colorHex: "#47C983"
        )
        let target = OrbitoaTask(
            title: "Old", notes: "Old Note", emoji: "📅", badgeColor: .lavender, section: .morning,
            scheduledDate: nextDay, startTime: nineAM, durationMinutes: 30,
            categoryName: "Old Cat", calendarEventIdentifier: "apple:u-1"
        )
        let earlyTimed = OrbitoaTask(title: "Early", section: .morning, scheduledDate: dayStart, startTime: nineAM)
        let anytimeTwo = OrbitoaTask(title: "Anytime 2", section: .anytime, scheduledDate: nil, sortOrder: 2)
        let anytimeOne = OrbitoaTask(title: "Anytime 1", section: .anytime, scheduledDate: nil, sortOrder: 1)
        let otherDay = OrbitoaTask(title: "Tomorrow", section: .morning, scheduledDate: nextDay, startTime: nextNineAM)
        let unscheduledDay = OrbitoaTask(title: "Unscheduled", section: .day, scheduledDate: nil, startTime: nil)

        for item in [target, earlyTimed, anytimeTwo, anytimeOne, otherDay, unscheduledDay] {
            context.insert(item)
        }
        context.insert(conn)
        try context.save()

        let apple = MockAppleCalendarClient()
        apple.eventsResult = .success([
            ExternalCalendarEvent(
                eventIdentifier: "u-1", calendarIdentifier: "a-main", provider: .appleEventKit,
                title: "New Title", notes: "New Note",
                startDate: twoPM, endDate: twoPM.addingTimeInterval(2_700)
            )
        ])

        let viewModel = CalendarsViewModel(
            appleClient: apple,
            googleClient: MultiAccountGoogleStub(),
            sharedDefaults: defaults,
            calendar: calendar,
            now: { syncNow }
        )

        let summary = await viewModel.syncVisibleCalendars(for: dayStart, in: context)
        XCTAssertEqual(summary.updatedCount, 1)
        XCTAssertEqual(target.title, "New Title")
        XCTAssertEqual(target.notes, "New Note")
        XCTAssertEqual(target.badgeColor, .mint)
        XCTAssertEqual(target.section, .day)
        XCTAssertEqual(target.scheduledDate, dayStart)
        XCTAssertEqual(target.startTime, twoPM)
        XCTAssertEqual(target.durationMinutes, 45)
        XCTAssertEqual(target.categoryName, "Updated Cat")

        let widgetTitles = defaults.loadWidgetTasks().map(\.title)
        XCTAssertEqual(widgetTitles, ["Early", "New Title", "Anytime 1", "Anytime 2"])
    }

    @MainActor
    func testSyncPartialGoogleAccountFailureOnlyMarksSucceededAccountSynced() async throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let calendar = utcCalendar
        let syncNow = Date(timeIntervalSince1970: 1_700_000_500)
        let dayStart = calendar.startOfDay(for: syncNow)
        let tenAM = try XCTUnwrap(calendar.date(bySettingHour: 10, minute: 0, second: 0, of: dayStart))

        let google = MultiAccountGoogleStub()
        google.eventsByEmail["one@gmail.com"] = .success([
            ExternalCalendarEvent(
                eventIdentifier: "evt-one",
                calendarIdentifier: "g-1",
                provider: .googleCalendar,
                title: "Client Call",
                startDate: tenAM,
                endDate: tenAM.addingTimeInterval(1_800)
            )
        ])
        google.eventsByEmail["two@gmail.com"] = .failure(CalendarClientError.syncFailed("Token expired"))

        let googleOne = CalendarConnection(
            provider: .googleCalendar,
            accountEmail: "one@gmail.com",
            calendarIdentifier: "g-1",
            calendarTitle: "One"
        )
        let googleTwo = CalendarConnection(
            provider: .googleCalendar,
            accountEmail: "two@gmail.com",
            calendarIdentifier: "g-2",
            calendarTitle: "Two"
        )
        context.insert(googleOne)
        context.insert(googleTwo)
        try context.save()

        let viewModel = CalendarsViewModel(
            appleClient: MockAppleCalendarClient(),
            googleClient: google,
            sharedDefaults: OrbitoaSharedDefaults(suiteName: suiteName),
            calendar: calendar,
            now: { syncNow }
        )

        let summary = await viewModel.syncVisibleCalendars(for: dayStart, in: context)
        XCTAssertEqual(summary.importedCount, 1)
        XCTAssertEqual(viewModel.errorMessage, "Token expired")
        XCTAssertEqual(googleOne.lastSyncedAt, syncNow)
        XCTAssertNil(googleTwo.lastSyncedAt)
    }
}
