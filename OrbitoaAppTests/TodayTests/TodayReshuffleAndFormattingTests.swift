import Foundation
import XCTest

@testable import OrbitoaApp

final class TodayReshuffleSlotTests: XCTestCase {
    private var mondayCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        calendar.firstWeekday = 2
        calendar.locale = Locale(identifier: "en_US_POSIX")
        return calendar
    }

    private func makeDate(day: Int = 13, hour: Int = 0, minute: Int = 0) -> Date {
        let components = DateComponents(
            timeZone: TimeZone(secondsFromGMT: 0),
            year: 2026,
            month: 1,
            day: day,
            hour: hour,
            minute: minute
        )
        return mondayCalendar.date(from: components) ?? Date()
    }

    func testComputeReshuffleSlotsEmptyAndIneligibleTasks() {
        let day = makeDate(day: 13)
        let anchor = makeDate(day: 13, hour: 10, minute: 0)

        XCTAssertTrue(
            TodayReshuffleEngine.computeReshuffleSlots(
                for: [],
                startingAt: anchor,
                calendar: mondayCalendar
            ).isEmpty
        )

        let completed = OrbitoaTask(
            title: "Done",
            section: .morning,
            scheduledDate: day,
            startTime: makeDate(day: 13, hour: 8),
            isCompleted: true
        )
        let undatedAnytime = OrbitoaTask(title: "Anytime", section: .anytime)
        let datedAnytime = OrbitoaTask(
            title: "Dated anytime",
            section: .anytime,
            scheduledDate: day,
            startTime: makeDate(day: 13, hour: 9)
        )
        let undatedMorning = OrbitoaTask(title: "No date", section: .morning)
        let prevDay = OrbitoaTask(
            title: "Prev",
            section: .morning,
            scheduledDate: makeDate(day: 12),
            startTime: makeDate(day: 12, hour: 9)
        )
        let nextDay = OrbitoaTask(
            title: "Next",
            section: .morning,
            scheduledDate: makeDate(day: 14),
            startTime: makeDate(day: 14, hour: 9)
        )

        XCTAssertTrue(
            TodayReshuffleEngine.computeReshuffleSlots(
                for: [completed, undatedAnytime, datedAnytime, undatedMorning, prevDay, nextDay],
                startingAt: anchor,
                calendar: mondayCalendar
            ).isEmpty
        )
    }

    func testComputeReshuffleSlotsPacksChronologicallyWithBuffer() {
        let day = makeDate(day: 13)
        let anchor = makeDate(day: 13, hour: 10, minute: 0)

        let first = OrbitoaTask(
            title: "First",
            section: .morning,
            scheduledDate: nil,
            startTime: makeDate(day: 13, hour: 9),
            durationMinutes: 60
        )
        let second = OrbitoaTask(
            title: "Second",
            section: .day,
            scheduledDate: day,
            startTime: makeDate(day: 14, hour: 11),
            durationMinutes: 120
        )
        let third = OrbitoaTask(
            title: "Third",
            section: .evening,
            scheduledDate: day,
            startTime: makeDate(day: 15, hour: 18),
            durationMinutes: 30
        )

        let slots = TodayReshuffleEngine.computeReshuffleSlots(
            for: [third, second, first],
            startingAt: anchor,
            bufferMinutes: 5,
            dayEndHour: 22,
            calendar: mondayCalendar
        )

        XCTAssertEqual(slots.count, 3)
        XCTAssertEqual(slots[0].taskID, first.id)
        XCTAssertEqual(slots[0].newStartTime, makeDate(day: 13, hour: 10, minute: 0))
        XCTAssertEqual(slots[0].newSection, .morning)
        XCTAssertFalse(slots[0].movedToNextDay)

        XCTAssertEqual(slots[1].taskID, second.id)
        XCTAssertEqual(slots[1].newStartTime, makeDate(day: 13, hour: 11, minute: 5))
        XCTAssertEqual(slots[1].newSection, .morning)
        XCTAssertFalse(slots[1].movedToNextDay)

        XCTAssertEqual(slots[2].taskID, third.id)
        XCTAssertEqual(slots[2].newStartTime, makeDate(day: 13, hour: 13, minute: 10))
        XCTAssertEqual(slots[2].newSection, .day)
        XCTAssertFalse(slots[2].movedToNextDay)
    }

    func testComputeReshuffleSlotsExactDayEndBoundaryNegativeBufferAndRollover() {
        let day = makeDate(day: 13)
        let exactFitAnchor = makeDate(day: 13, hour: 21, minute: 30)

        let fitTask = OrbitoaTask(
            title: "Exact fit",
            section: .evening,
            scheduledDate: day,
            startTime: makeDate(day: 13, hour: 20),
            durationMinutes: 30
        )
        let exactSlots = TodayReshuffleEngine.computeReshuffleSlots(
            for: [fitTask],
            startingAt: exactFitAnchor,
            bufferMinutes: 5,
            dayEndHour: 22,
            calendar: mondayCalendar
        )
        XCTAssertEqual(exactSlots.count, 1)
        XCTAssertEqual(exactSlots[0].newStartTime, exactFitAnchor)
        XCTAssertEqual(exactSlots[0].newSection, .evening)
        XCTAssertFalse(exactSlots[0].movedToNextDay)

        let anchor = makeDate(day: 13, hour: 21, minute: 20)
        let taskA = OrbitoaTask(
            title: "Task A",
            section: .evening,
            scheduledDate: day,
            startTime: makeDate(day: 13, hour: 19),
            durationMinutes: 20
        )
        let taskB = OrbitoaTask(
            title: "Task B",
            section: .evening,
            scheduledDate: day,
            startTime: makeDate(day: 13, hour: 20),
            durationMinutes: 20
        )
        let taskC = OrbitoaTask(
            title: "Task C",
            section: .evening,
            scheduledDate: day,
            startTime: makeDate(day: 13, hour: 21),
            durationMinutes: 45
        )
        let taskD = OrbitoaTask(
            title: "Task D",
            section: .evening,
            scheduledDate: day,
            startTime: makeDate(day: 13, hour: 21, minute: 30),
            durationMinutes: 30
        )
        taskD.durationMinutes = 0

        let slots = TodayReshuffleEngine.computeReshuffleSlots(
            for: [taskA, taskB, taskC, taskD],
            startingAt: anchor,
            bufferMinutes: -10,
            dayEndHour: 22,
            calendar: mondayCalendar
        )

        XCTAssertEqual(slots.count, 4)
        XCTAssertEqual(slots[0].newStartTime, makeDate(day: 13, hour: 21, minute: 20))
        XCTAssertFalse(slots[0].movedToNextDay)

        XCTAssertEqual(slots[1].newStartTime, makeDate(day: 13, hour: 21, minute: 40))
        XCTAssertFalse(slots[1].movedToNextDay)

        XCTAssertEqual(slots[2].newStartTime, makeDate(day: 14, hour: 8, minute: 0))
        XCTAssertEqual(slots[2].newSection, .morning)
        XCTAssertTrue(slots[2].movedToNextDay)

        XCTAssertEqual(slots[3].newStartTime, makeDate(day: 14, hour: 8, minute: 45))
        XCTAssertEqual(slots[3].newSection, .morning)
        XCTAssertTrue(slots[3].movedToNextDay)
    }
}

final class TodayFormattingTests: XCTestCase {
    func testFormatTimeRangeDuration12Hour24HourNoonAndMidnight() {
        XCTAssertEqual(
            TodayReshuffleEngine.formatTimeRange(startTime: nil, durationMinutes: -5, use24Hour: false),
            "1m"
        )
        XCTAssertEqual(
            TodayReshuffleEngine.formatTimeRange(startTime: nil, durationMinutes: 0, use24Hour: false),
            "1m"
        )
        XCTAssertEqual(
            TodayReshuffleEngine.formatTimeRange(startTime: nil, durationMinutes: 30, use24Hour: false),
            "30m"
        )
        XCTAssertEqual(
            TodayReshuffleEngine.formatTimeRange(startTime: nil, durationMinutes: 60, use24Hour: true),
            "1h"
        )
        XCTAssertEqual(
            TodayReshuffleEngine.formatTimeRange(startTime: nil, durationMinutes: 90, use24Hour: true),
            "1h 30m"
        )
        XCTAssertEqual(
            TodayReshuffleEngine.formatTimeRange(startTime: nil, durationMinutes: 120, use24Hour: false),
            "2h"
        )

        let calendar = Calendar.current
        func localTime(_ hour: Int, _ minute: Int) -> Date {
            let comps = DateComponents(year: 2026, month: 1, day: 13, hour: hour, minute: minute)
            return calendar.date(from: comps) ?? Date()
        }

        let morning = localTime(10, 0)
        XCTAssertEqual(
            TodayReshuffleEngine.formatTimeRange(startTime: morning, durationMinutes: 90, use24Hour: false),
            "10.00 AM → 11.30 AM"
        )
        XCTAssertEqual(
            TodayReshuffleEngine.formatTimeRange(startTime: morning, durationMinutes: 90, use24Hour: true),
            "10:00 → 11:30"
        )

        let noonCross = localTime(11, 30)
        XCTAssertEqual(
            TodayReshuffleEngine.formatTimeRange(startTime: noonCross, durationMinutes: 60, use24Hour: false),
            "11.30 AM → 12.30 PM"
        )
        XCTAssertEqual(
            TodayReshuffleEngine.formatTimeRange(startTime: noonCross, durationMinutes: 60, use24Hour: true),
            "11:30 → 12:30"
        )

        let noonExact = localTime(12, 0)
        XCTAssertEqual(
            TodayReshuffleEngine.formatTimeRange(startTime: noonExact, durationMinutes: 30, use24Hour: false),
            "12.00 PM → 12.30 PM"
        )

        let midnightCross = localTime(23, 30)
        XCTAssertEqual(
            TodayReshuffleEngine.formatTimeRange(startTime: midnightCross, durationMinutes: 60, use24Hour: false),
            "11.30 PM → 12.30 AM"
        )
        XCTAssertEqual(
            TodayReshuffleEngine.formatTimeRange(startTime: midnightCross, durationMinutes: 60, use24Hour: true),
            "23:30 → 00:30"
        )

        let midnightExact = localTime(0, 0)
        XCTAssertEqual(
            TodayReshuffleEngine.formatTimeRange(startTime: midnightExact, durationMinutes: 30, use24Hour: false),
            "12.00 AM → 12.30 AM"
        )
        XCTAssertEqual(
            TodayReshuffleEngine.formatTimeRange(startTime: midnightExact, durationMinutes: 30, use24Hour: true),
            "00:00 → 00:30"
        )
    }
}
