import Foundation
import SwiftData
import XCTest

@testable import OrbitoaApp

final class TodoDragDropTests: XCTestCase {
    @MainActor
    func testPriorityDropMutatesAndSkipsSameGroup() throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let task = OrbitoaTask(title: "Draft roadmap", priority: .medium)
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
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let task = OrbitoaTask(title: "Review PR", durationMinutes: 30)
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
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let referenceDate = Date(timeIntervalSince1970: 1_750_000_000)
        let task = OrbitoaTask(title: "Prepare launch", priority: .low)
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
}
