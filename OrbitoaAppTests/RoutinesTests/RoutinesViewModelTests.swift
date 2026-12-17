import Foundation
import SwiftData
import XCTest

@testable import OrbitoaApp

final class RoutinesViewModelTests: XCTestCase {
    private func makeUTCGregorianCalendar() -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        calendar.firstWeekday = 1
        calendar.locale = Locale(identifier: "en_US_POSIX")
        return calendar
    }

    @MainActor
    func testAdoptBlueprintCreatesRoutineAndCopyWithoutCollision() throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let viewModel = RoutinesViewModel()
        let blueprint = try XCTUnwrap(RoutinesCatalogEngine.builtInBlueprints.first)

        XCTAssertFalse(viewModel.isBlueprintAdopted(blueprint, in: []))

        let adopted = viewModel.adoptBlueprint(blueprint, in: context)
        XCTAssertEqual(adopted.title, blueprint.title)
        XCTAssertFalse(adopted.isBuiltIn)
        XCTAssertTrue(adopted.isActive)
        XCTAssertEqual(adopted.steps.count, blueprint.steps.count)
        XCTAssertTrue(viewModel.isBlueprintAdopted(blueprint, in: [adopted]))
        XCTAssertEqual(viewModel.statusMessage, "Added \(blueprint.title) to your routines")

        let secondCopy = viewModel.adoptBlueprint(blueprint, in: context)
        XCTAssertEqual(secondCopy.title, "\(blueprint.title) Copy")
        XCTAssertEqual(secondCopy.steps.count, blueprint.steps.count)

        let thirdCopy = viewModel.adoptBlueprint(blueprint, in: context)
        XCTAssertEqual(thirdCopy.title, "\(blueprint.title) Copy 2")

        let storedRoutines = try context.fetch(FetchDescriptor<RoutineTemplate>())
        XCTAssertEqual(storedRoutines.count, 3)
        let storedSteps = try context.fetch(FetchDescriptor<RoutineStep>())
        XCTAssertEqual(storedSteps.count, blueprint.steps.count * 3)
    }

    @MainActor
    func testSaveRoutineCreateAndInvalidDraft() throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let viewModel = RoutinesViewModel()

        let invalidDraft = RoutineEditorDraft(title: "  ", steps: [])
        XCTAssertNil(viewModel.saveRoutine(draft: invalidDraft, updating: nil, in: context))
        XCTAssertNotNil(viewModel.errorMessage)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<RoutineTemplate>()), 0)

        viewModel.beginCreateRoutine()
        XCTAssertTrue(viewModel.isShowingEditor)
        XCTAssertNil(viewModel.editingRoutine)

        let stepA = RoutineStepDraft(title: "Hydrate", emoji: "💧", durationMinutes: 5)
        let stepB = RoutineStepDraft(title: "Stretch", emoji: "🧘", durationMinutes: 10)
        let createDraft = RoutineEditorDraft(
            title: "  Evening Reset  ",
            summary: "  Quiet wrap-up  ",
            emoji: "   ",
            badgeColor: .mint,
            section: .evening,
            isActive: true,
            weekdays: [6, 2, 0, 9, 2],
            steps: [stepA, stepB]
        )

        let created = try XCTUnwrap(viewModel.saveRoutine(draft: createDraft, updating: nil, in: context))
        XCTAssertEqual(created.title, "Evening Reset")
        XCTAssertEqual(created.summary, "Quiet wrap-up")
        XCTAssertEqual(created.emoji, "✨")
        XCTAssertEqual(created.badgeColor, .mint)
        XCTAssertEqual(created.section, .evening)
        XCTAssertEqual(created.weekdays, [2, 6])
        XCTAssertFalse(created.isBuiltIn)
        XCTAssertFalse(viewModel.isShowingEditor)
        XCTAssertNil(viewModel.errorMessage)
        XCTAssertEqual(created.steps.count, 2)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<RoutineStep>()), 2)
    }

    @MainActor
    func testSaveRoutineUpdateReordersAndDeletesRemovedSteps() throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let viewModel = RoutinesViewModel()

        let stepA = RoutineStepDraft(title: "Hydrate", emoji: "💧", durationMinutes: 5)
        let stepB = RoutineStepDraft(title: "Stretch", emoji: "🧘", durationMinutes: 10)
        let stepC = RoutineStepDraft(title: "Journal", emoji: "📝", durationMinutes: 15)
        let createDraft = RoutineEditorDraft(
            title: "Evening Reset",
            badgeColor: .mint,
            section: .evening,
            steps: [stepA, stepB, stepC]
        )
        let created = try XCTUnwrap(viewModel.saveRoutine(draft: createDraft, updating: nil, in: context))

        viewModel.beginEditRoutine(created)
        XCTAssertTrue(viewModel.isShowingEditor)
        XCTAssertEqual(viewModel.editingRoutine?.id, created.id)

        let stepD = RoutineStepDraft(title: "Read", emoji: "📖", durationMinutes: 20)
        let updateDraft = RoutineEditorDraft(
            title: "Evening Reset Updated",
            summary: "Steady close",
            emoji: "🌙",
            badgeColor: .sky,
            section: .evening,
            isActive: false,
            weekdays: [1, 7],
            steps: [
                RoutineStepDraft(id: stepC.id, title: "Journal Deeply", emoji: "📝", durationMinutes: 12),
                stepD
            ]
        )

        let updated = try XCTUnwrap(viewModel.saveRoutine(draft: updateDraft, updating: created, in: context))
        XCTAssertEqual(updated.id, created.id)
        XCTAssertEqual(updated.title, "Evening Reset Updated")
        XCTAssertEqual(updated.emoji, "🌙")
        XCTAssertEqual(updated.badgeColor, .sky)
        XCTAssertFalse(updated.isActive)
        XCTAssertEqual(updated.weekdays, [1, 7])
        XCTAssertFalse(viewModel.isShowingEditor)
        XCTAssertNil(viewModel.editingRoutine)

        let ordered = RoutinesCatalogEngine.orderedSteps(from: updated)
        XCTAssertEqual(ordered.map(\.title), ["Journal Deeply", "Read"])
        XCTAssertEqual(ordered.map(\.sortOrder), [0, 1])
        XCTAssertEqual(ordered.map(\.durationMinutes), [12, 20])
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<RoutineStep>()), 2)
    }

    @MainActor
    func testToggleActiveAndDeleteRoutineProtection() throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let viewModel = RoutinesViewModel()

        let builtIn = RoutineTemplate(
            title: "Built-In Morning",
            isBuiltIn: true,
            isActive: true,
            steps: [RoutineStep(title: "Step 1", durationMinutes: 5)]
        )
        let custom = RoutineTemplate(
            title: "Custom Sprint",
            isBuiltIn: false,
            isActive: true,
            steps: [RoutineStep(title: "Step A", durationMinutes: 10)]
        )
        context.insert(builtIn)
        context.insert(custom)
        try context.save()

        viewModel.toggleActive(builtIn, in: context)
        XCTAssertFalse(builtIn.isActive)
        XCTAssertEqual(viewModel.statusMessage, "Built-In Morning paused")

        viewModel.toggleActive(builtIn, in: context)
        XCTAssertTrue(builtIn.isActive)
        XCTAssertEqual(viewModel.statusMessage, "Built-In Morning is now active")

        viewModel.deleteRoutine(builtIn, in: context)
        XCTAssertNotNil(viewModel.errorMessage)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<RoutineTemplate>()), 2)

        viewModel.deleteRoutine(custom, in: context)
        XCTAssertNil(viewModel.errorMessage)
        XCTAssertEqual(viewModel.statusMessage, "Deleted Custom Sprint")
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<RoutineTemplate>()), 1)
    }

    @MainActor
    func testScheduleRoutineForDayCreatesTaskSubtasksAndSyncsWidgetDefaults() throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let calendar = makeUTCGregorianCalendar()
        let suiteName = "test.routines.\(UUID().uuidString)"
        let sharedDefaults = OrbitoaSharedDefaults(suiteName: suiteName)
        defer { sharedDefaults.clearAll() }

        let viewModel = RoutinesViewModel(calendar: calendar, sharedDefaults: sharedDefaults)
        let routine = RoutineTemplate(
            title: "Morning Focus",
            summary: "Calm launch",
            emoji: "🌅",
            badgeColor: .peach,
            section: .morning,
            isBuiltIn: false,
            isActive: true
        )
        let stepOne = RoutineStep(title: "Drink water", emoji: "💧", durationMinutes: 5, sortOrder: 0)
        let stepTwo = RoutineStep(title: "Plan top 3", emoji: "📝", durationMinutes: 15, sortOrder: 1)
        context.insert(routine)
        context.insert(stepOne)
        context.insert(stepTwo)
        routine.steps.append(contentsOf: [stepTwo, stepOne])
        try context.save()

        let day = try XCTUnwrap(
            calendar.date(from: DateComponents(timeZone: calendar.timeZone, year: 2026, month: 4, day: 15, hour: 10))
        )
        let scheduledCount = viewModel.scheduleRoutineForDay(routine, on: day, in: context)
        XCTAssertEqual(scheduledCount, 2)

        let tasks = try context.fetch(FetchDescriptor<OrbitoaTask>())
        XCTAssertEqual(tasks.count, 1)
        let task = try XCTUnwrap(tasks.first)
        XCTAssertEqual(task.title, "Morning Focus")
        XCTAssertEqual(task.notes, "Calm launch")
        XCTAssertEqual(task.emoji, "🌅")
        XCTAssertEqual(task.badgeColor, .peach)
        XCTAssertEqual(task.section, .morning)
        XCTAssertEqual(task.categoryName, "Routine")
        XCTAssertEqual(task.durationMinutes, 20)
        XCTAssertEqual(task.scheduledDate, calendar.startOfDay(for: day))

        let startTime = try XCTUnwrap(task.startTime)
        XCTAssertEqual(calendar.component(.hour, from: startTime), 8)
        XCTAssertEqual(calendar.component(.minute, from: startTime), 0)

        let sortedSubtasks = task.subtasks.sorted { $0.sortOrder < $1.sortOrder }
        XCTAssertEqual(sortedSubtasks.map(\.title), ["Drink water", "Plan top 3"])
        XCTAssertTrue(sortedSubtasks.allSatisfy { !$0.isCompleted })

        let widgetSnapshots = sharedDefaults.loadWidgetTasks()
        XCTAssertEqual(widgetSnapshots.count, 1)
        XCTAssertEqual(widgetSnapshots.first?.title, "Morning Focus")
        XCTAssertEqual(widgetSnapshots.first?.durationMinutes, 20)
    }

    @MainActor
    func testCompleteRoutineRunAdvancesAndUnlocksRoutineMasterTrophy() throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let viewModel = RoutinesViewModel()
        let routine = RoutineTemplate(title: "Study Sprint", section: .day)
        context.insert(routine)
        try context.save()

        for run in 1...4 {
            viewModel.completeRoutineRun(routine, in: context)
            let trophies = try context.fetch(FetchDescriptor<TrophyRecord>())
            let master = try XCTUnwrap(trophies.first(where: { $0.kind == .routineMaster }))
            XCTAssertEqual(master.progressCount, run)
            XCTAssertFalse(master.isUnlocked)
        }

        viewModel.completeRoutineRun(routine, in: context)
        let trophies = try context.fetch(FetchDescriptor<TrophyRecord>())
        let master = try XCTUnwrap(trophies.first(where: { $0.kind == .routineMaster }))
        XCTAssertEqual(master.progressCount, 5)
        XCTAssertTrue(master.isUnlocked)
        XCTAssertNotNil(master.unlockedAt)
        XCTAssertTrue(viewModel.statusMessage?.contains("Unlocked Routine Master") == true)
    }
}
