import Foundation
import SwiftData
import XCTest

@testable import OrbitoaApp

final class RoutinesViewModelBoundaryTests: XCTestCase {
    private func makeUTCGregorianCalendar() -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        calendar.firstWeekday = 1
        calendar.locale = Locale(identifier: "en_US_POSIX")
        return calendar
    }

    @MainActor
    func testAdoptBlueprintMetadataCaseInsensitiveCollisionAndErrorClearing() throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let viewModel = RoutinesViewModel()
        let blueprint = try XCTUnwrap(RoutinesCatalogEngine.builtInBlueprints.first)

        let existing = RoutineTemplate(title: "  \(blueprint.title.lowercased())  ")
        context.insert(existing)
        try context.save()

        let lowerRoutine = RoutineTemplate(title: blueprint.title.lowercased())
        let copyRoutine = RoutineTemplate(title: "\(blueprint.title) Copy")
        XCTAssertTrue(viewModel.isBlueprintAdopted(blueprint, in: [lowerRoutine]))
        XCTAssertFalse(viewModel.isBlueprintAdopted(blueprint, in: [copyRoutine]))

        viewModel.errorMessage = "Prior error"
        let adopted = viewModel.adoptBlueprint(blueprint, in: context)

        XCTAssertNil(viewModel.errorMessage)
        XCTAssertEqual(adopted.title, "\(blueprint.title) Copy")
        XCTAssertEqual(adopted.summary, blueprint.summary)
        XCTAssertEqual(adopted.emoji, blueprint.emoji)
        XCTAssertEqual(adopted.badgeColor, blueprint.badgeColor)
        XCTAssertEqual(adopted.section, blueprint.section)
        XCTAssertEqual(adopted.weekdays, RoutinesCatalogEngine.sanitizeWeekdays(blueprint.weekdays))
        XCTAssertFalse(adopted.isBuiltIn)
        XCTAssertTrue(adopted.isActive)

        let orderedSteps = RoutinesCatalogEngine.orderedSteps(from: adopted)
        XCTAssertEqual(orderedSteps.map(\.sortOrder), Array(0..<blueprint.steps.count))
        XCTAssertEqual(orderedSteps.map(\.title), blueprint.steps.map(\.title))
        XCTAssertEqual(orderedSteps.map(\.emoji), blueprint.steps.map(\.emoji))
        XCTAssertEqual(orderedSteps.map(\.durationMinutes), blueprint.steps.map(\.durationMinutes))
        XCTAssertTrue(orderedSteps.allSatisfy { $0.routine?.id == adopted.id })
    }

    @MainActor
    func testSaveRoutineValidationFailurePreservesEditorAndExistingRoutine() throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let viewModel = RoutinesViewModel()

        let routine = RoutineTemplate(title: "Original Title", steps: [RoutineStep(title: "Step 1")])
        context.insert(routine)
        try context.save()

        viewModel.errorMessage = "Stale error"
        viewModel.beginCreateRoutine()
        XCTAssertNil(viewModel.errorMessage)
        XCTAssertTrue(viewModel.isShowingEditor)
        XCTAssertNil(viewModel.editingRoutine)

        viewModel.errorMessage = "Another stale error"
        viewModel.beginEditRoutine(routine)
        XCTAssertNil(viewModel.errorMessage)
        XCTAssertTrue(viewModel.isShowingEditor)
        XCTAssertEqual(viewModel.editingRoutine?.id, routine.id)

        let badDraft = RoutineEditorDraft(
            title: "   ",
            steps: [RoutineStepDraft(title: "Step 1", durationMinutes: 5)]
        )
        let result = viewModel.saveRoutine(draft: badDraft, updating: routine, in: context)

        XCTAssertNil(result)
        XCTAssertEqual(viewModel.errorMessage, "Please enter a routine name.")
        XCTAssertTrue(viewModel.isShowingEditor)
        XCTAssertEqual(viewModel.editingRoutine?.id, routine.id)
        XCTAssertEqual(routine.title, "Original Title")
    }

    @MainActor
    func testSaveRoutinePureReorderAndStepEmojiNormalization() throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let viewModel = RoutinesViewModel()

        let stepA = RoutineStepDraft(title: "  Breathe  ", emoji: "   ", durationMinutes: 3)
        let stepB = RoutineStepDraft(title: "Focus", emoji: "🎧", durationMinutes: 10)
        let createDraft = RoutineEditorDraft(
            title: "Desk Launch",
            steps: [stepA, stepB]
        )

        let created = try XCTUnwrap(viewModel.saveRoutine(draft: createDraft, updating: nil, in: context))
        XCTAssertEqual(viewModel.statusMessage, "Created Desk Launch")

        let createdSteps = RoutinesCatalogEngine.orderedSteps(from: created)
        XCTAssertEqual(createdSteps.map(\.title), ["Breathe", "Focus"])
        XCTAssertEqual(createdSteps.map(\.emoji), ["🔹", "🎧"])

        let reorderDraft = RoutineEditorDraft(
            title: "Desk Launch",
            steps: [
                RoutineStepDraft(id: stepB.id, title: "Focus", emoji: "🎧", durationMinutes: 12),
                RoutineStepDraft(id: stepA.id, title: "Breathe", emoji: " ", durationMinutes: 4)
            ]
        )
        let updated = try XCTUnwrap(viewModel.saveRoutine(draft: reorderDraft, updating: created, in: context))
        XCTAssertEqual(viewModel.statusMessage, "Saved Desk Launch")

        let reorderedSteps = RoutinesCatalogEngine.orderedSteps(from: updated)
        XCTAssertEqual(reorderedSteps.map(\.id), [stepB.id, stepA.id])
        XCTAssertEqual(reorderedSteps.map(\.sortOrder), [0, 1])
        XCTAssertEqual(reorderedSteps.map(\.emoji), ["🎧", "🔹"])
        XCTAssertEqual(reorderedSteps.map(\.durationMinutes), [12, 4])
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<RoutineStep>()), 2)
    }

    @MainActor
    func testDeleteCustomRoutineCascadesStepsAndClearsError() throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let viewModel = RoutinesViewModel()

        let custom = RoutineTemplate(
            title: "Custom Wind-Down",
            isBuiltIn: false,
            steps: [
                RoutineStep(title: "Tidy", durationMinutes: 5, sortOrder: 0),
                RoutineStep(title: "Read", durationMinutes: 15, sortOrder: 1)
            ]
        )
        let builtIn = RoutineTemplate(
            title: "Built-In Anchor",
            isBuiltIn: true,
            steps: [RoutineStep(title: "Anchor", durationMinutes: 5, sortOrder: 0)]
        )
        context.insert(custom)
        context.insert(builtIn)
        try context.save()

        viewModel.deleteRoutine(builtIn, in: context)
        XCTAssertEqual(
            viewModel.errorMessage,
            "Built-in routines cannot be deleted. You can pause them instead."
        )
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<RoutineTemplate>()), 2)

        viewModel.toggleActive(builtIn, in: context)
        XCTAssertNil(viewModel.errorMessage)

        viewModel.errorMessage = "Prior error"
        viewModel.deleteRoutine(custom, in: context)
        XCTAssertNil(viewModel.errorMessage)
        XCTAssertEqual(viewModel.statusMessage, "Deleted Custom Wind-Down")
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<RoutineTemplate>()), 1)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<RoutineStep>()), 1)
    }

    @MainActor
    func testScheduleRoutineForDayEmptyStepsAnytimeAndAnchored() throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let calendar = makeUTCGregorianCalendar()
        let suiteName = "test.routines.boundary.\(UUID().uuidString)"
        let sharedDefaults = OrbitoaSharedDefaults(suiteName: suiteName)
        defer { sharedDefaults.clearAll() }

        let viewModel = RoutinesViewModel(calendar: calendar, sharedDefaults: sharedDefaults)
        let targetDate = try XCTUnwrap(
            calendar.date(from: DateComponents(timeZone: calendar.timeZone, year: 2026, month: 6, day: 12))
        )

        let emptyAnytime = RoutineTemplate(title: "Quick Check-In", section: .anytime, steps: [])
        context.insert(emptyAnytime)
        try context.save()

        viewModel.errorMessage = "Old error"
        let zeroCount = viewModel.scheduleRoutineForDay(emptyAnytime, on: targetDate, in: context)
        XCTAssertEqual(zeroCount, 0)
        XCTAssertNil(viewModel.errorMessage)
        XCTAssertEqual(viewModel.statusMessage, "Added Quick Check-In to Today")

        let eveningAnchor = try XCTUnwrap(
            calendar.date(
                from: DateComponents(timeZone: calendar.timeZone, year: 2026, month: 1, day: 1, hour: 19, minute: 15)
            )
        )
        let steppedAnytime = RoutineTemplate(
            title: "Evening Reset",
            section: .anytime,
            steps: [
                RoutineStep(title: "  Clear inbox  ", durationMinutes: 10, sortOrder: 0),
                RoutineStep(title: "Prep bag", durationMinutes: 5, sortOrder: 1)
            ]
        )
        context.insert(steppedAnytime)
        try context.save()

        let twoCount = viewModel.scheduleRoutineForDay(
            steppedAnytime,
            on: targetDate,
            startingAt: eveningAnchor,
            in: context
        )
        XCTAssertEqual(twoCount, 2)
        XCTAssertEqual(viewModel.statusMessage, "Added Evening Reset (2 steps) to Today")

        let tasks = try context.fetch(FetchDescriptor<OrbitoaTask>()).sorted { $0.sortOrder < $1.sortOrder }
        XCTAssertEqual(tasks.count, 2)

        XCTAssertEqual(tasks[0].durationMinutes, 15)
        XCTAssertNil(tasks[0].startTime)
        XCTAssertEqual(tasks[0].section, .anytime)
        XCTAssertEqual(tasks[0].sortOrder, 0)
        XCTAssertTrue(tasks[0].subtasks.isEmpty)

        XCTAssertEqual(tasks[1].durationMinutes, 15)
        XCTAssertEqual(tasks[1].section, .evening)
        XCTAssertEqual(tasks[1].sortOrder, 1)
        let secondStart = try XCTUnwrap(tasks[1].startTime)
        XCTAssertEqual(calendar.component(.hour, from: secondStart), 19)
        XCTAssertEqual(calendar.component(.minute, from: secondStart), 15)
        let subtasks = tasks[1].subtasks.sorted { $0.sortOrder < $1.sortOrder }
        XCTAssertEqual(subtasks.map(\.title), ["Clear inbox", "Prep bag"])

        XCTAssertEqual(sharedDefaults.loadWidgetTasks().count, 2)
    }

    @MainActor
    func testCompleteRoutineRunWithUnrelatedTrophyAndPostUnlockRuns() throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let viewModel = RoutinesViewModel()

        let ignition = TrophyRecord(kind: .ignition, progressCount: 1, isUnlocked: true, unlockedAt: Date())
        let routine = RoutineTemplate(title: "Morning Anchor", section: .morning)
        context.insert(ignition)
        context.insert(routine)
        try context.save()

        for run in 1...4 {
            viewModel.errorMessage = "Transient"
            viewModel.completeRoutineRun(routine, in: context)
            XCTAssertNil(viewModel.errorMessage)
            XCTAssertEqual(viewModel.statusMessage, "Completed Morning Anchor (\(run)/5 runs)")
        }

        viewModel.completeRoutineRun(routine, in: context)
        XCTAssertEqual(viewModel.statusMessage, "Completed Morning Anchor! Unlocked Routine Master!")

        viewModel.completeRoutineRun(routine, in: context)
        XCTAssertEqual(viewModel.statusMessage, "Completed Morning Anchor (6/5 runs)")

        let trophies = try context.fetch(FetchDescriptor<TrophyRecord>())
        XCTAssertEqual(trophies.count, 2)
        let master = try XCTUnwrap(trophies.first(where: { $0.kind == .routineMaster }))
        XCTAssertEqual(master.progressCount, 6)
        XCTAssertTrue(master.isUnlocked)
        let fetchedIgnition = try XCTUnwrap(trophies.first(where: { $0.kind == .ignition }))
        XCTAssertEqual(fetchedIgnition.progressCount, 1)
    }
}
