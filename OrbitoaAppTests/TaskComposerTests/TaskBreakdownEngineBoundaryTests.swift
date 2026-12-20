import Foundation
import XCTest

@testable import OrbitoaApp

private struct TimeBoundaryCase {
    let input: String
    let expectedHour: Int
    let expectedMinute: Int
    let expectedSection: TimeOfDaySection
}

final class TaskBreakdownEngineBoundaryTests: XCTestCase {
    func testInferVisualStyleCoversEveningMorningArtAndNormalization() {
        let sleepStyle = TaskBreakdownEngine.inferVisualStyle(forTitle: "Bedtime journal")
        XCTAssertEqual(sleepStyle.emoji, "🌙")
        XCTAssertEqual(sleepStyle.color, .sky)

        let morningStyle = TaskBreakdownEngine.inferVisualStyle(forTitle: "Morning routine")
        XCTAssertEqual(morningStyle.emoji, "☀️")
        XCTAssertEqual(morningStyle.color, .peach)

        let artStyle = TaskBreakdownEngine.inferVisualStyle(forTitle: "Paint watercolor canvas")
        XCTAssertEqual(artStyle.emoji, "🎨")
        XCTAssertEqual(artStyle.color, .blush)

        let uppercaseStyle = TaskBreakdownEngine.inferVisualStyle(forTitle: "  LAUNDRY  ")
        XCTAssertEqual(uppercaseStyle.emoji, "🧺")
        XCTAssertEqual(uppercaseStyle.color, .sky)

        let emptyStyle = TaskBreakdownEngine.inferVisualStyle(forTitle: "")
        XCTAssertEqual(emptyStyle.emoji, "✅")
        XCTAssertEqual(emptyStyle.color, .lavender)
    }

    func testSuggestSubtasksCategoryUniquenessAndNotesPrecedence() {
        let allCategoryTitles = [
            "Fold clothes in dryer",
            "Wash dishes",
            "Review monthly budget",
            "Study flashcards",
            "Gentle yoga stretch",
            "Run grocery errand",
            "Follow dinner recipe",
            "Call dentist office",
            "Prepare project slides"
        ]
        let uniqueStepLists = Set(allCategoryTitles.map { TaskBreakdownEngine.suggestSubtasks(forTitle: $0) })
        XCTAssertEqual(uniqueStepLists.count, 9)

        let titleWins = TaskBreakdownEngine.suggestSubtasks(forTitle: "Do laundry", notes: "Pay bills")
        XCTAssertEqual(titleWins, TaskBreakdownEngine.suggestSubtasks(forTitle: "Do laundry"))
        XCTAssertNotEqual(titleWins, TaskBreakdownEngine.suggestSubtasks(forTitle: "Pay bills"))

        let emptyTitleMatchedNotes = TaskBreakdownEngine.suggestSubtasks(
            forTitle: "   ",
            notes: "Clean kitchen counters"
        )
        XCTAssertEqual(emptyTitleMatchedNotes, TaskBreakdownEngine.suggestSubtasks(forTitle: "Clean kitchen"))

        let emptyTitleUnmatchedNotes = TaskBreakdownEngine.suggestSubtasks(
            forTitle: "  \n ",
            notes: "General reminder"
        )
        let pureEmpty = TaskBreakdownEngine.suggestSubtasks(forTitle: "")
        XCTAssertEqual(emptyTitleUnmatchedNotes, pureEmpty)

        let trimmedCustom = TaskBreakdownEngine.suggestSubtasks(forTitle: "  Water ferns  ")
        XCTAssertTrue(trimmedCustom.contains { $0.contains("\"Water ferns\"") })
    }

    func testParseVoiceTranscriptDurationBoundaries() {
        XCTAssertEqual(TaskBreakdownEngine.parseVoiceTranscript("Walk dog for 1 minute").durationMinutes, 1)
        XCTAssertEqual(TaskBreakdownEngine.parseVoiceTranscript("Walk dog for 0 hours").durationMinutes, 30)
        XCTAssertEqual(TaskBreakdownEngine.parseVoiceTranscript("Walk dog for 0.0 hours").durationMinutes, 30)
        XCTAssertEqual(
            TaskBreakdownEngine.parseVoiceTranscript("Walk dog for 0 hours 0 minutes").durationMinutes,
            30
        )
        XCTAssertEqual(
            TaskBreakdownEngine.parseVoiceTranscript("Walk dog for 0 hours 15 minutes").durationMinutes,
            15
        )
        XCTAssertEqual(
            TaskBreakdownEngine.parseVoiceTranscript("Clean desk for 2 hrs and 15 mins").durationMinutes,
            135
        )

        let anHour = TaskBreakdownEngine.parseVoiceTranscript("Read book for an hour")
        XCTAssertEqual(anHour.durationMinutes, 60)
        XCTAssertEqual(anHour.title, "Read book")

        let oneHour = TaskBreakdownEngine.parseVoiceTranscript("Study Swift for one hour")
        XCTAssertEqual(oneHour.durationMinutes, 60)
        XCTAssertEqual(oneHour.title, "Study Swift")
    }

    func testParseVoiceTranscriptOversizedDurationBoundaries() {
        XCTAssertEqual(
            TaskBreakdownEngine.parseVoiceTranscript("Walk dog for 99999999999999999999 hours").durationMinutes,
            30
        )
        XCTAssertEqual(
            TaskBreakdownEngine.parseVoiceTranscript("Run errand for 1000000000000000000 hours 5 minutes").durationMinutes,
            30
        )
        XCTAssertEqual(
            TaskBreakdownEngine.parseVoiceTranscript("Study for 99999999999999999999 hours 5 minutes").durationMinutes,
            30
        )
        XCTAssertEqual(
            TaskBreakdownEngine.parseVoiceTranscript("Read for 99999999999999999999 minutes").durationMinutes,
            30
        )
        XCTAssertEqual(
            TaskBreakdownEngine.parseVoiceTranscript("Read for 9223372036854775807 minutes").durationMinutes,
            30
        )

        let hugeFloatHours = String(repeating: "9", count: 400) + " hours"
        XCTAssertEqual(TaskBreakdownEngine.parseVoiceTranscript("Task for \(hugeFloatHours)").durationMinutes, 30)

        XCTAssertEqual(TaskBreakdownEngine.parseVoiceTranscript("Deep work for 1440 hours").durationMinutes, 86_400)
        XCTAssertEqual(TaskBreakdownEngine.parseVoiceTranscript("Deep work for 1441 hours").durationMinutes, 30)
        XCTAssertEqual(TaskBreakdownEngine.parseVoiceTranscript("Deep work for 86400 minutes").durationMinutes, 86_400)
        XCTAssertEqual(TaskBreakdownEngine.parseVoiceTranscript("Deep work for 86401 minutes").durationMinutes, 30)
    }

    func testParseVoiceTranscriptClockTimeBoundaries() {
        let twelveThirtyAm = TaskBreakdownEngine.parseVoiceTranscript("Hydrate at 12:30 am")
        XCTAssertEqual(twelveThirtyAm.suggestedHour, 0)
        XCTAssertEqual(twelveThirtyAm.suggestedMinute, 30)
        XCTAssertEqual(twelveThirtyAm.section, .morning)

        let oneOhFivePm = TaskBreakdownEngine.parseVoiceTranscript("Call dentist at 1:05 p.m.")
        XCTAssertEqual(oneOhFivePm.suggestedHour, 13)
        XCTAssertEqual(oneOhFivePm.suggestedMinute, 5)
        XCTAssertEqual(oneOhFivePm.section, .day)

        let validBoundaries: [TimeBoundaryCase] = [
            TimeBoundaryCase(input: "Task at 0:00", expectedHour: 0, expectedMinute: 0, expectedSection: .morning),
            TimeBoundaryCase(input: "Task at 11:59", expectedHour: 11, expectedMinute: 59, expectedSection: .morning),
            TimeBoundaryCase(input: "Task at 12:00", expectedHour: 12, expectedMinute: 0, expectedSection: .day),
            TimeBoundaryCase(input: "Task at 16:59", expectedHour: 16, expectedMinute: 59, expectedSection: .day),
            TimeBoundaryCase(input: "Task at 17:00", expectedHour: 17, expectedMinute: 0, expectedSection: .evening),
            TimeBoundaryCase(input: "Task at 23:59", expectedHour: 23, expectedMinute: 59, expectedSection: .evening),
            TimeBoundaryCase(input: "Task at 4:59 pm", expectedHour: 16, expectedMinute: 59, expectedSection: .day),
            TimeBoundaryCase(input: "Task at 5:00 pm", expectedHour: 17, expectedMinute: 0, expectedSection: .evening)
        ]
        for testCase in validBoundaries {
            let parsed = TaskBreakdownEngine.parseVoiceTranscript(testCase.input)
            XCTAssertEqual(parsed.suggestedHour, testCase.expectedHour, "Hour mismatch for '\(testCase.input)'")
            XCTAssertEqual(
                parsed.suggestedMinute,
                testCase.expectedMinute,
                "Minute mismatch for '\(testCase.input)'"
            )
            XCTAssertEqual(
                parsed.section,
                testCase.expectedSection,
                "Section mismatch for '\(testCase.input)'"
            )
        }

        let invalidTimes = [
            "Meet at 0 am",
            "Meet at 0 pm",
            "Meet at 13 am",
            "Meet at 13 pm",
            "Meet at 9:60 am",
            "Meet at 24:00",
            "Meet at 25:00",
            "Meet at 12:60"
        ]
        for input in invalidTimes {
            let parsed = TaskBreakdownEngine.parseVoiceTranscript(input)
            XCTAssertNil(parsed.suggestedHour, "Expected nil hour for '\(input)'")
            XCTAssertNil(parsed.suggestedMinute, "Expected nil minute for '\(input)'")
        }
    }

    func testParseVoiceTranscriptSectionPrecedenceAndFillerCleanup() {
        let noon = TaskBreakdownEngine.parseVoiceTranscript("Eat lunch at noon")
        XCTAssertEqual(noon.section, .day)
        XCTAssertNil(noon.suggestedHour)

        let midday = TaskBreakdownEngine.parseVoiceTranscript("Walk at midday")
        XCTAssertEqual(midday.section, .day)

        let atNight = TaskBreakdownEngine.parseVoiceTranscript("Read at night")
        XCTAssertEqual(atNight.section, .evening)

        let morningTimeOverridesTonight = TaskBreakdownEngine.parseVoiceTranscript("Stretch at 8 am tonight")
        XCTAssertEqual(morningTimeOverridesTonight.suggestedHour, 8)
        XCTAssertEqual(morningTimeOverridesTonight.section, .morning)

        let eveningTimeOverridesMorning = TaskBreakdownEngine.parseVoiceTranscript(
            "Cook dinner at 18:00 this morning"
        )
        XCTAssertEqual(eveningTimeOverridesMorning.suggestedHour, 18)
        XCTAssertEqual(eveningTimeOverridesMorning.section, .evening)

        XCTAssertEqual(
            TaskBreakdownEngine.parseVoiceTranscript("Please remind me to pay bills").title,
            "Pay bills"
        )
        XCTAssertEqual(
            TaskBreakdownEngine.parseVoiceTranscript("Don't forget to water ferns").title,
            "Water ferns"
        )
        XCTAssertEqual(
            TaskBreakdownEngine.parseVoiceTranscript("I have to buy groceries").title,
            "Buy groceries"
        )
        XCTAssertEqual(
            TaskBreakdownEngine.parseVoiceTranscript("Create task to study Swift in the").title,
            "Study Swift"
        )
        XCTAssertEqual(
            TaskBreakdownEngine.parseVoiceTranscript("Todo: clean kitchen!").title,
            "Clean kitchen"
        )

        let fillerOnly = TaskBreakdownEngine.parseVoiceTranscript("Remind me to for 20 minutes at 9 am")
        XCTAssertEqual(fillerOnly.title, "Remind me to")
        XCTAssertEqual(fillerOnly.emoji, "✅")
        XCTAssertEqual(fillerOnly.badgeColor, .lavender)
        XCTAssertEqual(fillerOnly.durationMinutes, 20)
        XCTAssertEqual(fillerOnly.suggestedHour, 9)
        XCTAssertEqual(fillerOnly.section, .morning)
        XCTAssertEqual(TaskBreakdownEngine.parseVoiceTranscript("").title, "")
    }
}
