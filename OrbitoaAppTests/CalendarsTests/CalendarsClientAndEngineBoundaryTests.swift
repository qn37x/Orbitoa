import Foundation
import XCTest

@testable import OrbitoaApp

final class CalendarsClientAndEngineBoundaryTests: XCTestCase {
    func testClientDefaultsErrorDescriptionsAndEventIdentifiers() {
        let descriptor = ExternalCalendarDescriptor(
            id: "cal-1",
            provider: .appleEventKit,
            accountEmail: "alex@icloud.com",
            title: "Home"
        )
        XCTAssertEqual(descriptor.colorHex, "#8B78FF")
        XCTAssertFalse(descriptor.isPrimary)

        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let appleEvent = ExternalCalendarEvent(
            eventIdentifier: "evt-1",
            calendarIdentifier: "cal-1",
            provider: .appleEventKit,
            title: "Focus",
            startDate: start,
            endDate: start.addingTimeInterval(900)
        )
        XCTAssertEqual(appleEvent.notes, "")
        XCTAssertFalse(appleEvent.isAllDay)
        XCTAssertEqual(appleEvent.id, "appleEventKit:evt-1")

        let googleEvent = ExternalCalendarEvent(
            eventIdentifier: "evt-2",
            calendarIdentifier: "cal-2",
            provider: .googleCalendar,
            title: "Call",
            startDate: start,
            endDate: start.addingTimeInterval(900)
        )
        XCTAssertEqual(googleEvent.id, "googleCalendar:evt-2")

        XCTAssertEqual(
            CalendarClientError.permissionDenied.errorDescription,
            "Calendar access was denied. Update permissions in Settings to sync events."
        )
        XCTAssertEqual(
            CalendarClientError.invalidAccountEmail.errorDescription,
            "Please enter a valid email address for this calendar account."
        )
        XCTAssertEqual(
            CalendarClientError.providerUnavailable.errorDescription,
            "This calendar provider is unavailable on the current platform."
        )
        XCTAssertEqual(CalendarClientError.syncFailed(" ").errorDescription, " ")
        XCTAssertEqual(
            CalendarClientError.syncFailed("").errorDescription,
            "Calendar sync failed. Please try again."
        )
    }

    func testLocalGoogleClientConnectAndFetchWindowBoundaries() async throws {
        let client = LocalGoogleCalendarClient()
        let calendars = try await client.connectAccount(email: "Alex@Gmail.com")
        XCTAssertEqual(calendars.map(\.id), [
            "google-alex@gmail.com-primary",
            "google-alex@gmail.com-work",
            "google-alex@gmail.com-family"
        ])
        XCTAssertEqual(calendars.map(\.colorHex), ["#8B78FF", "#47C983", "#FFB36B"])
        XCTAssertEqual(calendars.map(\.isPrimary), [true, false, false])

        do {
            _ = try await client.fetchEvents(
                accountEmail: "not-an-email",
                calendarIDs: ["google-work"],
                from: Date(timeIntervalSince1970: 1_700_000_000),
                to: Date(timeIntervalSince1970: 1_700_003_600)
            )
            XCTFail("Expected invalidAccountEmail error")
        } catch let error as CalendarClientError {
            XCTAssertEqual(error, .invalidAccountEmail)
        }

        let calendar = Calendar.current
        let dayStart = calendar.startOfDay(for: Date(timeIntervalSince1970: 1_700_000_000))
        let nineAM = try XCTUnwrap(calendar.date(bySettingHour: 9, minute: 0, second: 0, of: dayStart))
        let nineFifteen = nineAM.addingTimeInterval(900)
        let nineThirty = nineAM.addingTimeInterval(1_800)

        let deduplicated = try await client.fetchEvents(
            accountEmail: "alex@gmail.com",
            calendarIDs: ["google-alex@gmail.com-primary", "google-alex@gmail.com-primary"],
            from: nineFifteen,
            to: nineFifteen
        )
        XCTAssertEqual(deduplicated.count, 1)
        XCTAssertEqual(deduplicated.first?.startDate, nineAM)
        XCTAssertEqual(deduplicated.first?.endDate, nineThirty)
        XCTAssertEqual(deduplicated.first?.notes, "Synced from Google Primary calendar.")
        XCTAssertEqual(deduplicated.first?.isAllDay, false)

        let endTouch = try await client.fetchEvents(
            accountEmail: "alex@gmail.com",
            calendarIDs: ["google-alex@gmail.com-primary"],
            from: nineThirty,
            to: nineThirty.addingTimeInterval(300)
        )
        XCTAssertEqual(endTouch.count, 1)

        let startTouch = try await client.fetchEvents(
            accountEmail: "alex@gmail.com",
            calendarIDs: ["google-alex@gmail.com-primary"],
            from: nineAM.addingTimeInterval(-300),
            to: nineAM
        )
        XCTAssertEqual(startTouch.count, 1)

        let outside = try await client.fetchEvents(
            accountEmail: "alex@gmail.com",
            calendarIDs: ["google-alex@gmail.com-primary"],
            from: nineThirty.addingTimeInterval(60),
            to: nineThirty.addingTimeInterval(1_200)
        )
        XCTAssertTrue(outside.isEmpty)
    }

    func testNormalizeColorHexLengthAndCharacterBoundaries() {
        XCTAssertEqual(CalendarSyncEngine.normalizeColorHex("#12345"), "#8B78FF")
        XCTAssertEqual(CalendarSyncEngine.normalizeColorHex("12345"), "#8B78FF")
        XCTAssertEqual(CalendarSyncEngine.normalizeColorHex("#1234567"), "#8B78FF")
        XCTAssertEqual(CalendarSyncEngine.normalizeColorHex("1234567"), "#8B78FF")
        XCTAssertEqual(CalendarSyncEngine.normalizeColorHex("##12345"), "#8B78FF")
        XCTAssertEqual(CalendarSyncEngine.normalizeColorHex("#"), "#8B78FF")
        XCTAssertEqual(CalendarSyncEngine.normalizeColorHex("# 12345"), "#8B78FF")
        XCTAssertEqual(CalendarSyncEngine.normalizeColorHex("#12345G"), "#8B78FF")
        XCTAssertEqual(CalendarSyncEngine.normalizeColorHex("#12345/"), "#8B78FF")
        XCTAssertEqual(CalendarSyncEngine.normalizeColorHex("#09afAF"), "#09AFAF")
        XCTAssertEqual(CalendarSyncEngine.normalizeColorHex(" 00ff88 \t"), "#00FF88")
    }

    func testDurationMinutesClampingRoundingAndSummaryTotals() {
        let base = Date(timeIntervalSince1970: 1_700_000_000)

        XCTAssertEqual(
            CalendarSyncEngine.durationMinutes(start: base, end: base.addingTimeInterval(-600), isAllDay: true),
            30
        )
        XCTAssertEqual(
            CalendarSyncEngine.durationMinutes(start: base, end: base, isAllDay: true),
            30
        )
        XCTAssertEqual(
            CalendarSyncEngine.durationMinutes(start: base, end: base.addingTimeInterval(1), isAllDay: false),
            5
        )
        XCTAssertEqual(
            CalendarSyncEngine.durationMinutes(start: base, end: base.addingTimeInterval(240), isAllDay: false),
            5
        )
        XCTAssertEqual(
            CalendarSyncEngine.durationMinutes(start: base, end: base.addingTimeInterval(300), isAllDay: false),
            5
        )
        XCTAssertEqual(
            CalendarSyncEngine.durationMinutes(start: base, end: base.addingTimeInterval(329), isAllDay: false),
            5
        )
        XCTAssertEqual(
            CalendarSyncEngine.durationMinutes(start: base, end: base.addingTimeInterval(330), isAllDay: false),
            6
        )
        XCTAssertEqual(
            CalendarSyncEngine.durationMinutes(start: base, end: base.addingTimeInterval(360), isAllDay: false),
            6
        )
        XCTAssertEqual(
            CalendarSyncEngine.durationMinutes(start: base, end: base.addingTimeInterval(28_740), isAllDay: false),
            479
        )
        XCTAssertEqual(
            CalendarSyncEngine.durationMinutes(start: base, end: base.addingTimeInterval(28_800), isAllDay: false),
            480
        )
        XCTAssertEqual(
            CalendarSyncEngine.durationMinutes(start: base, end: base.addingTimeInterval(28_860), isAllDay: false),
            480
        )

        let summary = CalendarSyncSummary(importedCount: 2, updatedCount: 3, skippedCount: 4, syncedAt: base)
        XCTAssertEqual(summary.totalProcessed, 9)

        let clampedSummary = CalendarSyncSummary(importedCount: -1, updatedCount: -2, skippedCount: -3, syncedAt: base)
        XCTAssertEqual(clampedSummary.importedCount, 0)
        XCTAssertEqual(clampedSummary.updatedCount, 0)
        XCTAssertEqual(clampedSummary.skippedCount, 0)
        XCTAssertEqual(clampedSummary.totalProcessed, 0)

        let clampedPlan = CalendarReconcilePlan(skippedCount: -5)
        XCTAssertEqual(clampedPlan.skippedCount, 0)
    }

    func testBadgeColorCoversAllPaletteMatchesHueBucketsAndDeltaThreshold() {
        for badge in OrbitoaBadgeColor.allCases {
            XCTAssertEqual(
                CalendarSyncEngine.badgeColor(for: .appleEventKit, colorHex: badge.hexValue.lowercased()).hexValue,
                badge.hexValue
            )
        }

        XCTAssertEqual(CalendarSyncEngine.badgeColor(for: .appleEventKit, colorHex: "#FF0000"), .peach)
        XCTAssertEqual(CalendarSyncEngine.badgeColor(for: .appleEventKit, colorHex: "#FF6600"), .peach)
        XCTAssertEqual(CalendarSyncEngine.badgeColor(for: .appleEventKit, colorHex: "#FF6E00"), .butter)
        XCTAssertEqual(CalendarSyncEngine.badgeColor(for: .appleEventKit, colorHex: "#FFFF00"), .butter)
        XCTAssertEqual(CalendarSyncEngine.badgeColor(for: .appleEventKit, colorHex: "#EAFF00"), .butter)
        XCTAssertEqual(CalendarSyncEngine.badgeColor(for: .appleEventKit, colorHex: "#00FF00"), .sage)
        XCTAssertEqual(CalendarSyncEngine.badgeColor(for: .appleEventKit, colorHex: "#00FF3F"), .sage)
        XCTAssertEqual(CalendarSyncEngine.badgeColor(for: .appleEventKit, colorHex: "#00FF40"), .mint)
        XCTAssertEqual(CalendarSyncEngine.badgeColor(for: .appleEventKit, colorHex: "#00FFFF"), .mint)
        XCTAssertEqual(CalendarSyncEngine.badgeColor(for: .appleEventKit, colorHex: "#00EAFF"), .mint)
        XCTAssertEqual(CalendarSyncEngine.badgeColor(for: .appleEventKit, colorHex: "#00E8FF"), .sky)
        XCTAssertEqual(CalendarSyncEngine.badgeColor(for: .appleEventKit, colorHex: "#0000FF"), .sky)
        XCTAssertEqual(CalendarSyncEngine.badgeColor(for: .appleEventKit, colorHex: "#2400FF"), .lavender)
        XCTAssertEqual(CalendarSyncEngine.badgeColor(for: .appleEventKit, colorHex: "#FF00FF"), .lavender)
        XCTAssertEqual(CalendarSyncEngine.badgeColor(for: .appleEventKit, colorHex: "#FF00AA"), .blush)
        XCTAssertEqual(CalendarSyncEngine.badgeColor(for: .appleEventKit, colorHex: "#FF0022"), .blush)

        XCTAssertEqual(CalendarSyncEngine.badgeColor(for: .appleEventKit, colorHex: "#948080"), .cream)
        XCTAssertEqual(CalendarSyncEngine.badgeColor(for: .googleCalendar, colorHex: "#948080"), .sage)
        XCTAssertEqual(CalendarSyncEngine.badgeColor(for: .appleEventKit, colorHex: "#958080"), .peach)
        XCTAssertEqual(CalendarSyncEngine.badgeColor(for: .googleCalendar, colorHex: "#958080"), .peach)
        XCTAssertEqual(CalendarSyncEngine.badgeColor(for: .appleEventKit, colorHex: "#FFFFFF"), .cream)
        XCTAssertEqual(CalendarSyncEngine.badgeColor(for: .googleCalendar, colorHex: "#000000"), .sage)
        XCTAssertEqual(CalendarSyncEngine.badgeColor(for: .googleCalendar, colorHex: "invalid"), .lavender)
    }
}
