import Foundation
import XCTest

@testable import OrbitoaApp

final class RoutinesBoundaryTests: XCTestCase {
    private func makeUTCGregorianCalendar() -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        calendar.firstWeekday = 1
        calendar.locale = Locale(identifier: "en_US_POSIX")
        return calendar
    }

    func testWeekdaySanitizationAllBoundariesAndFormatters() {
        XCTAssertEqual(RoutinesCatalogEngine.sanitizeWeekdays([]), [])
        XCTAssertEqual(RoutinesCatalogEngine.sanitizeWeekdays([-10, 0, 8, 100]), [])
        XCTAssertEqual(RoutinesCatalogEngine.sanitizeWeekdays([7, 1, 0, 8, 1, 7]), [1, 7])

        XCTAssertEqual(RoutinesCatalogEngine.formatWeekdays([7, 6, 5, 4, 3, 2, 1, 0, 8, 2]), "Every day")
        XCTAssertEqual(RoutinesCatalogEngine.formatWeekdays([6, 5, 4, 3, 2, 2, 9]), "Weekdays")
        XCTAssertEqual(
            RoutinesCatalogEngine.formatWeekdays([2, 3, 4, 5, 6, 7]),
            "Mon, Tue, Wed, Thu, Fri, Sat"
        )
        XCTAssertEqual(RoutinesCatalogEngine.formatWeekdays([1]), "Sun")
        XCTAssertEqual(RoutinesCatalogEngine.formatWeekdays([7]), "Sat")

        let expectedShorts = [1: "Sun", 2: "Mon", 3: "Tue", 4: "Wed", 5: "Thu", 6: "Fri", 7: "Sat"]
        for (day, expected) in expectedShorts {
            XCTAssertEqual(RoutinesCatalogEngine.weekdayShortName(for: day), expected)
        }
        XCTAssertNil(RoutinesCatalogEngine.weekdayShortName(for: -1))
        XCTAssertNil(RoutinesCatalogEngine.weekdayShortName(for: 0))
        XCTAssertNil(RoutinesCatalogEngine.weekdayShortName(for: 8))

        let expectedLetters = [1: "S", 2: "M", 3: "T", 4: "W", 5: "T", 6: "F", 7: "S"]
        for (day, expected) in expectedLetters {
            XCTAssertEqual(RoutinesCatalogEngine.weekdayLetter(for: day), expected)
        }
        XCTAssertEqual(RoutinesCatalogEngine.weekdayLetter(for: -1), "")
        XCTAssertEqual(RoutinesCatalogEngine.weekdayLetter(for: 0), "")
        XCTAssertEqual(RoutinesCatalogEngine.weekdayLetter(for: 8), "")
    }

    func testDurationClampingAndFormattingBoundaries() {
        let defaultStep = RoutineStepDraft()
        XCTAssertEqual(defaultStep.title, "")
        XCTAssertEqual(defaultStep.emoji, "🔹")
        XCTAssertEqual(defaultStep.durationMinutes, 5)

        let anchor = Date(timeIntervalSince1970: 1_700_000_000)
        let zeroStep = RoutineScheduledStep(
            id: UUID(),
            title: "Breathe",
            emoji: "💧",
            sortOrder: 0,
            startTime: anchor,
            durationMinutes: 0,
            section: .morning
        )
        XCTAssertEqual(zeroStep.durationMinutes, 1)
        XCTAssertEqual(zeroStep.endTime, anchor.addingTimeInterval(60))

        let negativeStep = RoutineScheduledStep(
            id: UUID(),
            title: "Pause",
            emoji: "✨",
            sortOrder: 1,
            startTime: anchor,
            durationMinutes: -5,
            section: .morning
        )
        XCTAssertEqual(negativeStep.durationMinutes, 1)

        XCTAssertEqual(
            RoutinesCatalogEngine.totalDurationMinutes(for: [RoutineStepDraft(title: "Min", durationMinutes: 1)]),
            1
        )
        XCTAssertEqual(RoutinesCatalogEngine.formatDuration(-5), "1m")
        XCTAssertEqual(RoutinesCatalogEngine.formatDuration(1), "1m")
        XCTAssertEqual(RoutinesCatalogEngine.formatDuration(59), "59m")
        XCTAssertEqual(RoutinesCatalogEngine.formatDuration(61), "1h 1m")
        XCTAssertEqual(RoutinesCatalogEngine.formatDuration(120), "2h")
        XCTAssertEqual(RoutinesCatalogEngine.formatDuration(125), "2h 5m")
    }

    func testOrderedStepsDeterministicTieBreakers() {
        let emptyRoutine = RoutineTemplate(title: "Empty", steps: [])
        XCTAssertTrue(RoutinesCatalogEngine.orderedSteps(from: emptyRoutine).isEmpty)

        let lowUUID = UUID(uuidString: "00000000-0000-0000-0000-000000000001") ?? UUID()
        let highUUID = UUID(uuidString: "FFFFFFFF-FFFF-FFFF-FFFF-FFFFFFFFFFFF") ?? UUID()

        let stepBeta = RoutineStep(id: lowUUID, title: "Beta", durationMinutes: 5, sortOrder: 0)
        let stepAlpha = RoutineStep(id: highUUID, title: "alpha", durationMinutes: 5, sortOrder: 0)
        let tieTitleRoutine = RoutineTemplate(title: "Tie Title", steps: [stepBeta, stepAlpha])
        XCTAssertEqual(
            RoutinesCatalogEngine.orderedSteps(from: tieTitleRoutine).map(\.title),
            ["alpha", "Beta"]
        )

        let sameTitleHigh = RoutineStep(id: highUUID, title: "Breath", durationMinutes: 5, sortOrder: 2)
        let sameTitleLow = RoutineStep(id: lowUUID, title: "breath", durationMinutes: 5, sortOrder: 2)
        let tieIDRoutine = RoutineTemplate(title: "Tie ID", steps: [sameTitleHigh, sameTitleLow])
        XCTAssertEqual(
            RoutinesCatalogEngine.orderedSteps(from: tieIDRoutine).map(\.id),
            [lowUUID, highUUID]
        )
    }

    func testFilterRoutinesAllSectionsTieBreakersAndEmptyResults() {
        XCTAssertTrue(
            RoutinesCatalogEngine.filterRoutines([], section: nil, query: "", onlyActive: false).isEmpty
        )

        let lowUUID = UUID(uuidString: "00000000-0000-0000-0000-000000000001") ?? UUID()
        let highUUID = UUID(uuidString: "FFFFFFFF-FFFF-FFFF-FFFF-FFFFFFFFFFFF") ?? UUID()

        let anytime = RoutineTemplate(title: "Anytime", section: .anytime, isActive: true)
        let morning = RoutineTemplate(title: "Morning", section: .morning, isActive: true)
        let dayHigh = RoutineTemplate(id: highUUID, title: "Sprint", section: .day, isActive: true)
        let dayLow = RoutineTemplate(id: lowUUID, title: "Sprint", section: .day, isActive: true)
        let eveningPaused = RoutineTemplate(title: "Evening", section: .evening, isActive: false)

        let sorted = RoutinesCatalogEngine.filterRoutines(
            [eveningPaused, dayHigh, morning, anytime, dayLow],
            section: nil,
            query: "",
            onlyActive: false
        )
        XCTAssertEqual(sorted.map(\.id), [anytime.id, morning.id, lowUUID, highUUID, eveningPaused.id])

        let activeAcrossAll = RoutinesCatalogEngine.filterRoutines(
            [eveningPaused, morning, anytime],
            section: nil,
            query: "",
            onlyActive: true
        )
        XCTAssertEqual(activeAcrossAll.map(\.title), ["Anytime", "Morning"])

        let byTitle = RoutinesCatalogEngine.filterRoutines(
            [anytime, morning],
            section: nil,
            query: "morn",
            onlyActive: false
        )
        XCTAssertEqual(byTitle.map(\.title), ["Morning"])

        let noMatch = RoutinesCatalogEngine.filterRoutines(
            [anytime, morning],
            section: nil,
            query: "nonexistent",
            onlyActive: false
        )
        XCTAssertTrue(noMatch.isEmpty)
    }

    func testFilterBlueprintsSectionAndQueryVariants() {
        XCTAssertEqual(RoutinesCatalogEngine.filterBlueprints(section: nil, query: "").count, 6)
        XCTAssertEqual(RoutinesCatalogEngine.filterBlueprints(section: nil, query: "   ").count, 6)
        XCTAssertEqual(
            RoutinesCatalogEngine.filterBlueprints(section: .day, query: "").map(\.title),
            ["Deep Focus Reset", "Study Sprint"]
        )
        XCTAssertEqual(
            RoutinesCatalogEngine.filterBlueprints(section: .anytime, query: "").map(\.title),
            ["Sunday Reset"]
        )
        XCTAssertEqual(
            RoutinesCatalogEngine.filterBlueprints(section: .evening, query: "").map(\.title),
            ["Evening Wind-Down"]
        )
        XCTAssertEqual(
            RoutinesCatalogEngine.filterBlueprints(section: nil, query: "sensory warm-up").map(\.title),
            ["ADHD Gentle Start"]
        )
        XCTAssertEqual(
            RoutinesCatalogEngine.filterBlueprints(section: nil, query: "BRAIN DUMP INBOX").map(\.title),
            ["Sunday Reset"]
        )
        XCTAssertEqual(
            RoutinesCatalogEngine.filterBlueprints(section: nil, query: "Launch").map(\.title),
            ["Morning Launch"]
        )
        XCTAssertTrue(RoutinesCatalogEngine.filterBlueprints(section: .morning, query: "Study").isEmpty)
        XCTAssertTrue(RoutinesCatalogEngine.filterBlueprints(section: nil, query: "zzzz").isEmpty)
    }
}

final class RoutinesScheduleValidationBoundaryTests: XCTestCase {
    private func makeUTCGregorianCalendar() -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        calendar.firstWeekday = 1
        calendar.locale = Locale(identifier: "en_US_POSIX")
        return calendar
    }

    func testScheduledStepsSectionDefaultsTransitionsAndDurationClamp() throws {
        let calendar = makeUTCGregorianCalendar()
        let date = try XCTUnwrap(
            calendar.date(from: DateComponents(timeZone: calendar.timeZone, year: 2026, month: 5, day: 20))
        )

        let zeroDurationStep = RoutineStep(title: "Quick check", durationMinutes: 5, sortOrder: 10)
        zeroDurationStep.durationMinutes = 0
        let secondStep = RoutineStep(title: "Wrap", durationMinutes: 10, sortOrder: 20)

        let dayRoutine = RoutineTemplate(title: "Day", section: .day, steps: [zeroDurationStep, secondStep])
        let daySlots = RoutinesCatalogEngine.scheduledSteps(for: dayRoutine, on: date, calendar: calendar)
        XCTAssertEqual(calendar.component(.hour, from: daySlots[0].startTime), 12)
        XCTAssertEqual(daySlots[0].durationMinutes, 1)
        XCTAssertEqual(daySlots.map(\.sortOrder), [0, 1])
        XCTAssertEqual(daySlots[1].startTime, daySlots[0].startTime.addingTimeInterval(60))

        let eveningRoutine = RoutineTemplate(title: "Evening", section: .evening, steps: [secondStep])
        let eveningSlots = RoutinesCatalogEngine.scheduledSteps(for: eveningRoutine, on: date, calendar: calendar)
        XCTAssertEqual(calendar.component(.hour, from: eveningSlots[0].startTime), 18)

        let anytimeRoutine = RoutineTemplate(title: "Any", section: .anytime, steps: [secondStep])
        let anytimeSlots = RoutinesCatalogEngine.scheduledSteps(for: anytimeRoutine, on: date, calendar: calendar)
        XCTAssertEqual(calendar.component(.hour, from: anytimeSlots[0].startTime), 9)

        let noonAnchor = try XCTUnwrap(
            calendar.date(
                from: DateComponents(timeZone: calendar.timeZone, year: 2026, month: 1, day: 1, hour: 11, minute: 50)
            )
        )
        let fifteenMin = RoutineStep(title: "Prep", durationMinutes: 15, sortOrder: 0)
        let fiveMin = RoutineStep(title: "Focus", durationMinutes: 5, sortOrder: 1)
        let crossMorningDay = RoutineTemplate(title: "Cross", section: .morning, steps: [fifteenMin, fiveMin])
        let morningDaySlots = RoutinesCatalogEngine.scheduledSteps(
            for: crossMorningDay,
            on: date,
            startingAt: noonAnchor,
            calendar: calendar
        )
        XCTAssertEqual(morningDaySlots[0].section, .morning)
        XCTAssertEqual(morningDaySlots[1].section, .day)

        let eveningAnchor = try XCTUnwrap(
            calendar.date(
                from: DateComponents(timeZone: calendar.timeZone, year: 2026, month: 1, day: 1, hour: 16, minute: 55)
            )
        )
        let dayEveningSlots = RoutinesCatalogEngine.scheduledSteps(
            for: crossMorningDay,
            on: date,
            startingAt: eveningAnchor,
            calendar: calendar
        )
        XCTAssertEqual(dayEveningSlots[0].section, .day)
        XCTAssertEqual(dayEveningSlots[1].section, .evening)
    }

    func testValidateRoutineDraftExactMessagesAndBoundaries() {
        let defaultDraft = RoutineEditorDraft(
            title: "Morning",
            weekdays: [1, 2],
            steps: [RoutineStepDraft(title: "Hydrate", durationMinutes: 5)]
        )
        XCTAssertTrue(RoutinesCatalogEngine.validateRoutineDraft(defaultDraft).isValid)

        var draft = RoutineEditorDraft(
            title: "Valid",
            weekdays: [],
            steps: [RoutineStepDraft(title: "Step", durationMinutes: 1)]
        )
        XCTAssertTrue(RoutinesCatalogEngine.validateRoutineDraft(draft).isValid)

        draft.weekdays = [1, 7]
        XCTAssertTrue(RoutinesCatalogEngine.validateRoutineDraft(draft).isValid)

        for badDay in [-1, 0, 8] {
            draft.weekdays = [2, badDay]
            let result = RoutinesCatalogEngine.validateRoutineDraft(draft)
            XCTAssertFalse(result.isValid)
            XCTAssertEqual(result.issues, [.invalidWeekdays])
            XCTAssertEqual(result.errorMessage, "Selected weekdays must be between Sunday and Saturday.")
        }

        draft.weekdays = [2]
        draft.title = "\n\t "
        let emptyTitleResult = RoutinesCatalogEngine.validateRoutineDraft(draft)
        XCTAssertEqual(emptyTitleResult.issues, [.emptyTitle])
        XCTAssertEqual(emptyTitleResult.errorMessage, "Please enter a routine name.")

        draft.title = "Routine"
        draft.steps = []
        let noStepsResult = RoutinesCatalogEngine.validateRoutineDraft(draft)
        XCTAssertEqual(noStepsResult.issues, [.noSteps])
        XCTAssertEqual(noStepsResult.errorMessage, "Add at least one step to your routine.")

        draft.steps = [
            RoutineStepDraft(title: "Good", durationMinutes: 5),
            RoutineStepDraft(title: "  ", durationMinutes: 1)
        ]
        let emptyStepResult = RoutinesCatalogEngine.validateRoutineDraft(draft)
        XCTAssertEqual(emptyStepResult.issues, [.emptyStepTitle])
        XCTAssertEqual(emptyStepResult.errorMessage, "Each routine step needs a title.")

        draft.steps = [
            RoutineStepDraft(title: "Good", durationMinutes: 1),
            RoutineStepDraft(title: "Bad", durationMinutes: 0)
        ]
        let zeroDurationResult = RoutinesCatalogEngine.validateRoutineDraft(draft)
        XCTAssertEqual(zeroDurationResult.issues, [.invalidStepDuration])
        XCTAssertEqual(zeroDurationResult.errorMessage, "Step durations must be at least 1 minute.")

        draft.steps[1].durationMinutes = -3
        let negativeDurationResult = RoutinesCatalogEngine.validateRoutineDraft(draft)
        XCTAssertEqual(negativeDurationResult.issues, [.invalidStepDuration])
    }
}
