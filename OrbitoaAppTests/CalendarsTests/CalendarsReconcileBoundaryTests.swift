import Foundation
import SwiftData
import XCTest

@testable import OrbitoaApp

final class CalendarsReconcileBoundaryTests: XCTestCase {
    private var utcCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        return calendar
    }

    func testBuildTaskKeyAndReconcileProviderSeparationAndDraftDefaults() throws {
        XCTAssertEqual(
            CalendarSyncEngine.buildTaskKey(provider: .googleCalendar, eventIdentifier: " \tg-77\n "),
            "google:g-77"
        )

        let calendar = utcCalendar
        let dayStart = calendar.startOfDay(for: Date(timeIntervalSince1970: 1_700_000_000))
        let nineAM = try XCTUnwrap(calendar.date(bySettingHour: 9, minute: 0, second: 0, of: dayStart))
        let noon = try XCTUnwrap(calendar.date(bySettingHour: 12, minute: 0, second: 0, of: dayStart))
        let fivePM = try XCTUnwrap(calendar.date(bySettingHour: 17, minute: 0, second: 0, of: dayStart))

        let emptyPlan = CalendarSyncEngine.reconcileEvents([], connections: [], existingTasks: [], calendar: calendar)
        XCTAssertTrue(emptyPlan.toInsert.isEmpty)
        XCTAssertTrue(emptyPlan.toUpdate.isEmpty)
        XCTAssertEqual(emptyPlan.skippedCount, 0)

        let appleConn = CalendarConnection(
            provider: .appleEventKit, accountEmail: "alex@icloud.com",
            calendarIdentifier: "shared-cal", calendarTitle: "   ", colorHex: "#8B78FF"
        )
        let googleConn = CalendarConnection(
            provider: .googleCalendar, accountEmail: "alex@gmail.com",
            calendarIdentifier: "google-cal", calendarTitle: "Work", colorHex: "#47C983"
        )

        let events = [
            ExternalCalendarEvent(
                eventIdentifier: "  \n ", calendarIdentifier: "shared-cal", provider: .appleEventKit,
                title: "Whitespace ID", startDate: nineAM, endDate: nineAM.addingTimeInterval(600)
            ),
            ExternalCalendarEvent(
                eventIdentifier: "wrong-provider", calendarIdentifier: "shared-cal", provider: .googleCalendar,
                title: "Provider Mismatch", startDate: nineAM, endDate: nineAM.addingTimeInterval(600)
            ),
            ExternalCalendarEvent(
                eventIdentifier: "shared-id", calendarIdentifier: "shared-cal", provider: .appleEventKit,
                title: "All Day", notes: "  Bring lunch  ", startDate: fivePM,
                endDate: fivePM.addingTimeInterval(3_600), isAllDay: true
            ),
            ExternalCalendarEvent(
                eventIdentifier: " shared-id ", calendarIdentifier: "shared-cal", provider: .appleEventKit,
                title: "Trimmed Duplicate", startDate: nineAM, endDate: nineAM.addingTimeInterval(600)
            ),
            ExternalCalendarEvent(
                eventIdentifier: "shared-id", calendarIdentifier: "google-cal", provider: .googleCalendar,
                title: "Noon Event", startDate: noon, endDate: noon.addingTimeInterval(1_800)
            ),
            ExternalCalendarEvent(
                eventIdentifier: "g-evening", calendarIdentifier: "google-cal", provider: .googleCalendar,
                title: "Evening Event", startDate: fivePM, endDate: fivePM.addingTimeInterval(1_800)
            )
        ]

        let plan = CalendarSyncEngine.reconcileEvents(
            events, connections: [appleConn, googleConn], existingTasks: [], calendar: calendar
        )
        XCTAssertEqual(plan.skippedCount, 3)
        XCTAssertEqual(plan.toInsert.count, 3)

        let appleDraft = plan.toInsert[0]
        XCTAssertEqual(appleDraft.calendarEventIdentifier, "apple:shared-id")
        XCTAssertEqual(appleDraft.emoji, "📅")
        XCTAssertEqual(appleDraft.notes, "Bring lunch")
        XCTAssertEqual(appleDraft.scheduledDate, dayStart)
        XCTAssertEqual(appleDraft.startTime, nineAM)
        XCTAssertEqual(appleDraft.section, .morning)
        XCTAssertEqual(appleDraft.durationMinutes, 30)
        XCTAssertEqual(appleDraft.categoryName, "Apple Calendar")

        XCTAssertEqual(plan.toInsert[1].calendarEventIdentifier, "google:shared-id")
        XCTAssertEqual(plan.toInsert[1].emoji, "🗓️")
        XCTAssertEqual(plan.toInsert[1].section, .day)
        XCTAssertEqual(plan.toInsert[2].section, .evening)
    }

    func testReconcileEventsDetectsSingleFieldTextColorAndCategoryUpdates() throws {
        let calendar = utcCalendar
        let dayStart = calendar.startOfDay(for: Date(timeIntervalSince1970: 1_700_000_000))
        let nineAM = try XCTUnwrap(calendar.date(bySettingHour: 9, minute: 0, second: 0, of: dayStart))

        let conn = CalendarConnection(
            provider: .appleEventKit, accountEmail: "alex@icloud.com",
            calendarIdentifier: "apple-main", calendarTitle: "Personal", colorHex: "#8B78FF"
        )

        let baselineTasks = [
            OrbitoaTask(title: "Manual", calendarEventIdentifier: nil),
            OrbitoaTask(title: "Empty", calendarEventIdentifier: ""),
            makeReconcileTask(key: "apple:same", dayStart: dayStart, startTime: nineAM),
            makeReconcileTask(key: "apple:same", title: "Stale Dup", dayStart: dayStart, startTime: nineAM),
            makeReconcileTask(key: "apple:chg-title", dayStart: dayStart, startTime: nineAM),
            makeReconcileTask(key: "apple:chg-notes", dayStart: dayStart, startTime: nineAM),
            makeReconcileTask(key: "apple:chg-color", badgeColor: .mint, dayStart: dayStart, startTime: nineAM),
            makeReconcileTask(key: "apple:chg-cat", categoryName: "Old Category", dayStart: dayStart, startTime: nineAM)
        ]

        let events = [
            makeAppleEvent(id: "same", title: "Sync", notes: "Notes", start: nineAM, duration: 1_800),
            makeAppleEvent(id: "chg-title", title: "Sync 2", notes: "Notes", start: nineAM, duration: 1_800),
            makeAppleEvent(id: "chg-notes", title: "Sync", notes: "Notes 2", start: nineAM, duration: 1_800),
            makeAppleEvent(id: "chg-color", title: "Sync", notes: "Notes", start: nineAM, duration: 1_800),
            makeAppleEvent(id: "chg-cat", title: "Sync", notes: "Notes", start: nineAM, duration: 1_800)
        ]

        let plan = CalendarSyncEngine.reconcileEvents(
            events, connections: [conn], existingTasks: baselineTasks, calendar: calendar
        )
        XCTAssertTrue(plan.toInsert.isEmpty)
        XCTAssertEqual(plan.skippedCount, 1)
        XCTAssertEqual(plan.toUpdate.map(\.calendarEventIdentifier), [
            "apple:chg-title", "apple:chg-notes", "apple:chg-color", "apple:chg-cat"
        ])
    }

    func testReconcileEventsDetectsSingleFieldScheduleAndDurationUpdates() throws {
        let calendar = utcCalendar
        let dayStart = calendar.startOfDay(for: Date(timeIntervalSince1970: 1_700_000_000))
        let nineAM = try XCTUnwrap(calendar.date(bySettingHour: 9, minute: 0, second: 0, of: dayStart))
        let tenAM = try XCTUnwrap(calendar.date(bySettingHour: 10, minute: 0, second: 0, of: dayStart))
        let twoPM = try XCTUnwrap(calendar.date(bySettingHour: 14, minute: 0, second: 0, of: dayStart))
        let nextDayStart = try XCTUnwrap(calendar.date(byAdding: .day, value: 1, to: dayStart))
        let nextDayNineAM = try XCTUnwrap(calendar.date(bySettingHour: 9, minute: 0, second: 0, of: nextDayStart))

        let conn = CalendarConnection(
            provider: .appleEventKit, accountEmail: "alex@icloud.com",
            calendarIdentifier: "apple-main", calendarTitle: "Personal", colorHex: "#8B78FF"
        )

        let baselineTasks = [
            makeReconcileTask(key: "apple:chg-section", section: .morning, dayStart: dayStart, startTime: twoPM),
            makeReconcileTask(key: "apple:chg-date", dayStart: dayStart, startTime: nineAM),
            makeReconcileTask(key: "apple:chg-time", dayStart: dayStart, startTime: nineAM),
            makeReconcileTask(key: "apple:chg-duration", dayStart: dayStart, startTime: nineAM)
        ]

        let events = [
            makeAppleEvent(id: "chg-section", title: "Sync", notes: "Notes", start: twoPM, duration: 1_800),
            makeAppleEvent(id: "chg-date", title: "Sync", notes: "Notes", start: nextDayNineAM, duration: 1_800),
            makeAppleEvent(id: "chg-time", title: "Sync", notes: "Notes", start: tenAM, duration: 1_800),
            makeAppleEvent(id: "chg-duration", title: "Sync", notes: "Notes", start: nineAM, duration: 2_700)
        ]

        let plan = CalendarSyncEngine.reconcileEvents(
            events, connections: [conn], existingTasks: baselineTasks, calendar: calendar
        )
        XCTAssertTrue(plan.toInsert.isEmpty)
        XCTAssertEqual(plan.skippedCount, 0)
        XCTAssertEqual(plan.toUpdate.map(\.calendarEventIdentifier), [
            "apple:chg-section", "apple:chg-date", "apple:chg-time", "apple:chg-duration"
        ])
    }

    private func makeReconcileTask(
        key: String,
        title: String = "Sync",
        badgeColor: OrbitoaBadgeColor = .lavender,
        section: TimeOfDaySection = .morning,
        categoryName: String = "Personal",
        dayStart: Date,
        startTime: Date
    ) -> OrbitoaTask {
        OrbitoaTask(
            title: title, notes: "Notes", emoji: "📅", badgeColor: badgeColor,
            section: section, scheduledDate: dayStart, startTime: startTime,
            durationMinutes: 30, categoryName: categoryName, calendarEventIdentifier: key
        )
    }

    private func makeAppleEvent(
        id: String,
        title: String,
        notes: String,
        start: Date,
        duration: TimeInterval
    ) -> ExternalCalendarEvent {
        ExternalCalendarEvent(
            eventIdentifier: id, calendarIdentifier: "apple-main", provider: .appleEventKit,
            title: title, notes: notes, startDate: start, endDate: start.addingTimeInterval(duration)
        )
    }
}
