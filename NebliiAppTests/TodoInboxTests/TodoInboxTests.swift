import Foundation
import SwiftData
import SwiftUI
import XCTest

@testable import NebliiApp

final class TodoInboxTests: XCTestCase {
    @MainActor
    func testMoveTaskAssignCategoryAndToggleCompletion() async throws {
        let container = try NebliiModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let viewModel = TodoInboxViewModel()

        let list = try XCTUnwrap(viewModel.createList(name: "Errands", in: context))
        let task = NebliiTask(title: "Buy groceries", notes: "Initial", priority: .low, durationMinutes: 20)
        context.insert(task)
        try context.save()

        viewModel.moveTask(task, toListID: list.id, in: context)
        XCTAssertEqual(task.listID, list.id)
        viewModel.moveTask(task, toListID: nil, in: context)
        XCTAssertNil(task.listID)

        viewModel.assignCategory("  Shopping ", to: task, in: context)
        XCTAssertEqual(task.categoryName, "Shopping")
        viewModel.assignCategory("  ", to: task, in: context)
        XCTAssertNil(task.categoryName)
        viewModel.assignCategory(nil, to: task, in: context)
        XCTAssertNil(task.categoryName)

        viewModel.toggleTaskCompletion(task, in: context)
        XCTAssertTrue(task.isCompleted)
        XCTAssertNotNil(task.completedAt)
        viewModel.toggleTaskCompletion(task, in: context)
        XCTAssertFalse(task.isCompleted)
        XCTAssertNil(task.completedAt)
    }

    @MainActor
    func testUpdateTaskValidationDurationClampingAndAppearance() async throws {
        let container = try NebliiModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let viewModel = TodoInboxViewModel()

        let task = NebliiTask(title: "Buy groceries", notes: "Initial", priority: .low, durationMinutes: 20)
        context.insert(task)
        try context.save()

        let invalidDraft = TodoTaskDraft(
            title: "   \n ",
            notes: "Should not overwrite",
            priority: .high,
            durationMinutes: 45
        )
        XCTAssertFalse(viewModel.updateTask(task, with: invalidDraft, in: context))
        XCTAssertEqual(task.title, "Buy groceries")
        XCTAssertEqual(task.notes, "Initial")
        XCTAssertEqual(task.priority, .low)
        XCTAssertEqual(task.durationMinutes, 20)

        let clampedNegativeDraft = TodoTaskDraft(
            title: "  Buy organic groceries ",
            notes: "  Oat milk  ",
            priority: .high,
            durationMinutes: -10
        )
        XCTAssertTrue(viewModel.updateTask(task, with: clampedNegativeDraft, in: context))
        XCTAssertEqual(task.title, "Buy organic groceries")
        XCTAssertEqual(task.notes, "Oat milk")
        XCTAssertEqual(task.priority, .high)
        XCTAssertEqual(task.durationMinutes, 1)

        let clampedZeroDraft = TodoTaskDraft(
            title: "Buy oats",
            notes: "",
            priority: .medium,
            durationMinutes: 0
        )
        XCTAssertTrue(viewModel.updateTask(task, with: clampedZeroDraft, in: context))
        XCTAssertEqual(task.durationMinutes, 1)

        let validDraft = TodoTaskDraft(
            title: "Buy oats",
            notes: "",
            priority: .medium,
            durationMinutes: 45
        )
        XCTAssertTrue(viewModel.updateTask(task, with: validDraft, in: context))
        XCTAssertEqual(task.durationMinutes, 45)

        viewModel.updateTaskAppearance(task, emoji: "  ", badgeColor: .mint, in: context)
        XCTAssertEqual(task.emoji, "✅")
        XCTAssertEqual(task.badgeColor, .mint)

        viewModel.updateTaskAppearance(task, emoji: " 🥑 ", badgeColor: .sage, in: context)
        XCTAssertEqual(task.emoji, "🥑")
        XCTAssertEqual(task.badgeColor, .sage)
    }

    @MainActor
    func testSubtasksCRUDAndSortOrderCalculation() async throws {
        let container = try NebliiModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let viewModel = TodoInboxViewModel()

        let task = NebliiTask(title: "Write release notes")
        context.insert(task)
        try context.save()

        XCTAssertNil(viewModel.addSubtask(title: "", to: task, in: context))
        XCTAssertNil(viewModel.addSubtask(title: "   \n ", to: task, in: context))
        XCTAssertTrue(task.subtasks.isEmpty)

        let step1 = try XCTUnwrap(viewModel.addSubtask(title: "  Review PRs ", to: task, in: context))
        let step2 = try XCTUnwrap(viewModel.addSubtask(title: "Check CI", to: task, in: context))
        let step3 = try XCTUnwrap(viewModel.addSubtask(title: "Tag release", to: task, in: context))

        XCTAssertEqual(step1.title, "Review PRs")
        XCTAssertFalse(step1.isCompleted)
        XCTAssertEqual(step1.sortOrder, 0)
        XCTAssertEqual(step2.sortOrder, 1)
        XCTAssertEqual(step3.sortOrder, 2)

        viewModel.toggleSubtask(step1, in: context)
        XCTAssertTrue(step1.isCompleted)
        XCTAssertEqual(task.completedSubtaskCount, 1)
        viewModel.toggleSubtask(step1, in: context)
        XCTAssertFalse(step1.isCompleted)

        viewModel.deleteSubtask(step2, from: task, in: context)
        XCTAssertEqual(task.subtasks.count, 2)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<SubTask>()), 2)

        let step4 = try XCTUnwrap(viewModel.addSubtask(title: "Publish notes", to: task, in: context))
        XCTAssertEqual(step4.sortOrder, 3)
    }

    @MainActor
    func testDeleteAndRestoreTaskPreservesAllFieldsAndSubtasks() async throws {
        let container = try NebliiModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let viewModel = TodoInboxViewModel()

        XCTAssertNil(viewModel.restoreLastDeletedTask(in: context))

        let list = try XCTUnwrap(viewModel.createList(name: "Focus", in: context))
        let baseDate = Date(timeIntervalSince1970: 1_700_000_000)
        let task = NebliiTask(
            title: "Write release notes",
            notes: "Include migration summary",
            emoji: "🚀",
            badgeColor: .sky,
            section: .evening,
            priority: .high,
            scheduledDate: baseDate,
            startTime: baseDate.addingTimeInterval(3600),
            durationMinutes: 45,
            isCompleted: true,
            completedAt: baseDate.addingTimeInterval(7200),
            sortOrder: 7,
            listID: list.id,
            categoryName: "Work",
            calendarEventIdentifier: "event-42",
            createdAt: baseDate.addingTimeInterval(-300)
        )
        context.insert(task)
        let subLate = SubTask(title: "Publish", isCompleted: false, sortOrder: 2, parentTask: task)
        let subEarly = SubTask(title: "Draft", isCompleted: true, sortOrder: 0, parentTask: task)
        context.insert(subLate)
        context.insert(subEarly)
        task.subtasks = [subLate, subEarly]
        try context.save()

        viewModel.deleteTask(task, in: context)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<NebliiTask>()), 0)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<SubTask>()), 0)
        XCTAssertEqual(viewModel.recentlyDeletedTask?.subtasks.map(\.title), ["Draft", "Publish"])

        let restored = try XCTUnwrap(viewModel.restoreLastDeletedTask(in: context))
        XCTAssertNil(viewModel.recentlyDeletedTask)
        XCTAssertNil(viewModel.restoreLastDeletedTask(in: context))

        XCTAssertEqual(restored.title, "Write release notes")
        XCTAssertEqual(restored.notes, "Include migration summary")
        XCTAssertEqual(restored.emoji, "🚀")
        XCTAssertEqual(restored.badgeColor, .sky)
        XCTAssertEqual(restored.section, .evening)
        XCTAssertEqual(restored.priority, .high)
        XCTAssertEqual(restored.scheduledDate, baseDate)
        XCTAssertEqual(restored.startTime, baseDate.addingTimeInterval(3600))
        XCTAssertEqual(restored.durationMinutes, 45)
        XCTAssertTrue(restored.isCompleted)
        XCTAssertEqual(restored.completedAt, baseDate.addingTimeInterval(7200))
        XCTAssertEqual(restored.sortOrder, 7)
        XCTAssertEqual(restored.listID, list.id)
        XCTAssertEqual(restored.categoryName, "Work")
        XCTAssertEqual(restored.calendarEventIdentifier, "event-42")
        XCTAssertEqual(restored.createdAt, baseDate.addingTimeInterval(-300))

        let restoredSubs = restored.subtasks.sorted { $0.sortOrder < $1.sortOrder }
        XCTAssertEqual(restoredSubs.map(\.title), ["Draft", "Publish"])
        XCTAssertEqual(restoredSubs.map(\.isCompleted), [true, false])
        XCTAssertEqual(restoredSubs.map(\.sortOrder), [0, 2])
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<NebliiTask>()), 1)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<SubTask>()), 2)

        viewModel.deleteTask(restored, in: context)
        XCTAssertNotNil(viewModel.recentlyDeletedTask)
        viewModel.dismissUndoBanner()
        XCTAssertNil(viewModel.recentlyDeletedTask)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<NebliiTask>()), 0)
    }

    @MainActor
    func testTodoViewsInstantiateWithoutCrashing() async throws {
        let container = try NebliiModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let viewModel = TodoInboxViewModel()
        let list = TaskList(name: "Personal", emoji: "🏡", badgeColor: .lavender, isPinned: true)
        let task = NebliiTask(title: "Water fern", listID: list.id, categoryName: "Home")
        context.insert(list)
        context.insert(task)
        try context.save()

        let inbox = TodoInboxView(viewModel: viewModel)
            .modelContainer(container)
        let createSheet = TodoListEditorSheet(viewModel: viewModel, availableCategories: ["Home"])
            .modelContainer(container)
        let editSheet = TodoListEditorSheet(viewModel: viewModel, editingList: list)
            .modelContainer(container)
        let detailView = TodoTaskDetailView(task: task, viewModel: viewModel, lists: [list])
            .modelContainer(container)
        let rowCard = TodoTaskRowCard(
            task: task,
            listName: list.name,
            lists: [list],
            categories: ["Home"],
            onToggleComplete: {},
            onEdit: {},
            onMoveToList: { _ in },
            onAssignCategory: { _ in },
            onRequestCustomCategory: {},
            onStartFocus: {},
            onDelete: {}
        )

        _ = inbox
        _ = createSheet
        _ = editSheet
        _ = detailView
        _ = rowCard.body
        XCTAssertEqual(viewModel.sortedLists(from: [list]).count, 1)
    }

    @MainActor
    func testPrioritySectionHeadersPlaceholdersAndSuggestionsInstantiateCleanly() {
        let sampleSuggestions = [
            TodoSuggestedTask(
                id: "sample-groceries",
                title: "Pick up fresh produce",
                emoji: "🥬",
                durationMinutes: 20,
                badgeColor: .mint,
                priority: .medium
            ),
            TodoSuggestedTask(
                id: "sample-review",
                title: "Send sprint recap",
                emoji: "📝",
                durationMinutes: 15,
                badgeColor: .sky,
                priority: .high
            )
        ]
        XCTAssertEqual(TodoPriorityBucketDescriptor.all.map(\.priority), [.high, .medium, .low])

        let header = TodoPrioritySectionHeader(
            title: "HIGH",
            count: 2,
            systemImage: "arrowtriangle.up.fill",
            surfaceColor: NebliiColor.priorityHighSurface,
            inkColor: NebliiColor.priorityHighInk,
            isExpanded: true,
            onToggle: {},
            onAdd: {}
        )
        let placeholder = TodoDashedPlaceholderRow(placeholder: "Need focus", onTap: {})
        let filtersBar = TodoActiveFiltersBar(
            selectedListName: "Work",
            selectedCategory: "Design",
            onClearList: {},
            onClearCategory: {}
        )
        let suggestions = TodoSuggestedTasksSection(
            suggestions: sampleSuggestions,
            onRefresh: {},
            onAddSuggestion: { _ in }
        )
        _ = header.body
        _ = placeholder.body
        _ = filtersBar.body
        _ = suggestions.body
    }
}
