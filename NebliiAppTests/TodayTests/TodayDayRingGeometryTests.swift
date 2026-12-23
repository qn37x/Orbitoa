import Foundation
import XCTest

@testable import NebliiApp

final class TodayDayRingGeometryTests: XCTestCase {
    private func makeDate(hour: Int, minute: Int) -> Date {
        var comps = DateComponents()
        comps.year = 2026
        comps.month = 12
        comps.day = 23
        comps.hour = hour
        comps.minute = minute
        return Calendar.current.date(from: comps) ?? Date()
    }

    func testFractionOfDayMapsCardinalHoursAccurately() {
        XCTAssertEqual(TodayDayRingGeometry.fractionOfDay(for: makeDate(hour: 0, minute: 0)), 0.0, accuracy: 0.0001)
        XCTAssertEqual(TodayDayRingGeometry.fractionOfDay(for: makeDate(hour: 6, minute: 0)), 0.25, accuracy: 0.0001)
        XCTAssertEqual(TodayDayRingGeometry.fractionOfDay(for: makeDate(hour: 12, minute: 0)), 0.5, accuracy: 0.0001)
        XCTAssertEqual(TodayDayRingGeometry.fractionOfDay(for: makeDate(hour: 18, minute: 0)), 0.75, accuracy: 0.0001)
    }

    func testSegmentsFilterUntimedTasksAndEnforceMinimumArcAndSortOrder() {
        let untimed = NebliiTask(title: "Anytime note", startTime: nil, durationMinutes: 30)
        let afternoon = NebliiTask(
            title: "Coding",
            startTime: makeDate(hour: 12, minute: 0),
            durationMinutes: 240
        )
        let quickMorning = NebliiTask(
            title: "Take vitamins",
            startTime: makeDate(hour: 8, minute: 0),
            durationMinutes: 5
        )
        let lateNight = NebliiTask(
            title: "Marketing",
            startTime: makeDate(hour: 22, minute: 0),
            durationMinutes: 180
        )

        let segments = TodayDayRingGeometry.segments(from: [untimed, afternoon, quickMorning, lateNight])
        XCTAssertEqual(segments.map(\.task.title), ["Take vitamins", "Coding", "Marketing"])

        // 5-minute task is padded to minimum visual width so its arc stays visible and tappable.
        XCTAssertEqual(segments[0].startMinutes, 480)
        XCTAssertEqual(segments[0].durationMinutes, TodayDayRingGeometry.minimumVisualMinutes)

        // 12:00 to 16:00 maps to 0.50 ..< 0.6667
        XCTAssertEqual(segments[1].startFraction, 0.5, accuracy: 0.0001)
        XCTAssertEqual(segments[1].endFraction, 16.0 / 24.0, accuracy: 0.0001)

        // Late-night task clamps cleanly at 24:00 (1440 min).
        XCTAssertEqual(segments[2].endMinutes, TodayDayRingGeometry.minutesPerDay)
        XCTAssertEqual(segments[2].endFraction, 1.0, accuracy: 0.0001)
    }

    func testFormattedRangeSupports24HourAnd12HourClocks() {
        XCTAssertEqual(
            TodayDayRingGeometry.formattedRange(startMinutes: 480, durationMinutes: 240, use24Hour: true),
            "08:00 – 12:00"
        )
        XCTAssertEqual(
            TodayDayRingGeometry.formattedRange(startMinutes: 788, durationMinutes: 60, use24Hour: false),
            "1:08 PM – 2:08 PM"
        )
        XCTAssertEqual(TodayGroupingMode.dayRing.displayName, "Day Ring")
        XCTAssertTrue(TodayGroupingMode.allCases.contains(.dayRing))
    }
}
