import Foundation
import SwiftData
import XCTest

@testable import NebliiApp

final class TodoInboxOverhaulTests: XCTestCase {
    func testTodoGroupingAndSortOptionsCoverAllScreenshotModes() {
        XCTAssertEqual(
            TodoGroupingOption.allCases.map(\.displayName),
            ["No grouping", "Priority", "Task size", "Eisenhower matrix"]
        )
        XCTAssertEqual(
            TodoSortOption.allCases.map(\.displayName),
            ["Manual order", "Alphabetical", "Duration"]
        )
    }

    func testManualAlphabeticalAndDurationTodoSorting() {
        let base = Date(timeIntervalSince1970: 1_700_000_000)
        let sendEmails = NebliiTask(
            title: "Send work emails",
            durationMinutes: 15,
            sortOrder: 0,
            createdAt: base
        )
        let organizeWorkspace = NebliiTask(
            title: "Organize workspace",
            durationMinutes: 30,
            sortOrder: 1,
            createdAt: base.addingTimeInterval(10)
        )
        let prepareBreakfast = NebliiTask(
            title: "Prepare breakfast",
            durationMinutes: 10,
            sortOrder: 2,
            createdAt: base.addingTimeInterval(20)
        )
        let tasks = [prepareBreakfast, sendEmails, organizeWorkspace]

        let manual = TodoOrganizationEngine.filterAndSort(
            tasks,
            criteria: TodoFilterCriteria(),
            todoSortOption: .manual
        )
        XCTAssertEqual(
            manual.map(\.title),
            ["Send work emails", "Organize workspace", "Prepare breakfast"]
        )

        let alpha = TodoOrganizationEngine.filterAndSort(
            tasks,
            criteria: TodoFilterCriteria(),
            todoSortOption: .alphabetical
        )
        XCTAssertEqual(
            alpha.map(\.title),
            ["Organize workspace", "Prepare breakfast", "Send work emails"]
        )

        let byDuration = TodoOrganizationEngine.filterAndSort(
            tasks,
            criteria: TodoFilterCriteria(),
            todoSortOption: .duration
        )
        XCTAssertEqual(
            byDuration.map(\.title),
            ["Prepare breakfast", "Send work emails", "Organize workspace"]
        )
    }

    func testTaskSizeBucketAndEisenhowerQuadrantClassification() {
        XCTAssertEqual(TodoTaskSizeBucket.bucket(for: 10), .quick)
        XCTAssertEqual(TodoTaskSizeBucket.bucket(for: 15), .medium)
        XCTAssertEqual(TodoTaskSizeBucket.bucket(for: 45), .medium)
        XCTAssertEqual(TodoTaskSizeBucket.bucket(for: 60), .long)

        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let urgentHigh = NebliiTask(title: "Urgent", priority: .high, scheduledDate: now)
        let nonUrgentHigh = NebliiTask(title: "Strategic", priority: .high)
        let nonUrgentMedium = NebliiTask(title: "Delegate", priority: .medium)
        let lowTask = NebliiTask(title: "Later", priority: .low)

        XCTAssertEqual(TodoEisenhowerQuadrant.quadrant(for: urgentHigh), .doFirst)
        XCTAssertEqual(TodoEisenhowerQuadrant.quadrant(for: nonUrgentHigh), .schedule)
        XCTAssertEqual(TodoEisenhowerQuadrant.quadrant(for: nonUrgentMedium), .delegate)
        XCTAssertEqual(TodoEisenhowerQuadrant.quadrant(for: lowTask), .eliminate)
    }

    @MainActor
    func testTaskListDetailsPersistenceAndReordering() throws {
        let config = ModelConfiguration(
            isStoredInMemoryOnly: true,
            groupContainer: .none,
            cloudKitDatabase: .none
        )
        let container = try ModelContainer(
            for: NebliiTask.self,
            SubTask.self,
            TaskList.self,
            configurations: config
        )
        let context = container.mainContext
        let viewModel = TodoInboxViewModel()

        let cleaningDescription = "Specific cleaning and reset tasks, such as laundry, dishes, vacuuming."
        let cleaning = viewModel.createList(
            name: "Cleaning",
            details: "  \(cleaningDescription)  ",
            emoji: "🧽",
            color: .sky,
            category: "Home",
            in: context
        )
        let work = viewModel.createList(
            name: "Work",
            details: "Daily work follow-ups",
            emoji: "💻",
            color: .cream,
            category: "Work",
            in: context
        )

        XCTAssertEqual(cleaning?.details, cleaningDescription)
        XCTAssertEqual(work?.details, "Daily work follow-ups")

        if let cleaning, let work {
            XCTAssertTrue(viewModel.reorderLists([work, cleaning], in: context))
            XCTAssertEqual(work.sortOrder, 0)
            XCTAssertEqual(cleaning.sortOrder, 1)
        } else {
            XCTFail("Expected lists to be created")
        }
    }

    func testCosmicLatteTokensMatchExpectedHexValues() {
        XCTAssertEqual(NebliiColor.cosmicLatte, NebliiColor.hex("#FFF8E7"))
        XCTAssertEqual(NebliiColor.cosmicLatteInk, NebliiColor.hex("#111111"))
        XCTAssertEqual(NebliiBadgeColor.lavender.hexValue, "#FFF8E7")
        XCTAssertEqual(NebliiBadgeColor.lavender.displayName, "Latte")
    }
}
