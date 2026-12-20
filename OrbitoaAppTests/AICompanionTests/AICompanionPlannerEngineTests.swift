import Foundation
import XCTest

@testable import OrbitoaApp

final class AICompanionPlannerEngineTests: XCTestCase {
    private var utcCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        return calendar
    }

    private func makeDate(year: Int = 2026, month: Int = 6, day: Int = 15, hour: Int, minute: Int) throws -> Date {
        let components = DateComponents(year: year, month: month, day: day, hour: hour, minute: minute)
        return try XCTUnwrap(utcCalendar.date(from: components))
    }

    func testSplitBrainDumpSegmentsHandlesSeparatorsBulletsAndPreservesInternalAnd() {
        let input = """
        - Wash and fold laundry;
        * Pay bills, check budget
        • Call dentist and then buy groceries
        1. Vacuum living room then stretch for 15 minutes
        2)
        """
        let segments = AICompanionPlannerEngine.splitBrainDumpSegments(input)
        XCTAssertEqual(
            segments,
            [
                "Wash and fold laundry",
                "Pay bills",
                "check budget",
                "Call dentist",
                "buy groceries",
                "Vacuum living room",
                "stretch for 15 minutes"
            ]
        )
    }

    func testSplitBrainDumpSegmentsPreservesNumberCommasAndFiltersBlanks() {
        XCTAssertTrue(AICompanionPlannerEngine.splitBrainDumpSegments("   \n\t ; , ").isEmpty)

        let segments = AICompanionPlannerEngine.splitBrainDumpSegments(
            "Save 1,000 dollars, review 2,500 budget;   \n[ ] Email Alex"
        )
        XCTAssertEqual(segments, ["Save 1,000 dollars", "review 2,500 budget", "Email Alex"])
    }

    func testSplitBrainDumpSegmentsCapsAtMaxTaskCount() {
        let manyItems = (1...14).map { "Task number \($0)" }.joined(separator: "\n")
        let segments = AICompanionPlannerEngine.splitBrainDumpSegments(manyItems)
        XCTAssertEqual(segments.count, AICompanionPlannerEngine.maxTaskCount)
        XCTAssertEqual(segments.first, "Task number 1")
        XCTAssertEqual(segments.last, "Task number 10")
    }

    func testBuildSchedulePlanEmptyAndConversationalInputs() {
        let emptyResult = AICompanionPlannerEngine.buildSchedulePlan(from: "   \n ")
        XCTAssertTrue(emptyResult.proposals.isEmpty)
        XCTAssertNil(emptyResult.suggestedAction)
        XCTAssertEqual(emptyResult.orbMood, .idle)
        XCTAssertFalse(emptyResult.replyText.isEmpty)

        let greetingResult = AICompanionPlannerEngine.buildSchedulePlan(from: "Hello!")
        XCTAssertTrue(greetingResult.proposals.isEmpty)
        XCTAssertEqual(greetingResult.orbMood, .waving)

        let thanksResult = AICompanionPlannerEngine.buildSchedulePlan(from: "Thank you!")
        XCTAssertTrue(thanksResult.proposals.isEmpty)
        XCTAssertEqual(thanksResult.orbMood, .happy)
    }

    func testBuildSchedulePlanPacksNonOverlappingTasksWithFiveMinuteBuffers() throws {
        let anchor = try makeDate(hour: 10, minute: 0)
        let existing = OrbitoaTask(
            title: "Morning standup",
            section: .morning,
            scheduledDate: utcCalendar.startOfDay(for: anchor),
            startTime: anchor,
            durationMinutes: 30
        )

        let result = AICompanionPlannerEngine.buildSchedulePlan(
            from: "Do laundry for 40 minutes, pay bills for 20 minutes, then cook dinner at 6:00 pm",
            referenceDate: anchor,
            existingTasks: [existing],
            calendar: utcCalendar
        )

        XCTAssertEqual(result.orbMood, .happy)
        XCTAssertNil(result.suggestedAction)
        XCTAssertEqual(result.proposals.count, 3)

        let first = result.proposals[0]
        XCTAssertEqual(first.title, "Do laundry")
        XCTAssertEqual(first.emoji, "🧺")
        XCTAssertEqual(first.badgeColor, .sky)
        XCTAssertEqual(first.durationMinutes, 40)
        XCTAssertFalse(first.subtasks.isEmpty)
        XCTAssertEqual(first.suggestedStartTime, try makeDate(hour: 10, minute: 35))
        XCTAssertEqual(first.section, .morning)

        let second = result.proposals[1]
        XCTAssertEqual(second.title, "Pay bills")
        XCTAssertEqual(second.emoji, "💳")
        XCTAssertEqual(second.badgeColor, .butter)
        XCTAssertEqual(second.durationMinutes, 20)
        XCTAssertEqual(second.suggestedStartTime, try makeDate(hour: 11, minute: 20))

        let third = result.proposals[2]
        XCTAssertEqual(third.title, "Then cook dinner")
        XCTAssertEqual(third.emoji, "🥗")
        XCTAssertEqual(third.suggestedStartTime, try makeDate(hour: 18, minute: 0))
        XCTAssertEqual(third.section, .evening)
    }

    func testBuildSchedulePlanShiftsExplicitTimeWhenCollidingWithExistingTask() throws {
        let anchor = try makeDate(hour: 13, minute: 0)
        let existingStart = try makeDate(hour: 14, minute: 0)
        let existing = OrbitoaTask(
            title: "Client call",
            section: .day,
            scheduledDate: utcCalendar.startOfDay(for: anchor),
            startTime: existingStart,
            durationMinutes: 45
        )

        let result = AICompanionPlannerEngine.buildSchedulePlan(
            from: "Deep work at 2:15 pm for 30 minutes",
            referenceDate: anchor,
            existingTasks: [existing],
            calendar: utcCalendar
        )

        XCTAssertEqual(result.proposals.count, 1)
        let proposal = result.proposals[0]
        XCTAssertEqual(proposal.suggestedStartTime, try makeDate(hour: 14, minute: 50))
        XCTAssertEqual(proposal.section, .day)
    }

    func testBuildSchedulePlanRollsAutoPackedTaskToNextMorningPastTenPM() throws {
        let lateAnchor = try makeDate(hour: 21, minute: 45)
        let result = AICompanionPlannerEngine.buildSchedulePlan(
            from: "Organize desk for 30 minutes",
            referenceDate: lateAnchor,
            existingTasks: [],
            calendar: utcCalendar
        )

        XCTAssertEqual(result.proposals.count, 1)
        let proposal = result.proposals[0]
        XCTAssertEqual(proposal.suggestedStartTime, try makeDate(day: 16, hour: 8, minute: 0))
        XCTAssertEqual(proposal.section, .morning)
    }

    func testBuildSchedulePlanDetectsReshuffleIntentWithAndWithoutTasks() throws {
        let anchor = try makeDate(hour: 15, minute: 0)
        let emptyReshuffle = AICompanionPlannerEngine.buildSchedulePlan(
            from: "I am behind schedule, please reshuffle my tasks",
            referenceDate: anchor,
            existingTasks: [],
            calendar: utcCalendar
        )
        XCTAssertTrue(emptyReshuffle.proposals.isEmpty)
        XCTAssertNil(emptyReshuffle.suggestedAction)
        XCTAssertEqual(emptyReshuffle.orbMood, .happy)

        let dayStart = utcCalendar.startOfDay(for: anchor)
        let taskA = OrbitoaTask(
            title: "Draft notes",
            section: .morning,
            scheduledDate: dayStart,
            startTime: try makeDate(hour: 9, minute: 0),
            durationMinutes: 60
        )
        let taskB = OrbitoaTask(
            title: "Evening tidy",
            section: .evening,
            scheduledDate: dayStart,
            startTime: try makeDate(hour: 19, minute: 0),
            durationMinutes: 420
        )

        let populatedReshuffle = AICompanionPlannerEngine.buildSchedulePlan(
            from: "Can we move my tasks?",
            referenceDate: anchor,
            existingTasks: [taskA, taskB],
            calendar: utcCalendar
        )
        XCTAssertTrue(populatedReshuffle.proposals.isEmpty)
        XCTAssertEqual(populatedReshuffle.orbMood, .happy)
        let action = try XCTUnwrap(populatedReshuffle.suggestedAction)
        XCTAssertEqual(action.slotCount, 2)
        XCTAssertEqual(action.movedToNextDayCount, 1)
        XCTAssertFalse(action.isApplied)
    }

    func testBuildSchedulePlanSupportsStarterPlanningPhrase() throws {
        let anchor = try makeDate(hour: 13, minute: 0)
        let result = AICompanionPlannerEngine.buildSchedulePlan(
            from: "Plan my afternoon",
            referenceDate: anchor,
            existingTasks: [],
            calendar: utcCalendar
        )

        XCTAssertEqual(result.proposals.count, 3)
        XCTAssertEqual(result.orbMood, .happy)
    }
}
