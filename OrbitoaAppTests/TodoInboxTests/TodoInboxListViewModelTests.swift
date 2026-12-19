import Foundation
import SwiftData
import XCTest

@testable import OrbitoaApp

final class TodoInboxListViewModelTests: XCTestCase {
    @MainActor
    func testCriteriaDelegationSelectListCategoryAndClearFilters() async throws {
        let initial = TodoFilterCriteria(includeCompleted: true, sortOption: .priority)
        let viewModel = TodoInboxViewModel(criteria: initial)
        XCTAssertEqual(viewModel.criteria, initial)

        let workList = TaskList(name: "Work", category: "  Office ", sortOrder: 1, isPinned: false)
        let homeList = TaskList(name: "Home", category: "Personal", sortOrder: 2, isPinned: true)
        let activeTask = OrbitoaTask(title: "Plan", listID: workList.id, categoryName: "office")
        let doneTask = OrbitoaTask(title: "Done", isCompleted: true, listID: homeList.id, categoryName: "Health")

        XCTAssertEqual(viewModel.sortedLists(from: [workList, homeList]).map(\.id), [homeList.id, workList.id])
        XCTAssertEqual(
            viewModel.availableCategories(from: [activeTask, doneTask], lists: [workList, homeList]),
            ["Health", "Office", "Personal"]
        )
        XCTAssertEqual(viewModel.filteredTasks(from: [activeTask, doneTask]).count, 2)

        viewModel.selectList(workList.id)
        XCTAssertEqual(viewModel.criteria.selectedListID, workList.id)
        XCTAssertEqual(viewModel.filteredTasks(from: [activeTask, doneTask]).map(\.id), [activeTask.id])
        viewModel.selectList(nil)
        XCTAssertNil(viewModel.criteria.selectedListID)

        viewModel.selectCategory("  Office ")
        XCTAssertEqual(viewModel.criteria.selectedCategory, "Office")
        viewModel.selectCategory("office")
        XCTAssertNil(viewModel.criteria.selectedCategory)
        viewModel.selectCategory("Personal")
        XCTAssertEqual(viewModel.criteria.selectedCategory, "Personal")
        viewModel.selectCategory("Health")
        XCTAssertEqual(viewModel.criteria.selectedCategory, "Health")
        viewModel.selectCategory("   ")
        XCTAssertNil(viewModel.criteria.selectedCategory)

        viewModel.selectList(homeList.id)
        viewModel.selectCategory("Health")
        viewModel.criteria.searchQuery = "Done"
        viewModel.clearFilters()

        XCTAssertNil(viewModel.criteria.selectedListID)
        XCTAssertNil(viewModel.criteria.selectedCategory)
        XCTAssertEqual(viewModel.criteria.searchQuery, "")
        XCTAssertTrue(viewModel.criteria.includeCompleted)
        XCTAssertEqual(viewModel.criteria.sortOption, .priority)
    }

    @MainActor
    func testCreateListValidationDefaultsAndSortOrder() async throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let viewModel = TodoInboxViewModel()

        XCTAssertNil(viewModel.createList(name: "", in: context))
        XCTAssertNil(viewModel.createList(name: "   \n ", in: context))
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<TaskList>()), 0)

        let homeList = try XCTUnwrap(
            viewModel.createList(
                name: "  Home Reset ",
                emoji: "  ",
                color: .mint,
                category: "  ",
                isPinned: true,
                in: context
            )
        )
        XCTAssertEqual(homeList.name, "Home Reset")
        XCTAssertEqual(homeList.emoji, "📋")
        XCTAssertEqual(homeList.badgeColor, .mint)
        XCTAssertEqual(homeList.category, "General")
        XCTAssertEqual(homeList.sortOrder, 0)
        XCTAssertTrue(homeList.isPinned)
        XCTAssertNil(viewModel.lastErrorMessage)

        homeList.sortOrder = 5
        let workList = try XCTUnwrap(
            viewModel.createList(
                name: " Work ",
                emoji: " 💻 ",
                color: .sky,
                category: " Focus ",
                isPinned: false,
                in: context
            )
        )
        XCTAssertEqual(workList.name, "Work")
        XCTAssertEqual(workList.emoji, "💻")
        XCTAssertEqual(workList.category, "Focus")
        XCTAssertEqual(workList.sortOrder, 6)
        XCTAssertFalse(workList.isPinned)
    }

    @MainActor
    func testUpdateAndTogglePinListValidation() async throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let viewModel = TodoInboxViewModel()

        let workList = try XCTUnwrap(
            viewModel.createList(
                name: "Work",
                emoji: "💻",
                color: .sky,
                category: "Focus",
                isPinned: false,
                in: context
            )
        )

        let invalidDraft = TodoListDraft(
            name: "\n ",
            emoji: "🚀",
            color: .peach,
            category: "Projects",
            isPinned: true
        )
        XCTAssertFalse(viewModel.updateList(workList, with: invalidDraft, in: context))
        XCTAssertEqual(workList.name, "Work")
        XCTAssertEqual(workList.emoji, "💻")
        XCTAssertEqual(workList.badgeColor, .sky)
        XCTAssertEqual(workList.category, "Focus")
        XCTAssertFalse(workList.isPinned)

        let validDraft = TodoListDraft(
            name: "  Studio Work ",
            emoji: "  ",
            color: .peach,
            category: "  ",
            isPinned: true
        )
        XCTAssertTrue(viewModel.updateList(workList, with: validDraft, in: context))
        XCTAssertEqual(workList.name, "Studio Work")
        XCTAssertEqual(workList.emoji, "📋")
        XCTAssertEqual(workList.badgeColor, .peach)
        XCTAssertEqual(workList.category, "General")
        XCTAssertTrue(workList.isPinned)

        viewModel.togglePinList(workList, in: context)
        XCTAssertFalse(workList.isPinned)
        viewModel.togglePinList(workList, in: context)
        XCTAssertTrue(workList.isPinned)
    }

    @MainActor
    func testDeleteListReassignmentAndSelectionPreservation() async throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let viewModel = TodoInboxViewModel()

        let homeList = try XCTUnwrap(viewModel.createList(name: "Home", in: context))
        let workList = try XCTUnwrap(viewModel.createList(name: "Work", in: context))
        let otherList = try XCTUnwrap(viewModel.createList(name: "Other", in: context))

        let taskInWork = OrbitoaTask(title: "Ship UI", listID: workList.id)
        let taskInHome = OrbitoaTask(title: "Water plants", listID: homeList.id)
        let taskInOther = OrbitoaTask(title: "Read book", listID: otherList.id)
        let unlistedTask = OrbitoaTask(title: "Loose note", listID: nil)
        context.insert(taskInWork)
        context.insert(taskInHome)
        context.insert(taskInOther)
        context.insert(unlistedTask)
        try context.save()

        viewModel.selectList(otherList.id)
        viewModel.deleteList(workList, in: context, reassignTasksTo: homeList.id)

        XCTAssertEqual(try context.fetchCount(FetchDescriptor<TaskList>()), 2)
        XCTAssertEqual(taskInWork.listID, homeList.id)
        XCTAssertEqual(taskInHome.listID, homeList.id)
        XCTAssertEqual(taskInOther.listID, otherList.id)
        XCTAssertNil(unlistedTask.listID)
        XCTAssertEqual(viewModel.criteria.selectedListID, otherList.id)

        viewModel.selectList(homeList.id)
        viewModel.deleteList(homeList, in: context, reassignTasksTo: otherList.id)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<TaskList>()), 1)
        XCTAssertEqual(taskInWork.listID, otherList.id)
        XCTAssertEqual(taskInHome.listID, otherList.id)
        XCTAssertEqual(viewModel.criteria.selectedListID, otherList.id)

        viewModel.deleteList(otherList, in: context, reassignTasksTo: otherList.id)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<TaskList>()), 0)
        XCTAssertNil(taskInWork.listID)
        XCTAssertNil(taskInHome.listID)
        XCTAssertNil(taskInOther.listID)
        XCTAssertNil(viewModel.criteria.selectedListID)

        let tempList = try XCTUnwrap(viewModel.createList(name: "Temp", in: context))
        let tempTask = OrbitoaTask(title: "Temp item", listID: tempList.id)
        context.insert(tempTask)
        try context.save()
        viewModel.selectList(tempList.id)
        viewModel.deleteList(tempList, in: context)
        XCTAssertNil(tempTask.listID)
        XCTAssertNil(viewModel.criteria.selectedListID)
    }
}
