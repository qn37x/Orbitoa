import Foundation
import SwiftData
import XCTest

@testable import LiviiApp

final class LiviiWorkspaceChangeTests: XCTestCase {
    @MainActor
    func testSnapshotAliasesAndInPlaceReorganizationWithUndo() async throws {
        let container = try LiviiModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext

        let existingList = TaskList(name: "Personal", emoji: "🏠", category: "Home", sortOrder: 0)
        let taskA = LiviiTask(title: "Design landing page", priority: .medium, durationMinutes: 45, sortOrder: 0)
        let taskB = LiviiTask(title: "Fix login bug", priority: .low, durationMinutes: 30, sortOrder: 1)
        let taskC = LiviiTask(title: "Fix login bug duplicate", priority: .low, durationMinutes: 20, sortOrder: 2)
        context.insert(existingList)
        context.insert(taskA)
        context.insert(taskB)
        context.insert(taskC)
        try context.save()

        let store = SwiftDataLiviiTaskStore(modelContext: context)
        let snapshot = try await store.fetchWorkspaceSnapshot(scope: "active")
        XCTAssertEqual(snapshot.lists.count, 1)
        XCTAssertEqual(snapshot.lists.first?.ref, "L1")
        XCTAssertEqual(snapshot.tasks.count, 3)
        XCTAssertEqual(snapshot.tasks.map(\.ref), ["T1", "T2", "T3"])

        let payloadJSON = Data(
            """
            {
              "planTitle": "Organize Livii project",
              "operations": [
                {"op": "create_list", "tempId": "NEW_L1", "name": "Livii", "emoji": "🚀", "category": "Work"},
                {"op": "update_list", "ref": "L1", "name": "Home & Life", "isPinned": true},
                {"op": "move_task", "ref": "T1", "targetListRef": "NEW_L1"},
                {"op": "update_task", "ref": "T1", "priority": "high", "durationMinutes": 60},
                {"op": "add_subtasks", "ref": "T1", "steps": ["Hero copy", "CTA buttons"]},
                {"op": "merge_tasks", "ref": "T2", "secondaryRefs": ["T3"], "title": "Fix login flow"},
                {"op": "complete_task", "ref": "T2"},
                {"op": "convert_to_routine", "ref": "T1", "title": "Design Review", "steps": ["Audit", "Ship"]}
              ]
            }
            """.utf8
        )
        let decoded = try JSONDecoder().decode(LiviiDecodedWorkspaceChangesPayload.self, from: payloadJSON)
        XCTAssertEqual(decoded.operations.count, 8)

        let proposed = try await store.proposeWorkspaceChanges(
            LiviiProposedWorkspacePlan(planTitle: decoded.planTitle, operations: decoded.operations)
        )
        XCTAssertEqual(proposed.operations.count, 8)
        XCTAssertEqual(proposed.operations[2].resolvedTargetID, taskA.id)

        let applyResult = LiviiWorkspaceChangeApplier.apply(proposed, in: context)
        XCTAssertEqual(applyResult.appliedCount, 8)
        XCTAssertNotNil(applyResult.undoSnapshot)

        let listsAfter = try context.fetch(FetchDescriptor<TaskList>())
        let tasksAfter = try context.fetch(FetchDescriptor<LiviiTask>())
        let routinesAfter = try context.fetch(FetchDescriptor<RoutineTemplate>())
        XCTAssertEqual(listsAfter.count, 2)
        XCTAssertEqual(tasksAfter.count, 2)
        XCTAssertEqual(routinesAfter.count, 1)

        let liviiList = try XCTUnwrap(listsAfter.first { $0.name == "Livii" })
        XCTAssertEqual(taskA.listID, liviiList.id)
        XCTAssertEqual(taskA.priority, .high)
        XCTAssertEqual(taskA.durationMinutes, 60)
        XCTAssertEqual(taskA.subtasks.count, 2)
        XCTAssertEqual(taskB.title, "Fix login flow")
        XCTAssertTrue(taskB.isCompleted)
        XCTAssertEqual(existingList.name, "Home & Life")
        XCTAssertTrue(existingList.isPinned)

        let undoSnapshot = try XCTUnwrap(applyResult.undoSnapshot)
        XCTAssertTrue(LiviiWorkspaceChangeApplier.undo(undoSnapshot, in: context))

        let listsUndone = try context.fetch(FetchDescriptor<TaskList>())
        let tasksUndone = try context.fetch(FetchDescriptor<LiviiTask>())
        let routinesUndone = try context.fetch(FetchDescriptor<RoutineTemplate>())
        XCTAssertEqual(listsUndone.count, 1)
        XCTAssertEqual(listsUndone.first?.name, "Personal")
        XCTAssertEqual(tasksUndone.count, 3)
        XCTAssertEqual(routinesUndone.count, 0)
        XCTAssertNil(taskA.listID)
        XCTAssertEqual(taskA.priority, .medium)
        XCTAssertEqual(taskA.subtasks.count, 0)
        XCTAssertEqual(taskB.title, "Fix login bug")
        XCTAssertFalse(taskB.isCompleted)
    }

    @MainActor
    func testDeleteListReassignsTasksAndDeleteTaskUndoRestoresTask() async throws {
        let container = try LiviiModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext

        let oldList = TaskList(name: "Temp", emoji: "🗂️", sortOrder: 0)
        let task = LiviiTask(title: "Clean desk", sortOrder: 0, listID: oldList.id)
        let doomed = LiviiTask(title: "Obsolete reminder", sortOrder: 1)
        context.insert(oldList)
        context.insert(task)
        context.insert(doomed)
        try context.save()

        let store = SwiftDataLiviiTaskStore(modelContext: context)
        _ = try await store.fetchWorkspaceSnapshot(scope: "active")

        let plan = try await store.proposeWorkspaceChanges(
            LiviiProposedWorkspacePlan(
                planTitle: "Cleanup",
                operations: [
                    LiviiWorkspaceChangeItem(kind: .deleteList, targetRef: "L1", targetListRef: "inbox"),
                    LiviiWorkspaceChangeItem(kind: .deleteTask, targetRef: "T2")
                ]
            )
        )
        let applied = LiviiWorkspaceChangeApplier.apply(plan, in: context)
        XCTAssertEqual(applied.appliedCount, 2)
        XCTAssertNil(task.listID)
        XCTAssertEqual(try context.fetch(FetchDescriptor<TaskList>()).count, 0)
        XCTAssertEqual(try context.fetch(FetchDescriptor<LiviiTask>()).count, 1)

        let snapshot = try XCTUnwrap(applied.undoSnapshot)
        XCTAssertTrue(LiviiWorkspaceChangeApplier.undo(snapshot, in: context))
        XCTAssertEqual(try context.fetch(FetchDescriptor<TaskList>()).count, 1)
        XCTAssertEqual(try context.fetch(FetchDescriptor<LiviiTask>()).count, 2)
        XCTAssertEqual(task.listID, oldList.id)
    }

    @MainActor
    func testMessageMetadataPersistsWorkspacePlanAndCoordinatorVoiceBar() throws {
        let plan = LiviiProposedWorkspacePlan(
            planTitle: "Sort inbox",
            operations: [
                LiviiWorkspaceChangeItem(kind: .createList, tempListRef: "NEW_L1", title: "Work")
            ]
        )
        let message = AICompanionMessage(role: .assistant, text: "Ready to apply", workspacePlan: plan)
        let persisted = message.makePersistedMessage(sortOrder: 0)
        let restored = persisted.toCompanionMessage()
        XCTAssertEqual(restored.workspacePlan?.planTitle, "Sort inbox")
        XCTAssertEqual(restored.workspacePlan?.operations.count, 1)

        let coordinator = LiviiRootCoordinator()
        XCTAssertFalse(coordinator.isVoiceActionBarPresented)
        coordinator.presentVoiceActionBar()
        XCTAssertTrue(coordinator.isVoiceActionBarPresented)
        coordinator.dismissVoiceActionBar()
        XCTAssertFalse(coordinator.isVoiceActionBarPresented)
        XCTAssertEqual(coordinator.quickVoiceController.phase, .idle)
    }
}
