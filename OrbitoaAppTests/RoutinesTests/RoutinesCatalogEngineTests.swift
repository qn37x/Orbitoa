import Foundation
import XCTest

@testable import OrbitoaApp

final class RoutinesCatalogEngineTests: XCTestCase {
    private func makeUTCGregorianCalendar() -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        calendar.firstWeekday = 1
        calendar.locale = Locale(identifier: "en_US_POSIX")
        return calendar
    }

    func testBuiltInBlueprintsCoverAllSectionsAndNamedTemplates() {
        let blueprints = RoutinesCatalogEngine.builtInBlueprints
        XCTAssertEqual(blueprints.count, 6)
        XCTAssertEqual(Set(blueprints.map(\.id)).count, 6)

        let titles = Set(blueprints.map(\.title))
        XCTAssertTrue(titles.contains("Morning Launch"))
        XCTAssertTrue(titles.contains("ADHD Gentle Start"))
        XCTAssertTrue(titles.contains("Deep Focus Reset"))
        XCTAssertTrue(titles.contains("Study Sprint"))
        XCTAssertTrue(titles.contains("Evening Wind-Down"))
        XCTAssertTrue(titles.contains("Sunday Reset"))

        let sections = Set(blueprints.map(\.section))
        XCTAssertEqual(sections, Set(TimeOfDaySection.allCases))

        for blueprint in blueprints {
            XCTAssertFalse(blueprint.summary.isEmpty)
            XCTAssertFalse(blueprint.emoji.isEmpty)
            XCTAssertFalse(blueprint.steps.isEmpty)
            XCTAssertGreaterThan(blueprint.totalDurationMinutes, 0)
            XCTAssertFalse(blueprint.formattedWeekdays.isEmpty)
            XCTAssertEqual(RoutinesCatalogEngine.blueprint(for: blueprint.id), blueprint)
        }
        XCTAssertNil(RoutinesCatalogEngine.blueprint(for: UUID()))
    }

    func testFormatWeekdaysAndSanitizeEdgeCases() {
        XCTAssertEqual(RoutinesCatalogEngine.formatWeekdays([]), "No days")
        XCTAssertEqual(RoutinesCatalogEngine.formatWeekdays([0, -1, 8, 99]), "No days")
        XCTAssertEqual(RoutinesCatalogEngine.formatWeekdays([1, 2, 3, 4, 5, 6, 7]), "Every day")
        XCTAssertEqual(RoutinesCatalogEngine.formatWeekdays([2, 3, 4, 5, 6]), "Weekdays")
        XCTAssertEqual(RoutinesCatalogEngine.formatWeekdays([1, 7]), "Weekends")
        XCTAssertEqual(RoutinesCatalogEngine.formatWeekdays([7, 1, 7]), "Weekends")
        XCTAssertEqual(RoutinesCatalogEngine.formatWeekdays([2, 4, 6]), "Mon, Wed, Fri")
        XCTAssertEqual(RoutinesCatalogEngine.formatWeekdays([6, 2, 4, 2, 0, 8]), "Mon, Wed, Fri")
        XCTAssertEqual(RoutinesCatalogEngine.sanitizeWeekdays([5, 0, 2, 5, 8]), [2, 5])

        XCTAssertEqual(RoutinesCatalogEngine.weekdayShortName(for: 1), "Sun")
        XCTAssertEqual(RoutinesCatalogEngine.weekdayShortName(for: 7), "Sat")
        XCTAssertNil(RoutinesCatalogEngine.weekdayShortName(for: 0))
        XCTAssertNil(RoutinesCatalogEngine.weekdayShortName(for: 8))
        XCTAssertEqual(RoutinesCatalogEngine.weekdayLetter(for: 1), "S")
        XCTAssertEqual(RoutinesCatalogEngine.weekdayLetter(for: 4), "W")
        XCTAssertEqual(RoutinesCatalogEngine.weekdayLetter(for: 9), "")
    }

    func testTotalDurationClampingAndFormatting() {
        let steps = [
            RoutineStepDraft(title: "Zero", durationMinutes: 0),
            RoutineStepDraft(title: "Negative", durationMinutes: -10),
            RoutineStepDraft(title: "Focus", durationMinutes: 25)
        ]
        XCTAssertEqual(RoutinesCatalogEngine.totalDurationMinutes(for: []), 0)
        XCTAssertEqual(RoutinesCatalogEngine.totalDurationMinutes(for: steps), 27)

        XCTAssertEqual(RoutinesCatalogEngine.formatDuration(0), "1m")
        XCTAssertEqual(RoutinesCatalogEngine.formatDuration(25), "25m")
        XCTAssertEqual(RoutinesCatalogEngine.formatDuration(60), "1h")
        XCTAssertEqual(RoutinesCatalogEngine.formatDuration(75), "1h 15m")
    }

    func testFilterRoutinesAppliesFiltersAndDeterministicSort() {
        let anytime = RoutineTemplate(
            title: "Anytime Reset",
            summary: "Clear clutter",
            section: .anytime,
            isActive: true,
            steps: [RoutineStep(title: "Desk wipe", durationMinutes: 5)]
        )
        let morningPaused = RoutineTemplate(
            title: "Alpha Morning",
            section: .morning,
            isActive: false
        )
        let morningActiveB = RoutineTemplate(
            title: "Beta Morning",
            section: .morning,
            isActive: true
        )
        let morningActiveA = RoutineTemplate(
            title: "Aardvark Morning",
            section: .morning,
            isActive: true
        )
        let evening = RoutineTemplate(
            title: "Wind Down",
            summary: "Calm breath",
            section: .evening,
            isActive: true
        )
        let input = [evening, morningPaused, morningActiveB, anytime, morningActiveA]

        let allSorted = RoutinesCatalogEngine.filterRoutines(
            input,
            section: nil,
            query: "   ",
            onlyActive: false
        )
        XCTAssertEqual(
            allSorted.map(\.title),
            ["Anytime Reset", "Aardvark Morning", "Beta Morning", "Alpha Morning", "Wind Down"]
        )

        let activeMorning = RoutinesCatalogEngine.filterRoutines(
            input,
            section: .morning,
            query: "",
            onlyActive: true
        )
        XCTAssertEqual(activeMorning.map(\.title), ["Aardvark Morning", "Beta Morning"])

        let byStepQuery = RoutinesCatalogEngine.filterRoutines(
            input,
            section: nil,
            query: "desk wipe",
            onlyActive: false
        )
        XCTAssertEqual(byStepQuery.map(\.title), ["Anytime Reset"])

        let bySummaryQuery = RoutinesCatalogEngine.filterRoutines(
            input,
            section: nil,
            query: "CALM BREATH",
            onlyActive: false
        )
        XCTAssertEqual(bySummaryQuery.map(\.title), ["Wind Down"])
    }

    func testScheduledStepsComputesSequentialNonOverlappingSlots() throws {
        let calendar = makeUTCGregorianCalendar()
        let targetDate = try XCTUnwrap(
            calendar.date(from: DateComponents(timeZone: calendar.timeZone, year: 2026, month: 3, day: 10))
        )

        let emptyRoutine = RoutineTemplate(title: "Empty", section: .morning, steps: [])
        XCTAssertTrue(
            RoutinesCatalogEngine.scheduledSteps(
                for: emptyRoutine,
                on: targetDate,
                startingAt: nil,
                calendar: calendar
            ).isEmpty
        )

        let stepTwo = RoutineStep(title: "Stretch", emoji: "🧘", durationMinutes: 10, sortOrder: 1)
        let stepOne = RoutineStep(title: "Water", emoji: "💧", durationMinutes: 5, sortOrder: 0)
        let morningRoutine = RoutineTemplate(
            title: "Morning",
            section: .morning,
            steps: [stepTwo, stepOne]
        )

        let defaultScheduled = RoutinesCatalogEngine.scheduledSteps(
            for: morningRoutine,
            on: targetDate,
            startingAt: nil,
            calendar: calendar
        )
        XCTAssertEqual(defaultScheduled.count, 2)
        XCTAssertEqual(defaultScheduled[0].title, "Water")
        XCTAssertEqual(defaultScheduled[1].title, "Stretch")
        XCTAssertEqual(calendar.component(.hour, from: defaultScheduled[0].startTime), 8)
        XCTAssertEqual(calendar.component(.minute, from: defaultScheduled[0].startTime), 0)
        XCTAssertEqual(defaultScheduled[0].endTime, defaultScheduled[1].startTime)
        XCTAssertEqual(
            defaultScheduled[1].endTime,
            defaultScheduled[0].startTime.addingTimeInterval(15 * 60)
        )

        let customAnchor = try XCTUnwrap(
            calendar.date(
                from: DateComponents(timeZone: calendar.timeZone, year: 2026, month: 1, day: 1, hour: 14, minute: 30)
            )
        )
        let anchored = RoutinesCatalogEngine.scheduledSteps(
            for: morningRoutine,
            on: targetDate,
            startingAt: customAnchor,
            calendar: calendar
        )
        XCTAssertTrue(calendar.isDate(anchored[0].startTime, inSameDayAs: targetDate))
        XCTAssertEqual(calendar.component(.hour, from: anchored[0].startTime), 14)
        XCTAssertEqual(calendar.component(.minute, from: anchored[0].startTime), 30)
        XCTAssertEqual(anchored[0].section, .day)
        XCTAssertEqual(anchored[1].startTime, anchored[0].endTime)
    }

    func testValidateRoutineDraftDetectsValidAndInvalidCases() {
        let validDraft = RoutineEditorDraft(
            title: "Morning Anchor",
            summary: "Calm start",
            emoji: "🌅",
            badgeColor: .peach,
            section: .morning,
            isActive: true,
            weekdays: [2, 3, 4, 5, 6],
            steps: [RoutineStepDraft(title: "Hydrate", emoji: "💧", durationMinutes: 5)]
        )
        let validResult = RoutinesCatalogEngine.validateRoutineDraft(validDraft)
        XCTAssertTrue(validResult.isValid)
        XCTAssertTrue(validResult.issues.isEmpty)
        XCTAssertNil(validResult.errorMessage)

        var invalidDraft = RoutineEditorDraft(
            title: "   ",
            weekdays: [0, 8],
            steps: []
        )
        let noStepsResult = RoutinesCatalogEngine.validateRoutineDraft(invalidDraft)
        XCTAssertFalse(noStepsResult.isValid)
        XCTAssertTrue(noStepsResult.issues.contains(.emptyTitle))
        XCTAssertTrue(noStepsResult.issues.contains(.noSteps))
        XCTAssertTrue(noStepsResult.issues.contains(.invalidWeekdays))
        XCTAssertNotNil(noStepsResult.errorMessage)

        invalidDraft.title = "Custom"
        invalidDraft.weekdays = [2, 4]
        invalidDraft.steps = [RoutineStepDraft(title: "  ", durationMinutes: 0)]
        let badStepResult = RoutinesCatalogEngine.validateRoutineDraft(invalidDraft)
        XCTAssertFalse(badStepResult.isValid)
        XCTAssertEqual(badStepResult.issues, [.emptyStepTitle, .invalidStepDuration])
        XCTAssertNotNil(badStepResult.errorMessage)
    }
}
