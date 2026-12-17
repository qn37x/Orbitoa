import Foundation
import SwiftData
import XCTest

@testable import OrbitoaApp

final class CalendarSyncEngineTests: XCTestCase {
    private var utcCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        return calendar
    }

    func testNormalizeColorHexHandlesValidAndInvalidInputs() {
        XCTAssertEqual(CalendarSyncEngine.normalizeColorHex("#47c983"), "#47C983")
        XCTAssertEqual(CalendarSyncEngine.normalizeColorHex("  8b78ff \n"), "#8B78FF")
        XCTAssertEqual(CalendarSyncEngine.normalizeColorHex("#FFF"), "#8B78FF")
        XCTAssertEqual(CalendarSyncEngine.normalizeColorHex("#ZZZZZZ"), "#8B78FF")
        XCTAssertEqual(CalendarSyncEngine.normalizeColorHex(""), "#8B78FF")
        XCTAssertEqual(CalendarSyncEngine.normalizeColorHex("#11223344"), "#8B78FF")
    }

    func testDurationMinutesClampsBoundsAndHandlesAllDay() {
        let base = Date(timeIntervalSince1970: 1_700_000_000)

        XCTAssertEqual(
            CalendarSyncEngine.durationMinutes(start: base, end: base.addingTimeInterval(3_600), isAllDay: true),
            30
        )
        XCTAssertEqual(
            CalendarSyncEngine.durationMinutes(start: base, end: base.addingTimeInterval(2_700), isAllDay: false),
            45
        )
        XCTAssertEqual(
            CalendarSyncEngine.durationMinutes(start: base, end: base.addingTimeInterval(60), isAllDay: false),
            5
        )
        XCTAssertEqual(
            CalendarSyncEngine.durationMinutes(start: base, end: base.addingTimeInterval(-600), isAllDay: false),
            5
        )
        XCTAssertEqual(
            CalendarSyncEngine.durationMinutes(start: base, end: base, isAllDay: false),
            5
        )
        XCTAssertEqual(
            CalendarSyncEngine.durationMinutes(start: base, end: base.addingTimeInterval(40_000), isAllDay: false),
            480
        )
        XCTAssertEqual(
            CalendarSyncEngine.durationMinutes(start: base, end: .distantFuture, isAllDay: false),
            480
        )
    }

    func testBadgeColorMapsExactHexHuesAndGrayscale() {
        XCTAssertEqual(
            CalendarSyncEngine.badgeColor(for: .appleEventKit, colorHex: "#FFF2B2"),
            .butter
        )
        XCTAssertEqual(
            CalendarSyncEngine.badgeColor(for: .googleCalendar, colorHex: "#D6ECFF"),
            .sky
        )
        XCTAssertEqual(
            CalendarSyncEngine.badgeColor(for: .appleEventKit, colorHex: "#FF5533"),
            .peach
        )
        XCTAssertEqual(
            CalendarSyncEngine.badgeColor(for: .appleEventKit, colorHex: "#E6C229"),
            .butter
        )
        XCTAssertEqual(
            CalendarSyncEngine.badgeColor(for: .googleCalendar, colorHex: "#47C983"),
            .mint
        )
        XCTAssertEqual(
            CalendarSyncEngine.badgeColor(for: .googleCalendar, colorHex: "#5B8CFF"),
            .sky
        )
        XCTAssertEqual(
            CalendarSyncEngine.badgeColor(for: .appleEventKit, colorHex: "#8B78FF"),
            .lavender
        )
        XCTAssertEqual(
            CalendarSyncEngine.badgeColor(for: .appleEventKit, colorHex: "#E57399"),
            .blush
        )
        XCTAssertEqual(
            CalendarSyncEngine.badgeColor(for: .appleEventKit, colorHex: "#808080"),
            .cream
        )
        XCTAssertEqual(
            CalendarSyncEngine.badgeColor(for: .googleCalendar, colorHex: "#808080"),
            .sage
        )
    }

    func testBuildTaskKeyUsesCanonicalProviderPrefixes() {
        XCTAssertEqual(
            CalendarSyncEngine.buildTaskKey(provider: .appleEventKit, eventIdentifier: " evt-1 "),
            "apple:evt-1"
        )
        XCTAssertEqual(
            CalendarSyncEngine.buildTaskKey(provider: .googleCalendar, eventIdentifier: "g-99"),
            "google:g-99"
        )
    }

    func testReconcileEventsFiltersDisabledAndHiddenConnections() throws {
        let calendar = utcCalendar
        let dayStart = calendar.startOfDay(for: Date(timeIntervalSince1970: 1_700_000_000))
        let morningStart = try XCTUnwrap(calendar.date(bySettingHour: 9, minute: 0, second: 0, of: dayStart))
        let eveningStart = try XCTUnwrap(calendar.date(bySettingHour: 19, minute: 0, second: 0, of: dayStart))

        let activeApple = makeConnection(
            provider: .appleEventKit, id: "apple-main", title: "Personal", isEnabled: true, isVisible: true
        )
        let disabledGoogle = makeConnection(
            provider: .googleCalendar, id: "google-disabled", title: "Disabled", isEnabled: false, isVisible: true
        )
        let hiddenGoogle = makeConnection(
            provider: .googleCalendar, id: "google-hidden", title: "Hidden", isEnabled: true, isVisible: false
        )

        let events = [
            ExternalCalendarEvent(
                eventIdentifier: "a-new", calendarIdentifier: "apple-main", provider: .appleEventKit,
                title: "  ", startDate: eveningStart, endDate: eveningStart.addingTimeInterval(3_600), isAllDay: true
            ),
            ExternalCalendarEvent(
                eventIdentifier: "a-new", calendarIdentifier: "apple-main", provider: .appleEventKit,
                title: "Duplicate in batch", startDate: eveningStart, endDate: eveningStart.addingTimeInterval(1_800)
            ),
            ExternalCalendarEvent(
                eventIdentifier: "g-disabled", calendarIdentifier: "google-disabled", provider: .googleCalendar,
                title: "Should skip", startDate: morningStart, endDate: morningStart.addingTimeInterval(1_800)
            ),
            ExternalCalendarEvent(
                eventIdentifier: "g-hidden", calendarIdentifier: "google-hidden", provider: .googleCalendar,
                title: "Should also skip", startDate: morningStart, endDate: morningStart.addingTimeInterval(1_800)
            ),
            ExternalCalendarEvent(
                eventIdentifier: "", calendarIdentifier: "apple-main", provider: .appleEventKit,
                title: "Empty ID", startDate: morningStart, endDate: morningStart.addingTimeInterval(1_800)
            )
        ]

        let plan = CalendarSyncEngine.reconcileEvents(
            events,
            connections: [activeApple, disabledGoogle, hiddenGoogle],
            existingTasks: [],
            calendar: calendar
        )

        XCTAssertEqual(plan.toInsert.count, 1)
        XCTAssertEqual(plan.toInsert.first?.calendarEventIdentifier, "apple:a-new")
        XCTAssertEqual(plan.toInsert.first?.title, "Calendar Event")
        XCTAssertEqual(plan.toInsert.first?.durationMinutes, 30)
        XCTAssertEqual(plan.toInsert.first?.section, .morning)
        XCTAssertEqual(plan.toInsert.first?.badgeColor, .lavender)
        XCTAssertTrue(plan.toUpdate.isEmpty)
        XCTAssertEqual(plan.skippedCount, 4)
    }

    func testReconcileEventsDeduplicatesExistingAndUpdatesModifiedTasks() throws {
        let calendar = utcCalendar
        let dayStart = calendar.startOfDay(for: Date(timeIntervalSince1970: 1_700_000_000))
        let morningStart = try XCTUnwrap(calendar.date(bySettingHour: 9, minute: 0, second: 0, of: dayStart))
        let afternoonStart = try XCTUnwrap(calendar.date(bySettingHour: 14, minute: 0, second: 0, of: dayStart))

        let activeApple = makeConnection(
            provider: .appleEventKit, id: "apple-main", title: "Personal", isEnabled: true, isVisible: true
        )
        let activeGoogle = makeConnection(
            provider: .googleCalendar, id: "google-work", title: "Work Studio", isEnabled: true, isVisible: true
        )

        let unchanged = OrbitoaTask(
            title: "Standup", notes: "Daily", emoji: "🗓️", badgeColor: .mint, section: .morning,
            scheduledDate: dayStart, startTime: morningStart, durationMinutes: 30,
            categoryName: "Work Studio", calendarEventIdentifier: "google:g-unchanged"
        )
        let modified = OrbitoaTask(
            title: "Old Title", notes: "", emoji: "📅", badgeColor: .lavender, section: .day,
            scheduledDate: dayStart, startTime: afternoonStart, durationMinutes: 30,
            categoryName: "Personal", calendarEventIdentifier: "apple:a-updated"
        )

        let events = [
            ExternalCalendarEvent(
                eventIdentifier: "g-unchanged", calendarIdentifier: "google-work", provider: .googleCalendar,
                title: "Standup", notes: "Daily", startDate: morningStart,
                endDate: morningStart.addingTimeInterval(1_800)
            ),
            ExternalCalendarEvent(
                eventIdentifier: "a-updated", calendarIdentifier: "apple-main", provider: .appleEventKit,
                title: "Updated Review", notes: "Bring notes", startDate: afternoonStart,
                endDate: afternoonStart.addingTimeInterval(2_700)
            )
        ]

        let plan = CalendarSyncEngine.reconcileEvents(
            events,
            connections: [activeApple, activeGoogle],
            existingTasks: [unchanged, modified],
            calendar: calendar
        )

        XCTAssertTrue(plan.toInsert.isEmpty)
        XCTAssertEqual(plan.toUpdate.count, 1)
        XCTAssertEqual(plan.toUpdate.first?.existingTaskID, modified.id)
        XCTAssertEqual(plan.toUpdate.first?.title, "Updated Review")
        XCTAssertEqual(plan.toUpdate.first?.notes, "Bring notes")
        XCTAssertEqual(plan.toUpdate.first?.durationMinutes, 45)
        XCTAssertEqual(plan.toUpdate.first?.section, .day)
        XCTAssertEqual(plan.skippedCount, 1)
    }

    private func makeConnection(
        provider: CalendarProvider,
        id: String,
        title: String,
        isEnabled: Bool,
        isVisible: Bool
    ) -> CalendarConnection {
        CalendarConnection(
            provider: provider,
            accountEmail: "alex@domain.com",
            calendarIdentifier: id,
            calendarTitle: title,
            colorHex: provider == .appleEventKit ? "#8B78FF" : "#47C983",
            isEnabled: isEnabled,
            isVisibleInTimeline: isVisible
        )
    }
}
