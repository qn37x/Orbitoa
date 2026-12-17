import Foundation
import XCTest

@testable import OrbitoaApp

final class AICompanionSplittingBoundaryTests: XCTestCase {
    private var utcCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        return calendar
    }

    private func makeDate(hour: Int, minute: Int) throws -> Date {
        let components = DateComponents(year: 2026, month: 6, day: 15, hour: hour, minute: minute)
        return try XCTUnwrap(utcCalendar.date(from: components))
    }

    func testSplitBrainDumpSegmentsCapBoundariesAndLineEndings() {
        let nineItems = (1...9).map { "Item \($0)" }.joined(separator: "\r\n")
        XCTAssertEqual(AICompanionPlannerEngine.splitBrainDumpSegments(nineItems).count, 9)

        let tenItems = (1...10).map { "Item \($0)" }.joined(separator: "\r")
        let tenResult = AICompanionPlannerEngine.splitBrainDumpSegments(tenItems)
        XCTAssertEqual(tenResult.count, 10)
        XCTAssertEqual(tenResult.last, "Item 10")

        let elevenItems = (1...11).map { "Item \($0)" }.joined(separator: "\n")
        let elevenResult = AICompanionPlannerEngine.splitBrainDumpSegments(elevenItems)
        XCTAssertEqual(elevenResult.count, 10)
        XCTAssertEqual(elevenResult.last, "Item 10")

        let singleLineTwelve = (1...12).map { "Errand \($0)" }.joined(separator: ", ")
        let cappedSingleLine = AICompanionPlannerEngine.splitBrainDumpSegments(singleLineTwelve)
        XCTAssertEqual(cappedSingleLine.count, 10)
        XCTAssertEqual(cappedSingleLine.last, "Errand 10")

        let checkboxes = "[x] Pay rent.\r\n[X] Water plants;\r2) Call mom."
        XCTAssertEqual(
            AICompanionPlannerEngine.splitBrainDumpSegments(checkboxes),
            ["Pay rent", "Water plants", "Call mom"]
        )
    }

    func testSplitBrainDumpSegmentsCommaLookaroundsAndTransitions() {
        let numericInput = "Transfer 1,000,000 dollars, pay 2,500 rent AND THEN call Bob Then stretch."
        XCTAssertEqual(
            AICompanionPlannerEngine.splitBrainDumpSegments(numericInput),
            ["Transfer 1,000,000 dollars", "pay 2,500 rent", "call Bob", "stretch"]
        )

        XCTAssertEqual(AICompanionPlannerEngine.splitBrainDumpSegments("Buy 2, pay 3"), ["Buy 2, pay 3"])
        XCTAssertEqual(AICompanionPlannerEngine.splitBrainDumpSegments("Part one,2"), ["Part one,2"])
        XCTAssertEqual(
            AICompanionPlannerEngine.splitBrainDumpSegments("Buy two, pay 3"),
            ["Buy two", "pay 3"]
        )
    }

    func testConversationalVariantsStartersAndEmptyTitleFallback() throws {
        let anchor = try makeDate(hour: 10, minute: 0)

        let hiPlan = AICompanionPlannerEngine.buildSchedulePlan(from: "Hi?", referenceDate: anchor)
        XCTAssertEqual(hiPlan.orbMood, .waving)
        XCTAssertTrue(hiPlan.proposals.isEmpty)

        let thanksPlan = AICompanionPlannerEngine.buildSchedulePlan(from: "THANKS!!!", referenceDate: anchor)
        XCTAssertEqual(thanksPlan.orbMood, .happy)
        XCTAssertTrue(thanksPlan.proposals.isEmpty)

        let taskWithGreeting = AICompanionPlannerEngine.buildSchedulePlan(
            from: "Hey call dentist for 15 minutes",
            referenceDate: anchor,
            calendar: utcCalendar
        )
        XCTAssertEqual(taskWithGreeting.proposals.count, 1)
        XCTAssertTrue(taskWithGreeting.replyText.contains("Here is a gentle block for"))

        for phrase in ["Plan my morning!", "plan my evening", "Plan my day?"] {
            let starter = AICompanionPlannerEngine.buildSchedulePlan(
                from: phrase,
                referenceDate: anchor,
                calendar: utcCalendar
            )
            XCTAssertEqual(starter.proposals.count, 3)
            XCTAssertEqual(starter.orbMood, .happy)
            XCTAssertTrue(starter.replyText.contains("I turned your brain dump into 3 calm"))
        }

        let onlyMetadata = AICompanionPlannerEngine.buildSchedulePlan(
            from: "for 30 minutes at 2:00 pm",
            referenceDate: anchor,
            calendar: utcCalendar
        )
        XCTAssertTrue(onlyMetadata.proposals.isEmpty)
        XCTAssertEqual(onlyMetadata.orbMood, .idle)
        XCTAssertTrue(onlyMetadata.replyText.contains("Pay bills"))

        let mixedMetadata = AICompanionPlannerEngine.buildSchedulePlan(
            from: "at 2:00 pm, Call dentist",
            referenceDate: anchor,
            calendar: utcCalendar
        )
        XCTAssertEqual(mixedMetadata.proposals.count, 1)
        XCTAssertEqual(mixedMetadata.proposals.first?.title, "Call dentist")
    }
}

final class AICompanionSchedulingBoundaryTests: XCTestCase {
    private var utcCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        return calendar
    }

    private func makeDate(day: Int = 15, hour: Int, minute: Int) throws -> Date {
        let components = DateComponents(year: 2026, month: 6, day: day, hour: hour, minute: minute)
        return try XCTUnwrap(utcCalendar.date(from: components))
    }

    func testDurationClampSectionAnchorsAndCursorBoundaries() throws {
        let morningAnchor = try makeDate(hour: 10, minute: 0)

        let durationResult = AICompanionPlannerEngine.buildSchedulePlan(
            from: "Sip water for 2 minutes, Stretch for 5 minutes, Read book for 6 minutes",
            referenceDate: morningAnchor,
            calendar: utcCalendar
        )
        XCTAssertEqual(durationResult.proposals.map(\.durationMinutes), [5, 5, 6])

        let eveningFromMorning = AICompanionPlannerEngine.buildSchedulePlan(
            from: "Tidy kitchen in the evening for 20 minutes",
            referenceDate: morningAnchor,
            calendar: utcCalendar
        )
        XCTAssertEqual(eveningFromMorning.proposals.first?.suggestedStartTime, try makeDate(hour: 18, minute: 0))
        XCTAssertEqual(eveningFromMorning.proposals.first?.section, .evening)

        let eveningAnchor = try makeDate(hour: 19, minute: 0)
        let eveningLate = AICompanionPlannerEngine.buildSchedulePlan(
            from: "Tidy kitchen in the evening for 20 minutes",
            referenceDate: eveningAnchor,
            calendar: utcCalendar
        )
        XCTAssertEqual(eveningLate.proposals.first?.suggestedStartTime, eveningAnchor)

        let futureExplicit = AICompanionPlannerEngine.buildSchedulePlan(
            from: "Cook dinner at 6:00 pm for 30 minutes, pay bills for 15 minutes",
            referenceDate: morningAnchor,
            calendar: utcCalendar
        )
        XCTAssertEqual(futureExplicit.proposals[0].suggestedStartTime, try makeDate(hour: 18, minute: 0))
        XCTAssertEqual(futureExplicit.proposals[1].suggestedStartTime, morningAnchor)

        let endingAtCursor = AICompanionPlannerEngine.buildSchedulePlan(
            from: "Morning call at 9:30 am for 30 minutes, pay bills for 15 minutes",
            referenceDate: morningAnchor,
            calendar: utcCalendar
        )
        XCTAssertEqual(endingAtCursor.proposals[0].suggestedStartTime, try makeDate(hour: 9, minute: 30))
        XCTAssertEqual(endingAtCursor.proposals[1].suggestedStartTime, try makeDate(hour: 10, minute: 5))

        let endingBeforeCursor = AICompanionPlannerEngine.buildSchedulePlan(
            from: "Morning call at 9:00 am for 30 minutes, pay bills for 15 minutes",
            referenceDate: morningAnchor,
            calendar: utcCalendar
        )
        XCTAssertEqual(endingBeforeCursor.proposals[0].suggestedStartTime, try makeDate(hour: 9, minute: 0))
        XCTAssertEqual(endingBeforeCursor.proposals[1].suggestedStartTime, morningAnchor)
    }

    func testBusyIntervalFiltersAndTouchingBoundaries() throws {
        let anchor = try makeDate(hour: 10, minute: 0)
        let dayStart = utcCalendar.startOfDay(for: anchor)
        let completedTask = OrbitoaTask(
            title: "Done task",
            section: .morning,
            scheduledDate: dayStart,
            startTime: anchor,
            durationMinutes: 60,
            isCompleted: true
        )
        let unscheduledTask = OrbitoaTask(title: "Anytime", section: .anytime, durationMinutes: 60)
        let nextDayTask = OrbitoaTask(
            title: "Tomorrow",
            section: .morning,
            scheduledDate: try makeDate(day: 16, hour: 0, minute: 0),
            startTime: try makeDate(day: 16, hour: 10, minute: 0),
            durationMinutes: 60
        )

        let clearResult = AICompanionPlannerEngine.buildSchedulePlan(
            from: "Pay bills for 15 minutes",
            referenceDate: anchor,
            existingTasks: [completedTask, unscheduledTask, nextDayTask],
            calendar: utcCalendar
        )
        XCTAssertEqual(clearResult.proposals.first?.suggestedStartTime, anchor)

        let zeroBlocker = OrbitoaTask(
            title: "Ping",
            section: .morning,
            scheduledDate: dayStart,
            startTime: anchor,
            durationMinutes: 0
        )
        let afterZero = AICompanionPlannerEngine.buildSchedulePlan(
            from: "Pay bills for 15 minutes",
            referenceDate: anchor,
            existingTasks: [zeroBlocker],
            calendar: utcCalendar
        )
        XCTAssertEqual(afterZero.proposals.first?.suggestedStartTime, try makeDate(hour: 10, minute: 6))

        let blockTen = OrbitoaTask(
            title: "Standup",
            section: .morning,
            scheduledDate: dayStart,
            startTime: anchor,
            durationMinutes: 30
        )
        let blockEleven = OrbitoaTask(
            title: "Sync",
            section: .morning,
            scheduledDate: dayStart,
            startTime: try makeDate(hour: 11, minute: 0),
            durationMinutes: 30
        )
        let touching = AICompanionPlannerEngine.buildSchedulePlan(
            from: "Check email at 10:30 am for 30 minutes",
            referenceDate: anchor,
            existingTasks: [blockTen, blockEleven],
            calendar: utcCalendar
        )
        XCTAssertEqual(touching.proposals.first?.suggestedStartTime, try makeDate(hour: 10, minute: 30))
    }

    func testDayEndBoundariesAndExplicitLateTask() throws {
        let exactTenPMFit = AICompanionPlannerEngine.buildSchedulePlan(
            from: "Wind down for 30 minutes",
            referenceDate: try makeDate(hour: 21, minute: 30),
            calendar: utcCalendar
        )
        XCTAssertEqual(exactTenPMFit.proposals.first?.suggestedStartTime, try makeDate(hour: 21, minute: 30))

        let oneMinPastTenPM = AICompanionPlannerEngine.buildSchedulePlan(
            from: "Wind down for 30 minutes, Journal for 15 minutes",
            referenceDate: try makeDate(hour: 21, minute: 31),
            calendar: utcCalendar
        )
        XCTAssertEqual(oneMinPastTenPM.proposals[0].suggestedStartTime, try makeDate(day: 16, hour: 8, minute: 0))
        XCTAssertEqual(oneMinPastTenPM.proposals[1].suggestedStartTime, try makeDate(day: 16, hour: 8, minute: 35))

        let explicitLate = AICompanionPlannerEngine.buildSchedulePlan(
            from: "Read book at 10:30 pm for 30 minutes",
            referenceDate: try makeDate(hour: 21, minute: 31),
            calendar: utcCalendar
        )
        XCTAssertEqual(explicitLate.proposals.first?.suggestedStartTime, try makeDate(hour: 22, minute: 30))
    }

    func testReshuffleReplyTextPluralizationAndRolloverCounts() throws {
        let anchor = try makeDate(hour: 15, minute: 0)
        let dayStart = utcCalendar.startOfDay(for: anchor)
        let shortA = OrbitoaTask(
            title: "Task A",
            section: .morning,
            scheduledDate: dayStart,
            startTime: try makeDate(hour: 9, minute: 0),
            durationMinutes: 30
        )
        let shortB = OrbitoaTask(
            title: "Task B",
            section: .day,
            scheduledDate: dayStart,
            startTime: try makeDate(hour: 12, minute: 0),
            durationMinutes: 30
        )
        let oneToday = AICompanionPlannerEngine.buildSchedulePlan(
            from: "RUNNING LATE",
            referenceDate: anchor,
            existingTasks: [shortA],
            calendar: utcCalendar
        )
        XCTAssertTrue(oneToday.replyText.contains("1 remaining task"))
        XCTAssertFalse(oneToday.replyText.contains("tomorrow morning"))

        let twoToday = AICompanionPlannerEngine.buildSchedulePlan(
            from: "repack my day",
            referenceDate: anchor,
            existingTasks: [shortA, shortB],
            calendar: utcCalendar
        )
        XCTAssertTrue(twoToday.replyText.contains("2 remaining tasks"))
        XCTAssertFalse(twoToday.replyText.contains("tomorrow morning"))

        let longA = OrbitoaTask(
            title: "Long A",
            section: .day,
            scheduledDate: dayStart,
            startTime: try makeDate(hour: 13, minute: 0),
            durationMinutes: 450
        )
        let longB = OrbitoaTask(
            title: "Long B",
            section: .evening,
            scheduledDate: dayStart,
            startTime: try makeDate(hour: 18, minute: 0),
            durationMinutes: 60
        )
        let twoRollover = AICompanionPlannerEngine.buildSchedulePlan(
            from: "reorganize my day",
            referenceDate: anchor,
            existingTasks: [shortA, longA, longB],
            calendar: utcCalendar
        )
        XCTAssertTrue(twoRollover.replyText.contains("3 remaining tasks"))
        XCTAssertTrue(twoRollover.replyText.contains("2 tasks will roll into tomorrow morning"))
        XCTAssertEqual(twoRollover.suggestedAction?.movedToNextDayCount, 2)
    }
}
