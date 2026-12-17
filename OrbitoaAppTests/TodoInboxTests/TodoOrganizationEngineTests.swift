import Foundation
import XCTest

@testable import OrbitoaApp

final class TodoOrganizationEngineFilterTests: XCTestCase {
    func testFilterCriteriaDefaultsAndEquatableBoundaries() {
        let defaults = TodoFilterCriteria()
        XCTAssertNil(defaults.selectedListID)
        XCTAssertNil(defaults.selectedCategory)
        XCTAssertEqual(defaults.searchQuery, "")
        XCTAssertFalse(defaults.includeCompleted)
        XCTAssertEqual(defaults.sortOption, .chronological)

        var listChanged = defaults
        listChanged.selectedListID = UUID()
        XCTAssertNotEqual(defaults, listChanged)

        var categoryChanged = defaults
        categoryChanged.selectedCategory = "Work"
        XCTAssertNotEqual(defaults, categoryChanged)

        var queryChanged = defaults
        queryChanged.searchQuery = "bill"
        XCTAssertNotEqual(defaults, queryChanged)

        var completedChanged = defaults
        completedChanged.includeCompleted = true
        XCTAssertNotEqual(defaults, completedChanged)

        var sortChanged = defaults
        sortChanged.sortOption = .priority
        XCTAssertNotEqual(defaults, sortChanged)
    }

    func testValidateListNameAndNormalizedNonEmpty() {
        XCTAssertNil(TodoOrganizationEngine.normalizedNonEmpty(nil))
        XCTAssertNil(TodoOrganizationEngine.normalizedNonEmpty(""))
        XCTAssertNil(TodoOrganizationEngine.normalizedNonEmpty("   \t\n "))
        XCTAssertEqual(TodoOrganizationEngine.normalizedNonEmpty("  Valid Name \n "), "Valid Name")
        XCTAssertEqual(TodoOrganizationEngine.normalizedNonEmpty("Exact"), "Exact")

        XCTAssertNil(TodoOrganizationEngine.validateListName(""))
        XCTAssertNil(TodoOrganizationEngine.validateListName("   \n\t "))
        XCTAssertEqual(TodoOrganizationEngine.validateListName("  Errands \n "), "Errands")
        XCTAssertEqual(TodoOrganizationEngine.validateListName("Work & Focus"), "Work & Focus")
    }

    func testExtractCategoriesHandlesEmptyWhitespaceAndCaseDuplicates() {
        XCTAssertTrue(TodoOrganizationEngine.extractCategories(from: [], lists: []).isEmpty)

        let blankList = TaskList(name: "Misc", category: "  \n\t ")
        let blankTask = OrbitoaTask(title: "Unfiled", categoryName: "   ")
        let nilTask = OrbitoaTask(title: "NoCat", categoryName: nil)
        XCTAssertTrue(
            TodoOrganizationEngine.extractCategories(
                from: [blankTask, nilTask],
                lists: [blankList]
            ).isEmpty
        )

        let workList = TaskList(name: "Work", category: "  Work ")
        let alphaList = TaskList(name: "Alpha", category: "alpha")
        let lifeTask = OrbitoaTask(title: "Bills", categoryName: "Life")
        let dupWorkTask = OrbitoaTask(title: "Draft", categoryName: "WORK")
        let focusTask = OrbitoaTask(title: "Study", categoryName: "  deep focus ")
        let dupFocusTask = OrbitoaTask(title: "Read", categoryName: "Deep Focus")

        let categories = TodoOrganizationEngine.extractCategories(
            from: [lifeTask, dupWorkTask, focusTask, dupFocusTask, blankTask, nilTask],
            lists: [workList, blankList, alphaList]
        )
        XCTAssertEqual(categories, ["alpha", "deep focus", "Life", "Work"])
    }

    func testTaskCountRespectsListIDAndIncludeCompleted() {
        let listA = UUID()
        let listB = UUID()
        XCTAssertEqual(TodoOrganizationEngine.taskCount(for: listA, in: []), 0)

        let tasks = [
            OrbitoaTask(title: "A1", isCompleted: false, listID: listA),
            OrbitoaTask(title: "A2", isCompleted: true, listID: listA),
            OrbitoaTask(title: "B1", isCompleted: false, listID: listB),
            OrbitoaTask(title: "None", isCompleted: false, listID: nil)
        ]

        XCTAssertEqual(TodoOrganizationEngine.taskCount(for: listA, in: tasks), 1)
        XCTAssertEqual(TodoOrganizationEngine.taskCount(for: listA, in: tasks, includeCompleted: false), 1)
        XCTAssertEqual(TodoOrganizationEngine.taskCount(for: listA, in: tasks, includeCompleted: true), 2)
        XCTAssertEqual(TodoOrganizationEngine.taskCount(for: listB, in: tasks, includeCompleted: true), 1)
        XCTAssertEqual(TodoOrganizationEngine.taskCount(for: UUID(), in: tasks, includeCompleted: true), 0)
    }

    func testFilterAndSortByCompletedListAndCategory() {
        XCTAssertTrue(
            TodoOrganizationEngine.filterAndSort(
                [],
                criteria: TodoFilterCriteria(includeCompleted: true, searchQuery: "any")
            ).isEmpty
        )

        let listA = UUID()
        let listB = UUID()
        let task1 = OrbitoaTask(title: "Pay bill", listID: listA, categoryName: "Finance")
        let task2 = OrbitoaTask(title: "Stretch", isCompleted: true, listID: listA, categoryName: "Wellness")
        let task3 = OrbitoaTask(title: "Planning", listID: listB, categoryName: "  finance ")
        let task4 = OrbitoaTask(title: "Walk dog", listID: nil, categoryName: "   ")
        let all = [task1, task2, task3, task4]

        let defaultVisible = TodoOrganizationEngine.filterAndSort(all, criteria: TodoFilterCriteria())
        XCTAssertEqual(Set(defaultVisible.map(\.id)), [task1.id, task3.id, task4.id])

        let withCompleted = TodoOrganizationEngine.filterAndSort(
            all,
            criteria: TodoFilterCriteria(includeCompleted: true)
        )
        XCTAssertEqual(Set(withCompleted.map(\.id)), [task1.id, task2.id, task3.id, task4.id])

        let byListA = TodoOrganizationEngine.filterAndSort(
            all,
            criteria: TodoFilterCriteria(selectedListID: listA)
        )
        XCTAssertEqual(byListA.map(\.id), [task1.id])

        let byListAWithDone = TodoOrganizationEngine.filterAndSort(
            all,
            criteria: TodoFilterCriteria(selectedListID: listA, includeCompleted: true)
        )
        XCTAssertEqual(Set(byListAWithDone.map(\.id)), [task1.id, task2.id])

        let byCategory = TodoOrganizationEngine.filterAndSort(
            all,
            criteria: TodoFilterCriteria(selectedCategory: "  FINANCE ")
        )
        XCTAssertEqual(Set(byCategory.map(\.id)), [task1.id, task3.id])

        let partialCategory = TodoOrganizationEngine.filterAndSort(
            all,
            criteria: TodoFilterCriteria(selectedCategory: "Fin")
        )
        XCTAssertTrue(partialCategory.isEmpty)

        let blankCategory = TodoOrganizationEngine.filterAndSort(
            all,
            criteria: TodoFilterCriteria(selectedCategory: "  \n\t ")
        )
        XCTAssertEqual(Set(blankCategory.map(\.id)), [task1.id, task3.id, task4.id])
    }

    func testFilterAndSortSearchQueryBranches() {
        let listB = UUID()
        let task1 = OrbitoaTask(
            title: "Pay electricity bill",
            notes: "Check autopay portal",
            categoryName: "Finance"
        )
        task1.subtasks = [SubTask(title: "Download receipt PDF", parentTask: task1)]

        let task2 = OrbitoaTask(
            title: "Morning stretch",
            notes: "Ten calm minutes",
            isCompleted: true,
            categoryName: "Wellness"
        )
        let task3 = OrbitoaTask(
            title: "Sprint planning",
            notes: "Prepare backlog notes",
            listID: listB,
            categoryName: nil
        )
        let all = [task1, task2, task3]

        let blankSearch = TodoOrganizationEngine.filterAndSort(
            all,
            criteria: TodoFilterCriteria(searchQuery: "   \t\n ")
        )
        XCTAssertEqual(Set(blankSearch.map(\.id)), [task1.id, task3.id])

        let byTitle = TodoOrganizationEngine.filterAndSort(
            all,
            criteria: TodoFilterCriteria(searchQuery: "  ELECTRICITY ")
        )
        XCTAssertEqual(byTitle.map(\.id), [task1.id])

        let byNotes = TodoOrganizationEngine.filterAndSort(
            all,
            criteria: TodoFilterCriteria(searchQuery: "backlog")
        )
        XCTAssertEqual(byNotes.map(\.id), [task3.id])

        let byCategory = TodoOrganizationEngine.filterAndSort(
            all,
            criteria: TodoFilterCriteria(includeCompleted: true, searchQuery: "wellness")
        )
        XCTAssertEqual(byCategory.map(\.id), [task2.id])

        let bySubtask = TodoOrganizationEngine.filterAndSort(
            all,
            criteria: TodoFilterCriteria(searchQuery: "receipt pdf")
        )
        XCTAssertEqual(bySubtask.map(\.id), [task1.id])

        let combinedMismatch = TodoOrganizationEngine.filterAndSort(
            all,
            criteria: TodoFilterCriteria(selectedListID: listB, includeCompleted: true, searchQuery: "stretch")
        )
        XCTAssertTrue(combinedMismatch.isEmpty)
    }
}

final class TodoOrganizationEngineSortTests: XCTestCase {
    func testSortOptionsPriorityDurationAlphabeticalAndChronological() {
        let base = Date(timeIntervalSince1970: 1_700_000_000)
        let earlyStartLateSchedule = OrbitoaTask(
            title: "Alpha",
            priority: .low,
            scheduledDate: base.addingTimeInterval(7200),
            startTime: base.addingTimeInterval(600),
            durationMinutes: 60,
            sortOrder: 2,
            createdAt: base.addingTimeInterval(20)
        )
        let dateOnlyScheduled = OrbitoaTask(
            title: "beta",
            priority: .high,
            scheduledDate: base.addingTimeInterval(1800),
            startTime: nil,
            durationMinutes: 15,
            sortOrder: 1,
            createdAt: base.addingTimeInterval(10)
        )
        let unscheduled = OrbitoaTask(
            title: "Gamma",
            priority: .medium,
            scheduledDate: nil,
            startTime: nil,
            durationMinutes: 30,
            sortOrder: 0,
            createdAt: base
        )
        let tasks = [unscheduled, earlyStartLateSchedule, dateOnlyScheduled]

        let chrono = TodoOrganizationEngine.filterAndSort(
            tasks,
            criteria: TodoFilterCriteria(sortOption: .chronological)
        )
        XCTAssertEqual(chrono.map(\.title), ["Alpha", "beta", "Gamma"])

        let byPriority = TodoOrganizationEngine.filterAndSort(
            tasks,
            criteria: TodoFilterCriteria(sortOption: .priority)
        )
        XCTAssertEqual(byPriority.map(\.title), ["beta", "Gamma", "Alpha"])

        let byDuration = TodoOrganizationEngine.filterAndSort(
            tasks,
            criteria: TodoFilterCriteria(sortOption: .duration)
        )
        XCTAssertEqual(byDuration.map(\.title), ["beta", "Gamma", "Alpha"])

        let byAlpha = TodoOrganizationEngine.filterAndSort(
            tasks,
            criteria: TodoFilterCriteria(sortOption: .alphabetical)
        )
        XCTAssertEqual(byAlpha.map(\.title), ["Alpha", "beta", "Gamma"])
    }

    func testSortTieBreakersAcrossAllFourSortOptions() {
        let base = Date(timeIntervalSince1970: 1_700_000_000)
        let idLow = UUID(uuidString: "00000000-0000-0000-0000-000000000001") ?? UUID()
        let idHigh = UUID(uuidString: "00000000-0000-0000-0000-000000000002") ?? UUID()

        let samePriorityEarly = OrbitoaTask(
            title: "B-Early",
            priority: .high,
            startTime: base,
            durationMinutes: 30,
            createdAt: base.addingTimeInterval(100)
        )
        let samePriorityLate = OrbitoaTask(
            title: "A-Late",
            priority: .high,
            startTime: base.addingTimeInterval(600),
            durationMinutes: 30,
            createdAt: base
        )
        let samePriorityUnscheduled = OrbitoaTask(
            title: "C-Unscheduled",
            priority: .high,
            durationMinutes: 30,
            createdAt: base
        )

        let priorityTies = TodoOrganizationEngine.filterAndSort(
            [samePriorityUnscheduled, samePriorityLate, samePriorityEarly],
            criteria: TodoFilterCriteria(sortOption: .priority)
        )
        XCTAssertEqual(priorityTies.map(\.title), ["B-Early", "A-Late", "C-Unscheduled"])

        let durationTies = TodoOrganizationEngine.filterAndSort(
            [samePriorityUnscheduled, samePriorityLate, samePriorityEarly],
            criteria: TodoFilterCriteria(sortOption: .duration)
        )
        XCTAssertEqual(durationTies.map(\.title), ["B-Early", "A-Late", "C-Unscheduled"])

        let sameTitleEarlierCreated = OrbitoaTask(
            title: "task",
            startTime: base.addingTimeInterval(900),
            createdAt: base
        )
        let sameTitleLaterCreated = OrbitoaTask(
            title: "Task",
            startTime: base,
            createdAt: base.addingTimeInterval(50)
        )
        let alphaTie = TodoOrganizationEngine.filterAndSort(
            [sameTitleLaterCreated, sameTitleEarlierCreated],
            criteria: TodoFilterCriteria(sortOption: .alphabetical)
        )
        XCTAssertEqual(alphaTie.map(\.id), [sameTitleEarlierCreated.id, sameTitleLaterCreated.id])

        let tieCreated = OrbitoaTask(title: "Zed", sortOrder: 5, createdAt: base)
        let tieOrderLow = OrbitoaTask(title: "Zed", sortOrder: 1, createdAt: base.addingTimeInterval(10))
        let tieOrderHigh = OrbitoaTask(title: "Alpha", sortOrder: 2, createdAt: base.addingTimeInterval(10))
        let tieTitleA = OrbitoaTask(id: idHigh, title: "Beta", sortOrder: 3, createdAt: base.addingTimeInterval(10))
        let tieTitleB = OrbitoaTask(id: idLow, title: "Gamma", sortOrder: 3, createdAt: base.addingTimeInterval(10))
        let tieIdLow = OrbitoaTask(id: idLow, title: "Same", sortOrder: 4, createdAt: base.addingTimeInterval(10))
        let tieIdHigh = OrbitoaTask(id: idHigh, title: "same", sortOrder: 4, createdAt: base.addingTimeInterval(10))

        let fullCascade = TodoOrganizationEngine.filterAndSort(
            [tieIdHigh, tieTitleB, tieOrderHigh, tieCreated, tieIdLow, tieTitleA, tieOrderLow],
            criteria: TodoFilterCriteria(sortOption: .chronological)
        )
        XCTAssertEqual(
            fullCascade.map(\.id),
            [
                tieCreated.id,
                tieOrderLow.id,
                tieOrderHigh.id,
                tieTitleA.id,
                tieTitleB.id,
                tieIdLow.id,
                tieIdHigh.id
            ]
        )
    }

    func testSortListsOrderingAndTieBreakers() {
        XCTAssertTrue(TodoOrganizationEngine.sortLists([]).isEmpty)

        let base = Date(timeIntervalSince1970: 1_700_000_000)
        let idLow = UUID(uuidString: "00000000-0000-0000-0000-000000000001") ?? UUID()
        let idHigh = UUID(uuidString: "00000000-0000-0000-0000-000000000002") ?? UUID()

        let pinnedHighOrder = TaskList(
            name: "Zeta",
            sortOrder: 10,
            isPinned: true,
            createdAt: base.addingTimeInterval(90)
        )
        let unpinnedLowOrder = TaskList(name: "Alpha", sortOrder: 0, isPinned: false, createdAt: base)
        let unpinnedOrder1Early = TaskList(
            name: "Zebra",
            sortOrder: 1,
            isPinned: false,
            createdAt: base.addingTimeInterval(10)
        )
        let unpinnedOrder1LateAlpha = TaskList(
            name: "beta",
            sortOrder: 1,
            isPinned: false,
            createdAt: base.addingTimeInterval(20)
        )
        let unpinnedOrder1LateGamma = TaskList(
            name: "Gamma",
            sortOrder: 1,
            isPinned: false,
            createdAt: base.addingTimeInterval(20)
        )
        let sameNameIdLow = TaskList(
            id: idLow,
            name: "Delta",
            sortOrder: 2,
            isPinned: false,
            createdAt: base.addingTimeInterval(30)
        )
        let sameNameIdHigh = TaskList(
            id: idHigh,
            name: "delta",
            sortOrder: 2,
            isPinned: false,
            createdAt: base.addingTimeInterval(30)
        )

        let sorted = TodoOrganizationEngine.sortLists([
            sameNameIdHigh,
            unpinnedOrder1LateGamma,
            unpinnedLowOrder,
            pinnedHighOrder,
            sameNameIdLow,
            unpinnedOrder1LateAlpha,
            unpinnedOrder1Early
        ])

        XCTAssertEqual(
            sorted.map(\.id),
            [
                pinnedHighOrder.id,
                unpinnedLowOrder.id,
                unpinnedOrder1Early.id,
                unpinnedOrder1LateAlpha.id,
                unpinnedOrder1LateGamma.id,
                sameNameIdLow.id,
                sameNameIdHigh.id
            ]
        )
    }
}
