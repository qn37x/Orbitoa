import Foundation
import XCTest

@testable import OrbitoaApp

private enum TodayEngineTestDate {
    static var mondayCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        calendar.firstWeekday = 2
        calendar.locale = Locale(identifier: "en_US_POSIX")
        return calendar
    }

    static func makeDate(
        year: Int = 2026,
        month: Int = 1,
        day: Int = 13,
        hour: Int = 0,
        minute: Int = 0
    ) -> Date {
        let components = DateComponents(
            timeZone: TimeZone(secondsFromGMT: 0),
            year: year,
            month: month,
            day: day,
            hour: hour,
            minute: minute
        )
        return mondayCalendar.date(from: components) ?? Date()
    }
}

final class TodayReshuffleEngineTests: XCTestCase {
    func testWeekDaysSevenConsecutiveDaysSelectionAndTodayFlags() {
        let calendar = TodayEngineTestDate.mondayCalendar
        let tuesdayLate = TodayEngineTestDate.makeDate(day: 13, hour: 23, minute: 45)
        let tuesdayEarly = TodayEngineTestDate.makeDate(day: 13, hour: 1, minute: 15)
        let days = TodayReshuffleEngine.weekDays(
            containing: tuesdayLate,
            today: tuesdayEarly,
            calendar: calendar
        )

        XCTAssertEqual(days.count, 7)
        XCTAssertEqual(days.map(\.dayNumber), [12, 13, 14, 15, 16, 17, 18])
        XCTAssertEqual(days.map(\.weekdayLetter), ["M", "T", "W", "T", "F", "S", "S"])
        XCTAssertEqual(days.filter(\.isSelected).count, 1)
        XCTAssertEqual(days.filter(\.isSelected).map(\.dayNumber), [13])
        XCTAssertEqual(days.filter(\.isToday).count, 1)
        XCTAssertEqual(days.filter(\.isToday).map(\.dayNumber), [13])
        XCTAssertEqual(days.first?.id, days.first?.date)

        for index in 1..<days.count {
            let expected = calendar.date(byAdding: .day, value: 1, to: days[index - 1].date)
            XCTAssertEqual(days[index].date, expected)
        }

        let mondayDays = TodayReshuffleEngine.weekDays(
            containing: TodayEngineTestDate.makeDate(day: 12, hour: 0),
            today: tuesdayEarly,
            calendar: calendar
        )
        XCTAssertEqual(mondayDays.map(\.dayNumber), [12, 13, 14, 15, 16, 17, 18])
        XCTAssertEqual(mondayDays.filter(\.isSelected).map(\.dayNumber), [12])

        let sundayDays = TodayReshuffleEngine.weekDays(
            containing: TodayEngineTestDate.makeDate(day: 18, hour: 23, minute: 59),
            today: tuesdayEarly,
            calendar: calendar
        )
        XCTAssertEqual(sundayDays.map(\.dayNumber), [12, 13, 14, 15, 16, 17, 18])
        XCTAssertEqual(sundayDays.filter(\.isSelected).map(\.dayNumber), [18])
    }

    func testWeekDaysMonthYearBoundaryAndOutOfWeekToday() {
        let calendar = TodayEngineTestDate.mondayCalendar
        let dec31 = TodayEngineTestDate.makeDate(year: 2025, month: 12, day: 31, hour: 14)
        let jan1 = TodayEngineTestDate.makeDate(year: 2026, month: 1, day: 1, hour: 8)
        let crossYear = TodayReshuffleEngine.weekDays(
            containing: dec31,
            today: jan1,
            calendar: calendar
        )

        XCTAssertEqual(crossYear.count, 7)
        XCTAssertEqual(crossYear.map(\.dayNumber), [29, 30, 31, 1, 2, 3, 4])
        XCTAssertEqual(
            crossYear.map { calendar.component(.month, from: $0.date) },
            [12, 12, 12, 1, 1, 1, 1]
        )
        XCTAssertEqual(
            crossYear.map { calendar.component(.year, from: $0.date) },
            [2025, 2025, 2025, 2026, 2026, 2026, 2026]
        )
        XCTAssertEqual(crossYear.filter(\.isSelected).map(\.dayNumber), [31])
        XCTAssertEqual(crossYear.filter(\.isToday).map(\.dayNumber), [1])

        let nextWeek = TodayReshuffleEngine.weekDays(
            containing: TodayEngineTestDate.makeDate(year: 2026, month: 1, day: 21, hour: 12),
            today: jan1,
            calendar: calendar
        )
        XCTAssertEqual(nextWeek.count, 7)
        XCTAssertTrue(nextWeek.allSatisfy { !$0.isToday })
        XCTAssertEqual(nextWeek.filter(\.isSelected).count, 1)
        XCTAssertEqual(nextWeek.filter(\.isSelected).map(\.dayNumber), [21])
    }

    func testFilterTasksDayBoundariesStartTimeFallbackAndAnytimeToggle() {
        let calendar = TodayEngineTestDate.mondayCalendar
        let prevDay = TodayEngineTestDate.makeDate(day: 12, hour: 23, minute: 59)
        let day = TodayEngineTestDate.makeDate(day: 13)
        let nextDay = TodayEngineTestDate.makeDate(day: 14, hour: 0, minute: 0)

        let undatedAnytime = OrbitoaTask(title: "Pay bills", section: .anytime)
        let undatedMorning = OrbitoaTask(title: "Undated morning", section: .morning)
        let datedAnytime = OrbitoaTask(title: "Dated anytime", section: .anytime, scheduledDate: day)
        let nextDayAnytime = OrbitoaTask(
            title: "Next day anytime",
            section: .anytime,
            scheduledDate: nextDay
        )
        let startOnlyAnytime = OrbitoaTask(
            title: "Start-only anytime",
            section: .anytime,
            scheduledDate: nil,
            startTime: TodayEngineTestDate.makeDate(day: 13, hour: 15)
        )
        let startOnlyDay = OrbitoaTask(
            title: "Start-only day",
            section: .day,
            scheduledDate: nil,
            startTime: TodayEngineTestDate.makeDate(day: 13, hour: 13)
        )
        let scheduledPrecedence = OrbitoaTask(
            title: "Scheduled wins",
            section: .morning,
            scheduledDate: day,
            startTime: nextDay
        )
        let prevDayTask = OrbitoaTask(title: "Prev day", section: .evening, startTime: prevDay)
        let nextDayTask = OrbitoaTask(
            title: "Next day",
            section: .morning,
            scheduledDate: nextDay,
            startTime: nextDay
        )
        let morningTask = OrbitoaTask(title: "Morning", section: .morning, scheduledDate: day)

        let all = [
            undatedAnytime, undatedMorning, datedAnytime, nextDayAnytime,
            startOnlyAnytime, startOnlyDay, scheduledPrecedence,
            prevDayTask, nextDayTask, morningTask
        ]

        let withAnytime = TodayReshuffleEngine.filterTasks(
            all,
            forDay: day,
            includeAnytime: true,
            calendar: calendar
        )
        XCTAssertEqual(
            Set(withAnytime.map(\.title)),
            [
                "Pay bills", "Dated anytime", "Start-only anytime",
                "Start-only day", "Scheduled wins", "Morning"
            ]
        )

        let timedOnly = TodayReshuffleEngine.filterTasks(
            all,
            forDay: day,
            includeAnytime: false,
            calendar: calendar
        )
        XCTAssertEqual(
            Set(timedOnly.map(\.title)),
            ["Start-only day", "Scheduled wins", "Morning"]
        )
    }
}

final class TodayTaskSortTests: XCTestCase {
    func testSortTasksAllOptionsDistinctValuesAndEmptyInput() {
        for option in TaskSortOption.allCases {
            XCTAssertTrue(TodayReshuffleEngine.sortTasks([], by: option).isEmpty)
        }

        let taskA = OrbitoaTask(
            title: "Zebra review",
            section: .morning,
            priority: .low,
            startTime: TodayEngineTestDate.makeDate(hour: 8, minute: 0),
            durationMinutes: 60,
            sortOrder: 0
        )
        let taskB = OrbitoaTask(
            title: "alpha sprint",
            section: .morning,
            priority: .high,
            startTime: TodayEngineTestDate.makeDate(hour: 10, minute: 0),
            durationMinutes: 15,
            sortOrder: 1
        )
        let taskC = OrbitoaTask(
            title: "Middle task",
            section: .anytime,
            priority: .medium,
            startTime: nil,
            durationMinutes: 30,
            sortOrder: 2
        )

        let chronoA = TodayReshuffleEngine.sortTasks([taskC, taskB, taskA], by: .chronological)
        XCTAssertEqual(chronoA.map(\.title), ["Zebra review", "alpha sprint", "Middle task"])

        let chronoB = TodayReshuffleEngine.sortTasks([taskA, taskC], by: .chronological)
        XCTAssertEqual(chronoB.map(\.title), ["Zebra review", "Middle task"])

        let byPriority = TodayReshuffleEngine.sortTasks([taskA, taskC, taskB], by: .priority)
        XCTAssertEqual(byPriority.map(\.title), ["alpha sprint", "Middle task", "Zebra review"])

        let byDuration = TodayReshuffleEngine.sortTasks([taskA, taskC, taskB], by: .duration)
        XCTAssertEqual(byDuration.map(\.title), ["alpha sprint", "Middle task", "Zebra review"])

        let byAlpha = TodayReshuffleEngine.sortTasks([taskA, taskC, taskB], by: .alphabetical)
        XCTAssertEqual(byAlpha.map(\.title), ["alpha sprint", "Middle task", "Zebra review"])
    }

    func testSortTasksChronologicalTieBreakers() {
        let baseTime = TodayEngineTestDate.makeDate(hour: 9, minute: 0)
        let createdEarly = TodayEngineTestDate.makeDate(hour: 6, minute: 0)
        let createdLate = TodayEngineTestDate.makeDate(hour: 7, minute: 0)
        let lowID = UUID(uuidString: "00000000-0000-0000-0000-000000000001") ?? UUID()
        let highID = UUID(uuidString: "00000000-0000-0000-0000-000000000002") ?? UUID()

        let bySort0 = OrbitoaTask(
            title: "Sort 0",
            startTime: baseTime,
            sortOrder: 0,
            createdAt: createdLate
        )
        let bySort1 = OrbitoaTask(
            title: "Sort 1",
            startTime: baseTime,
            sortOrder: 1,
            createdAt: createdEarly
        )
        let byCreatedEarly = OrbitoaTask(
            title: "Z-early",
            startTime: baseTime,
            sortOrder: 2,
            createdAt: createdEarly
        )
        let byTitleAlpha = OrbitoaTask(
            title: "alpha",
            startTime: baseTime,
            sortOrder: 2,
            createdAt: createdLate
        )
        let byIdLow = OrbitoaTask(
            id: lowID,
            title: "Beta",
            startTime: baseTime,
            sortOrder: 2,
            createdAt: createdLate
        )
        let byIdHigh = OrbitoaTask(
            id: highID,
            title: "beta",
            startTime: baseTime,
            sortOrder: 2,
            createdAt: createdLate
        )

        let sorted = TodayReshuffleEngine.sortTasks(
            [byIdHigh, byTitleAlpha, byIdLow, byCreatedEarly, bySort1, bySort0],
            by: .chronological
        )
        XCTAssertEqual(sorted.map(\.id), [
            bySort0.id, bySort1.id, byCreatedEarly.id, byTitleAlpha.id, byIdLow.id, byIdHigh.id
        ])

        let unscheduledA = OrbitoaTask(title: "U1", startTime: nil, sortOrder: 1, createdAt: createdEarly)
        let unscheduledB = OrbitoaTask(title: "U0", startTime: nil, sortOrder: 0, createdAt: createdLate)
        XCTAssertEqual(
            TodayReshuffleEngine.sortTasks([unscheduledA, unscheduledB], by: .chronological).map(\.title),
            ["U0", "U1"]
        )
    }

    func testSortTasksPriorityDurationAndAlphabeticalTieBreakers() {
        let earlyHigh = OrbitoaTask(
            title: "Focus",
            priority: .high,
            startTime: TodayEngineTestDate.makeDate(hour: 8),
            durationMinutes: 25
        )
        let lateHigh = OrbitoaTask(
            title: "focus",
            priority: .high,
            startTime: TodayEngineTestDate.makeDate(hour: 11),
            durationMinutes: 25
        )

        XCTAssertEqual(
            TodayReshuffleEngine.sortTasks([lateHigh, earlyHigh], by: .priority).map(\.id),
            [earlyHigh.id, lateHigh.id]
        )
        XCTAssertEqual(
            TodayReshuffleEngine.sortTasks([lateHigh, earlyHigh], by: .duration).map(\.id),
            [earlyHigh.id, lateHigh.id]
        )
        XCTAssertEqual(
            TodayReshuffleEngine.sortTasks([lateHigh, earlyHigh], by: .alphabetical).map(\.id),
            [earlyHigh.id, lateHigh.id]
        )
    }
}
