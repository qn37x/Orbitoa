import Foundation
import SwiftData
import XCTest

@testable import OrbitoaApp

final class CalendarsViewModelSyncTests: XCTestCase {
    private var suiteName: String = ""

    private var utcCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        return calendar
    }

    override func setUp() {
        super.setUp()
        suiteName = "group.com.orbitoa.calendarsynctests.\(UUID().uuidString)"
    }

    override func tearDown() {
        if !suiteName.isEmpty {
            UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName)
        }
        suiteName = ""
        super.tearDown()
    }

    @MainActor
    func testToggleEnabledVisibilityAndRemoveConnection() async throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let googleMock = MockGoogleCalendarClient()
        let viewModel = CalendarsViewModel(
            appleClient: MockAppleCalendarClient(),
            googleClient: googleMock,
            sharedDefaults: OrbitoaSharedDefaults(suiteName: suiteName)
        )

        let feedOne = CalendarConnection(
            provider: .googleCalendar,
            accountEmail: "alex@gmail.com",
            calendarIdentifier: "g-1",
            calendarTitle: "Primary"
        )
        let feedTwo = CalendarConnection(
            provider: .googleCalendar,
            accountEmail: "alex@gmail.com",
            calendarIdentifier: "g-2",
            calendarTitle: "Work"
        )
        context.insert(feedOne)
        context.insert(feedTwo)
        try context.save()

        viewModel.toggleEnabled(feedOne, in: context)
        XCTAssertFalse(feedOne.isEnabled)
        viewModel.toggleEnabled(feedOne, in: context)
        XCTAssertTrue(feedOne.isEnabled)

        viewModel.toggleTimelineVisibility(feedOne, in: context)
        XCTAssertFalse(feedOne.isVisibleInTimeline)
        viewModel.toggleTimelineVisibility(feedOne, in: context)
        XCTAssertTrue(feedOne.isVisibleInTimeline)

        viewModel.removeConnection(feedOne, in: context)
        await Task.yield()
        XCTAssertTrue(googleMock.disconnectedEmails.isEmpty)

        viewModel.removeConnection(feedTwo, in: context)
        try await waitForDisconnectedEmails(["alex@gmail.com"], on: googleMock)
        XCTAssertEqual(googleMock.disconnectedEmails, ["alex@gmail.com"])
        XCTAssertTrue(try context.fetch(FetchDescriptor<CalendarConnection>()).isEmpty)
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

    @MainActor
    func testSyncVisibleCalendarsInsertsTasksAndSyncsWidgetSnapshots() async throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let defaults = OrbitoaSharedDefaults(suiteName: suiteName)
        let calendar = utcCalendar
        let syncNow = Date(timeIntervalSince1970: 1_700_000_500)
        let dayStart = calendar.startOfDay(for: syncNow)
        let eventStart = try XCTUnwrap(calendar.date(bySettingHour: 10, minute: 0, second: 0, of: dayStart))

        let appleMock = MockAppleCalendarClient()
        appleMock.status = .authorized
        appleMock.eventsResult = .success([
            ExternalCalendarEvent(
                eventIdentifier: "evt-1", calendarIdentifier: "apple-main", provider: .appleEventKit,
                title: "Morning Sync", notes: "Check roadmap",
                startDate: eventStart, endDate: eventStart.addingTimeInterval(1_800)
            )
        ])
        let googleMock = MockGoogleCalendarClient()
        googleMock.eventsResult = .success([
            ExternalCalendarEvent(
                eventIdentifier: "g-evt-1", calendarIdentifier: "google-work", provider: .googleCalendar,
                title: "Design Review",
                startDate: eventStart.addingTimeInterval(7_200), endDate: eventStart.addingTimeInterval(10_800)
            )
        ])

        let appleConn = CalendarConnection(
            provider: .appleEventKit, accountEmail: "alex@icloud.com",
            calendarIdentifier: "apple-main", calendarTitle: "Personal", colorHex: "#8B78FF"
        )
        let googleConn = CalendarConnection(
            provider: .googleCalendar, accountEmail: "alex@gmail.com",
            calendarIdentifier: "google-work", calendarTitle: "Work", colorHex: "#47C983"
        )
        let hiddenConn = CalendarConnection(
            provider: .appleEventKit, accountEmail: "alex@icloud.com",
            calendarIdentifier: "apple-hidden", calendarTitle: "Hidden",
            isEnabled: true, isVisibleInTimeline: false
        )
        context.insert(appleConn)
        context.insert(googleConn)
        context.insert(hiddenConn)
        try context.save()

        let viewModel = CalendarsViewModel(
            appleClient: appleMock, googleClient: googleMock,
            sharedDefaults: defaults, calendar: calendar, now: { syncNow }
        )

        let firstSummary = await viewModel.syncVisibleCalendars(for: dayStart, in: context)
        XCTAssertEqual(firstSummary.importedCount, 2)
        XCTAssertEqual(firstSummary.updatedCount, 0)
        XCTAssertEqual(firstSummary.skippedCount, 0)
        XCTAssertEqual(appleConn.lastSyncedAt, syncNow)
        XCTAssertEqual(googleConn.lastSyncedAt, syncNow)
        XCTAssertNil(hiddenConn.lastSyncedAt)
        XCTAssertEqual(defaults.loadWidgetTasks().count, 2)
    }

    @MainActor
    func testSyncVisibleCalendarsIsIdempotentAndAppliesUpdates() async throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let calendar = utcCalendar
        let syncNow = Date(timeIntervalSince1970: 1_700_000_500)
        let dayStart = calendar.startOfDay(for: syncNow)
        let eventStart = try XCTUnwrap(calendar.date(bySettingHour: 10, minute: 0, second: 0, of: dayStart))

        let appleMock = MockAppleCalendarClient()
        appleMock.status = .authorized
        appleMock.eventsResult = .success([
            ExternalCalendarEvent(
                eventIdentifier: "evt-1", calendarIdentifier: "apple-main", provider: .appleEventKit,
                title: "Morning Sync", notes: "Check roadmap",
                startDate: eventStart, endDate: eventStart.addingTimeInterval(1_800)
            )
        ])
        let appleConn = CalendarConnection(
            provider: .appleEventKit, accountEmail: "alex@icloud.com",
            calendarIdentifier: "apple-main", calendarTitle: "Personal", colorHex: "#8B78FF"
        )
        context.insert(appleConn)
        try context.save()

        let viewModel = CalendarsViewModel(
            appleClient: appleMock, googleClient: MockGoogleCalendarClient(),
            sharedDefaults: OrbitoaSharedDefaults(suiteName: suiteName), calendar: calendar, now: { syncNow }
        )

        _ = await viewModel.syncVisibleCalendars(for: dayStart, in: context)
        let secondSummary = await viewModel.syncVisibleCalendars(for: dayStart, in: context)
        XCTAssertEqual(secondSummary.importedCount, 0)
        XCTAssertEqual(secondSummary.updatedCount, 0)
        XCTAssertEqual(secondSummary.skippedCount, 1)

        appleMock.eventsResult = .success([
            ExternalCalendarEvent(
                eventIdentifier: "evt-1", calendarIdentifier: "apple-main", provider: .appleEventKit,
                title: "Morning Sync (Updated)", notes: "Check roadmap",
                startDate: eventStart, endDate: eventStart.addingTimeInterval(2_700)
            )
        ])
        let thirdSummary = await viewModel.syncVisibleCalendars(for: dayStart, in: context)
        XCTAssertEqual(thirdSummary.importedCount, 0)
        XCTAssertEqual(thirdSummary.updatedCount, 1)
        XCTAssertEqual(thirdSummary.skippedCount, 0)

        let tasks = try context.fetch(FetchDescriptor<OrbitoaTask>())
        XCTAssertEqual(tasks.count, 1)
        XCTAssertEqual(tasks.first?.title, "Morning Sync (Updated)")
        XCTAssertEqual(tasks.first?.durationMinutes, 45)
    }

    @MainActor
    func testSyncVisibleCalendarsHandlesEmptyConnectionsAndPartialProviderFailure() async throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let calendar = utcCalendar
        let dayStart = calendar.startOfDay(for: Date(timeIntervalSince1970: 1_700_000_000))
        let eventStart = try XCTUnwrap(calendar.date(bySettingHour: 11, minute: 0, second: 0, of: dayStart))

        let appleMock = MockAppleCalendarClient()
        appleMock.eventsResult = .failure(CalendarClientError.permissionDenied)
        let googleMock = MockGoogleCalendarClient()
        googleMock.eventsResult = .success([
            ExternalCalendarEvent(
                eventIdentifier: "g-only",
                calendarIdentifier: "google-work",
                provider: .googleCalendar,
                title: "Google Event",
                startDate: eventStart,
                endDate: eventStart.addingTimeInterval(1_800)
            )
        ])

        let viewModel = CalendarsViewModel(
            appleClient: appleMock,
            googleClient: googleMock,
            sharedDefaults: OrbitoaSharedDefaults(suiteName: suiteName),
            calendar: calendar
        )

        let emptySummary = await viewModel.syncVisibleCalendars(for: dayStart, in: context)
        XCTAssertEqual(emptySummary.totalProcessed, 0)

        let appleConn = CalendarConnection(
            provider: .appleEventKit, accountEmail: "alex@icloud.com",
            calendarIdentifier: "apple-main", calendarTitle: "Personal"
        )
        let googleConn = CalendarConnection(
            provider: .googleCalendar, accountEmail: "alex@gmail.com",
            calendarIdentifier: "google-work", calendarTitle: "Work"
        )
        context.insert(appleConn)
        context.insert(googleConn)
        try context.save()

        let partialSummary = await viewModel.syncVisibleCalendars(for: dayStart, in: context)
        XCTAssertEqual(partialSummary.importedCount, 1)
        XCTAssertNotNil(viewModel.errorMessage)
        XCTAssertNil(appleConn.lastSyncedAt)
        XCTAssertNotNil(googleConn.lastSyncedAt)
    }
}
