import Foundation
import XCTest

@testable import NebliiApp

final class TaskBreakdownEngineTests: XCTestCase {
    func testInferVisualStyleMatchesCategoriesAndFallsBack() {
        XCTAssertEqual(TaskBreakdownEngine.inferVisualStyle(forTitle: "Do laundry").emoji, "🧺")
        XCTAssertEqual(TaskBreakdownEngine.inferVisualStyle(forTitle: "Do laundry").color, .sky)

        XCTAssertEqual(TaskBreakdownEngine.inferVisualStyle(forTitle: "Clean kitchen").emoji, "🧹")
        XCTAssertEqual(TaskBreakdownEngine.inferVisualStyle(forTitle: "Clean kitchen").color, .mint)

        XCTAssertEqual(TaskBreakdownEngine.inferVisualStyle(forTitle: "Pay my bills").emoji, "💳")
        XCTAssertEqual(TaskBreakdownEngine.inferVisualStyle(forTitle: "Pay my bills").color, .butter)

        XCTAssertEqual(TaskBreakdownEngine.inferVisualStyle(forTitle: "Study biology exam").emoji, "📚")
        XCTAssertEqual(TaskBreakdownEngine.inferVisualStyle(forTitle: "Study biology exam").color, .lavender)

        XCTAssertEqual(TaskBreakdownEngine.inferVisualStyle(forTitle: "Deep work sprint").emoji, "🧠")
        XCTAssertEqual(TaskBreakdownEngine.inferVisualStyle(forTitle: "Deep work sprint").color, .lavender)

        XCTAssertEqual(TaskBreakdownEngine.inferVisualStyle(forTitle: "Cook pasta dinner").emoji, "🥗")
        XCTAssertEqual(TaskBreakdownEngine.inferVisualStyle(forTitle: "Cook pasta dinner").color, .sage)

        XCTAssertEqual(TaskBreakdownEngine.inferVisualStyle(forTitle: "Buy groceries").emoji, "🛒")
        XCTAssertEqual(TaskBreakdownEngine.inferVisualStyle(forTitle: "Buy groceries").color, .cream)

        XCTAssertEqual(TaskBreakdownEngine.inferVisualStyle(forTitle: "Morning workout").emoji, "🏃")
        XCTAssertEqual(TaskBreakdownEngine.inferVisualStyle(forTitle: "Morning workout").color, .mint)

        XCTAssertEqual(TaskBreakdownEngine.inferVisualStyle(forTitle: "Call dentist").emoji, "📞")
        XCTAssertEqual(TaskBreakdownEngine.inferVisualStyle(forTitle: "Call dentist").color, .peach)

        XCTAssertEqual(TaskBreakdownEngine.inferVisualStyle(forTitle: "Unrelated mystery").emoji, "✅")
        XCTAssertEqual(TaskBreakdownEngine.inferVisualStyle(forTitle: "Unrelated mystery").color, .lavender)

        XCTAssertEqual(TaskBreakdownEngine.inferVisualStyle(forTitle: "   ").emoji, "✅")
        XCTAssertEqual(TaskBreakdownEngine.inferVisualStyle(forTitle: "   ").color, .lavender)
    }

    func testSuggestSubtasksCoversAllCategoriesAndUniversalFallback() {
        let categories = [
            "Do laundry",
            "Clean living room",
            "Study for exam",
            "Work on presentation",
            "Pay monthly bills",
            "Cook dinner",
            "Pick up groceries",
            "Evening workout",
            "Call doctor and email form"
        ]

        for title in categories {
            let steps = TaskBreakdownEngine.suggestSubtasks(forTitle: title)
            XCTAssertGreaterThanOrEqual(steps.count, 3, "Expected >=3 steps for '\(title)'")
            XCTAssertLessThanOrEqual(steps.count, 5, "Expected <=5 steps for '\(title)'")
            XCTAssertTrue(steps.allSatisfy { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty })
        }

        let laundrySteps = TaskBreakdownEngine.suggestSubtasks(forTitle: "Do laundry")
        let billsSteps = TaskBreakdownEngine.suggestSubtasks(forTitle: "Pay bills")
        XCTAssertNotEqual(laundrySteps, billsSteps)

        let notesMatched = TaskBreakdownEngine.suggestSubtasks(
            forTitle: "Saturday block",
            notes: "Wash towels and fold clothes"
        )
        XCTAssertEqual(notesMatched, laundrySteps)

        // Unmatched generic title without AI returns empty instead of boilerplate filler.
        let unmatchedSteps = TaskBreakdownEngine.suggestSubtasks(forTitle: "Reorganize photo archive")
        XCTAssertTrue(unmatchedSteps.isEmpty)

        // Explicit multi-line notes are extracted as concrete steps.
        let noteSteps = TaskBreakdownEngine.suggestSubtasks(
            forTitle: "Reorganize photo archive",
            notes: "- Export camera roll\n- Remove blurry duplicates\n- Back up to SSD"
        )
        XCTAssertEqual(noteSteps, ["Export camera roll", "Remove blurry duplicates", "Back up to SSD"])

        let blankSteps = TaskBreakdownEngine.suggestSubtasks(forTitle: "   \n  ", notes: "  ")
        XCTAssertTrue(blankSteps.isEmpty)
    }

    func testParseVoiceTranscriptDurationFormats() {
        XCTAssertEqual(
            TaskBreakdownEngine.parseVoiceTranscript("Do laundry for 30 minutes").durationMinutes,
            30
        )
        XCTAssertEqual(
            TaskBreakdownEngine.parseVoiceTranscript("Study Swift for 45m").durationMinutes,
            45
        )
        XCTAssertEqual(
            TaskBreakdownEngine.parseVoiceTranscript("Deep work for 1 hour").durationMinutes,
            60
        )
        XCTAssertEqual(
            TaskBreakdownEngine.parseVoiceTranscript("Project sprint for 2 hours").durationMinutes,
            120
        )
        XCTAssertEqual(
            TaskBreakdownEngine.parseVoiceTranscript("Cook dinner for 1.5 hours").durationMinutes,
            90
        )
        XCTAssertEqual(
            TaskBreakdownEngine.parseVoiceTranscript("Read book for 1 hour 30 minutes").durationMinutes,
            90
        )
        XCTAssertEqual(
            TaskBreakdownEngine.parseVoiceTranscript("Write report for 1h 15m").durationMinutes,
            75
        )
        XCTAssertEqual(
            TaskBreakdownEngine.parseVoiceTranscript("Quick stretch for half an hour").durationMinutes,
            30
        )
        XCTAssertEqual(
            TaskBreakdownEngine.parseVoiceTranscript("Call mom for 15 mins").durationMinutes,
            15
        )
        XCTAssertEqual(
            TaskBreakdownEngine.parseVoiceTranscript("Water the plants").durationMinutes,
            30
        )
        XCTAssertEqual(
            TaskBreakdownEngine.parseVoiceTranscript("Walk dog for 0 minutes").durationMinutes,
            30
        )
    }

    func testParseVoiceTranscriptTimesAndSections() {
        let morningTime = TaskBreakdownEngine.parseVoiceTranscript("Pay bills at 9:30 am")
        XCTAssertEqual(morningTime.suggestedHour, 9)
        XCTAssertEqual(morningTime.suggestedMinute, 30)
        XCTAssertEqual(morningTime.section, .morning)

        let afternoonTime = TaskBreakdownEngine.parseVoiceTranscript("Call Alex at 3 pm")
        XCTAssertEqual(afternoonTime.suggestedHour, 15)
        XCTAssertEqual(afternoonTime.suggestedMinute, 0)
        XCTAssertEqual(afternoonTime.section, .day)

        let noonTime = TaskBreakdownEngine.parseVoiceTranscript("Lunch at 12 pm")
        XCTAssertEqual(noonTime.suggestedHour, 12)
        XCTAssertEqual(noonTime.suggestedMinute, 0)
        XCTAssertEqual(noonTime.section, .day)

        let midnightTime = TaskBreakdownEngine.parseVoiceTranscript("Journal at 12 am")
        XCTAssertEqual(midnightTime.suggestedHour, 0)
        XCTAssertEqual(midnightTime.suggestedMinute, 0)
        XCTAssertEqual(midnightTime.section, .morning)

        let twentyFourEvening = TaskBreakdownEngine.parseVoiceTranscript("Cook dinner at 18:45")
        XCTAssertEqual(twentyFourEvening.suggestedHour, 18)
        XCTAssertEqual(twentyFourEvening.suggestedMinute, 45)
        XCTAssertEqual(twentyFourEvening.section, .evening)

        let twentyFourDay = TaskBreakdownEngine.parseVoiceTranscript("Team sync at 14:00")
        XCTAssertEqual(twentyFourDay.suggestedHour, 14)
        XCTAssertEqual(twentyFourDay.suggestedMinute, 0)
        XCTAssertEqual(twentyFourDay.section, .day)

        let morningWord = TaskBreakdownEngine.parseVoiceTranscript("Stretch in the morning")
        XCTAssertNil(morningWord.suggestedHour)
        XCTAssertNil(morningWord.suggestedMinute)
        XCTAssertEqual(morningWord.section, .morning)

        let afternoonWord = TaskBreakdownEngine.parseVoiceTranscript("Buy groceries in the afternoon")
        XCTAssertNil(afternoonWord.suggestedHour)
        XCTAssertEqual(afternoonWord.section, .day)

        let eveningWord = TaskBreakdownEngine.parseVoiceTranscript("Do laundry tonight")
        XCTAssertNil(eveningWord.suggestedHour)
        XCTAssertEqual(eveningWord.section, .evening)

        let anytimeWord = TaskBreakdownEngine.parseVoiceTranscript("Organize desk")
        XCTAssertNil(anytimeWord.suggestedHour)
        XCTAssertEqual(anytimeWord.section, .anytime)

        let invalidTime = TaskBreakdownEngine.parseVoiceTranscript("Meet at 25:99")
        XCTAssertNil(invalidTime.suggestedHour)
        XCTAssertNil(invalidTime.suggestedMinute)
    }

    func testParseVoiceTranscriptStripsFillersAndHandlesEmptyInput() {
        let bills = TaskBreakdownEngine.parseVoiceTranscript("Remind me to pay my bills for 20 minutes")
        XCTAssertEqual(bills.title, "Pay my bills")
        XCTAssertEqual(bills.durationMinutes, 20)
        XCTAssertEqual(bills.emoji, "💳")
        XCTAssertEqual(bills.badgeColor, .butter)

        let clean = TaskBreakdownEngine.parseVoiceTranscript(
            "I need to clean the kitchen in the morning for 45m"
        )
        XCTAssertEqual(clean.title, "Clean the kitchen")
        XCTAssertEqual(clean.section, .morning)
        XCTAssertEqual(clean.durationMinutes, 45)
        XCTAssertEqual(clean.emoji, "🧹")
        XCTAssertEqual(clean.badgeColor, .mint)

        let call = TaskBreakdownEngine.parseVoiceTranscript("Add task to call Alex at 3:15 pm")
        XCTAssertEqual(call.title, "Call Alex")
        XCTAssertEqual(call.suggestedHour, 15)
        XCTAssertEqual(call.suggestedMinute, 15)
        XCTAssertEqual(call.section, .day)
        XCTAssertEqual(call.emoji, "📞")

        let empty = TaskBreakdownEngine.parseVoiceTranscript("   \n\t ")
        XCTAssertEqual(empty.title, "")
        XCTAssertEqual(empty.durationMinutes, 30)
        XCTAssertEqual(empty.section, .anytime)
        XCTAssertNil(empty.suggestedHour)
        XCTAssertNil(empty.suggestedMinute)
        XCTAssertEqual(empty.emoji, "✅")
        XCTAssertEqual(empty.badgeColor, .lavender)
    }
}
