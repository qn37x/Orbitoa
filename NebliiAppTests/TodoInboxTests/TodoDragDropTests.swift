import Foundation
import SwiftData
import XCTest

@testable import NebliiApp

final class TodoDragDropTests: XCTestCase {
    @MainActor
    func testPriorityDropMutatesAndSkipsSameGroup() throws {
        let container = try NebliiModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let task = NebliiTask(title: "Draft roadmap", priority: .medium)
        context.insert(task)
        try context.save()

        let viewModel = TodoInboxViewModel()
        XCTAssertFalse(viewModel.moveTask(task, toPriority: .medium, in: context))
        XCTAssertEqual(task.priority, .medium)

        XCTAssertTrue(viewModel.moveTask(task, toPriority: .high, in: context))
        XCTAssertEqual(task.priority, .high)

        XCTAssertTrue(viewModel.moveTask(task, toPriority: .low, in: context))
        XCTAssertEqual(task.priority, .low)
    }

    @MainActor
    func testTaskSizeDropUsesCanonicalDurationAndMatchesBucket() throws {
        let container = try NebliiModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let task = NebliiTask(title: "Review PR", durationMinutes: 30)
        context.insert(task)
        try context.save()

        let viewModel = TodoInboxViewModel()
        XCTAssertFalse(viewModel.moveTask(task, toSizeBucket: .medium, in: context))

        for bucket in TodoTaskSizeBucket.allCases {
            _ = TodoOrganizationEngine.applyTaskSizeDrop(task, to: bucket)
            XCTAssertEqual(TodoTaskSizeBucket.bucket(for: task), bucket)
        }

        XCTAssertTrue(viewModel.moveTask(task, toSizeBucket: .quick, in: context))
        XCTAssertEqual(task.durationMinutes, TodoTaskSizeBucket.quick.defaultDurationMinutes)
        XCTAssertEqual(TodoTaskSizeBucket.bucket(for: task), .quick)
    }

    @MainActor
    func testEisenhowerDropDeterministicallyMatchesEveryQuadrant() throws {
        let container = try NebliiModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let referenceDate = Date(timeIntervalSince1970: 1_750_000_000)
        let task = NebliiTask(title: "Prepare launch", priority: .low)
        context.insert(task)
        try context.save()

        let viewModel = TodoInboxViewModel()
        XCTAssertFalse(
            viewModel.moveTask(
                task,
                toEisenhowerQuadrant: .eliminate,
                referenceDate: referenceDate,
                in: context
            )
        )

        for target in TodoEisenhowerQuadrant.allCases {
            _ = viewModel.moveTask(
                task,
                toEisenhowerQuadrant: target,
                referenceDate: referenceDate,
                in: context
            )
            XCTAssertEqual(
                TodoEisenhowerQuadrant.quadrant(for: task),
                target,
                "Expected quadrant \(target.rawValue)"
            )
        }
    }

    @MainActor
    func testVerticalReorderInTodoInboxPersistsSortOrderUpAndDown() throws {
        let container = try NebliiModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let first = NebliiTask(title: "First", sortOrder: 0)
        let second = NebliiTask(title: "Second", sortOrder: 1)
        let third = NebliiTask(title: "Third", sortOrder: 2)
        let otherListTask = NebliiTask(title: "Other list", sortOrder: 3)
        for task in [first, second, third, otherListTask] {
            context.insert(task)
        }
        try context.save()

        let viewModel = TodoInboxViewModel()
        let section = [first, second, third]
        let all = [first, second, third, otherListTask]

        // Same-item drop and cross-section drop return false.
        XCTAssertFalse(
            viewModel.reorderTask(draggedID: first.id, onto: first.id, within: section, allTasks: all, in: context)
        )
        XCTAssertFalse(
            viewModel.reorderTask(draggedID: otherListTask.id, onto: first.id, within: section, allTasks: all, in: context)
        )

        // Drag bottom item up to top.
        XCTAssertTrue(
            viewModel.reorderTask(draggedID: third.id, onto: first.id, within: section, allTasks: all, in: context)
        )
        let afterUp = viewModel.filteredTasks(from: section, todoSortOption: .manual)
        XCTAssertEqual(afterUp.map(\.title), ["Third", "First", "Second"])
        XCTAssertEqual(otherListTask.sortOrder, 3)

        // Drag top item down to bottom.
        XCTAssertTrue(
            viewModel.reorderTask(draggedID: third.id, onto: second.id, within: afterUp, allTasks: all, in: context)
        )
        let afterDown = viewModel.filteredTasks(from: section, todoSortOption: .manual)
        XCTAssertEqual(afterDown.map(\.title), ["First", "Second", "Third"])
    }

    @MainActor
    func testVerticalReorderInTodayPlannerUpdatesSortOrderAndManualMode() throws {
        let container = try NebliiModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let alpha = NebliiTask(title: "Alpha", section: .anytime, sortOrder: 0)
        let beta = NebliiTask(title: "Beta", section: .anytime, sortOrder: 1)
        let gamma = NebliiTask(title: "Gamma", section: .anytime, sortOrder: 2)
        for task in [alpha, beta, gamma] {
            context.insert(task)
        }
        try context.save()

        let viewModel = TodayPlannerViewModel(sortOption: .chronological)
        let group = TodaySectionGroup(section: .anytime, tasks: [alpha, beta, gamma])

        let moved = viewModel.reorderTasks(
            in: group,
            fromOffsets: IndexSet(integer: 2),
            toOffset: 0,
            allTasks: [alpha, beta, gamma],
            in: context
        )
        XCTAssertTrue(moved)
        XCTAssertEqual(viewModel.sortOption, .manual)

        let sorted = TodayReshuffleEngine.sortTasks([alpha, beta, gamma], by: viewModel.sortOption)
        XCTAssertEqual(sorted.map(\.title), ["Gamma", "Alpha", "Beta"])
    }

    @MainActor
    func testCrossGroupRowDropChangesGroupAndPositionsTask() throws {
        let container = try NebliiModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let highA = NebliiTask(title: "High A", priority: .high, durationMinutes: 45, sortOrder: 0)
        let highB = NebliiTask(title: "High B", priority: .high, durationMinutes: 45, sortOrder: 1)
        let medA = NebliiTask(title: "Medium A", priority: .medium, durationMinutes: 10, sortOrder: 2)
        let lowA = NebliiTask(title: "Low A", priority: .low, durationMinutes: 15, sortOrder: 3)
        let all = [highA, highB, medA, lowA]
        for task in all { context.insert(task) }
        try context.save()

        let viewModel = TodoInboxViewModel()

        // Drag Medium A directly onto High A -> becomes High AND moves above High A.
        let movedToHigh = viewModel.moveAndReorderTask(
            TodoMoveReorderRequest(
                draggedID: medA.id, targetID: highA.id,
                sectionTasks: [highA, highB], targetGroup: .priority(.high)
            ),
            allTasks: all,
            in: context
        )
        XCTAssertTrue(movedToHigh)
        XCTAssertEqual(medA.priority, .high)
        let highOrdered = viewModel.filteredTasks(from: all, todoSortOption: .manual).filter { $0.priority == .high }
        XCTAssertEqual(highOrdered.map(\.title), ["Medium A", "High A", "High B"])

        // Drag within the same High group (High B up onto Medium A).
        let movedWithinHigh = viewModel.moveAndReorderTask(
            TodoMoveReorderRequest(
                draggedID: highB.id, targetID: medA.id,
                sectionTasks: highOrdered, targetGroup: .priority(.high)
            ),
            allTasks: all,
            in: context
        )
        XCTAssertTrue(movedWithinHigh)
        let highAfterReorder = viewModel.filteredTasks(from: all, todoSortOption: .manual).filter { $0.priority == .high }
        XCTAssertEqual(highAfterReorder.map(\.title), ["High B", "Medium A", "High A"])

        // Drag Low A onto High A in Task Size grouping (Quick -> Deep).
        let movedSize = viewModel.moveAndReorderTask(
            TodoMoveReorderRequest(
                draggedID: lowA.id, targetID: highA.id,
                sectionTasks: [highB, highA], targetGroup: .taskSize(.long)
            ),
            allTasks: all,
            in: context
        )
        XCTAssertTrue(movedSize)
        XCTAssertEqual(TodoTaskSizeBucket.bucket(for: lowA), .long)
    }
}
