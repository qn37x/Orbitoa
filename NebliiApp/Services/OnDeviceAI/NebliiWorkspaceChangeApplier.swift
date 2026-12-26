import Foundation
import SwiftData

/// Captured pre-mutation state for a `NebliiTask`, enabling 1-tap Undo after applying an AI change plan.
public struct NebliiTaskUndoRecord: Sendable {
    public let id: UUID
    public let title: String
    public let emoji: String
    public let badgeColorRaw: String
    public let durationMinutes: Int
    public let sectionRaw: String
    public let priorityRaw: String
    public let listID: UUID?
    public let categoryName: String?
    public let scheduledDate: Date?
    public let startTime: Date?
    public let sortOrder: Int
    public let isCompleted: Bool
    public let completedAt: Date?
    public let subtaskTitles: [(title: String, isCompleted: Bool)]
    public let wasDeleted: Bool
}

/// Captured pre-mutation state for a `TaskList`.
public struct NebliiListUndoRecord: Sendable {
    public let id: UUID
    public let name: String
    public let details: String
    public let emoji: String
    public let badgeColorRaw: String
    public let category: String
    public let sortOrder: Int
    public let isPinned: Bool
    public let wasDeleted: Bool
}

/// In-memory undo snapshot recorded right before applying a `NebliiProposedWorkspacePlan`.
public struct NebliiWorkspaceUndoSnapshot: Sendable {
    public let createdTaskIDs: [UUID]
    public let createdListIDs: [UUID]
    public let createdRoutineIDs: [UUID]
    public let taskRecords: [NebliiTaskUndoRecord]
    public let listRecords: [NebliiListUndoRecord]
}

/// Outcome returned after applying a `NebliiProposedWorkspacePlan` to SwiftData.
public struct NebliiWorkspaceApplyResult: Sendable {
    public let appliedCount: Int
    public let statusText: String
    public let undoSnapshot: NebliiWorkspaceUndoSnapshot?
}

/// Executes approved `NebliiProposedWorkspacePlan` batches atomically in SwiftData with full Undo support.
@MainActor
public enum NebliiWorkspaceChangeApplier {
    struct ApplyState {
        var appliedCount = 0
        var createdTaskIDs: [UUID] = []
        var createdListIDs: [UUID] = []
        var createdRoutineIDs: [UUID] = []
        var taskSnapshots: [UUID: NebliiTaskUndoRecord] = [:]
        var listSnapshots: [UUID: NebliiListUndoRecord] = [:]
    }

    struct ApplyContext {
        var taskByID: [UUID: NebliiTask]
        var listByID: [UUID: TaskList]
        var tempListIDs: [String: UUID] = [:]
        var state = ApplyState()
        let calendar: Calendar
        let modelContext: ModelContext
    }

    public static func apply(
        _ plan: NebliiProposedWorkspacePlan,
        in context: ModelContext,
        sharedDefaults: NebliiSharedDefaults = NebliiSharedDefaults(),
        calendar: Calendar = .current
    ) -> NebliiWorkspaceApplyResult {
        let selected = plan.selectedOperations
        guard !selected.isEmpty else {
            return NebliiWorkspaceApplyResult(appliedCount: 0, statusText: "No changes selected", undoSnapshot: nil)
        }

        let allTasks = (try? context.fetch(FetchDescriptor<NebliiTask>())) ?? []
        let allLists = (try? context.fetch(FetchDescriptor<TaskList>())) ?? []
        var ctx = ApplyContext(
            taskByID: Dictionary(allTasks.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first }),
            listByID: Dictionary(allLists.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first }),
            calendar: calendar,
            modelContext: context
        )

        let ordered = selected.sorted { priorityOrder($0.kind) < priorityOrder($1.kind) }
        for operation in ordered {
            execute(operation, ctx: &ctx)
        }

        guard ctx.state.appliedCount > 0 else {
            return NebliiWorkspaceApplyResult(
                appliedCount: 0,
                statusText: "No matching items to update",
                undoSnapshot: nil
            )
        }

        _ = context.nebliiSave(operation: "WorkspaceChangeApplier.apply")
        sharedDefaults.syncWidgetSnapshots(in: context, forDay: Date(), calendar: calendar)
        let noun = ctx.state.appliedCount == 1 ? "change" : "changes"
        let snapshot = NebliiWorkspaceUndoSnapshot(
            createdTaskIDs: ctx.state.createdTaskIDs,
            createdListIDs: ctx.state.createdListIDs,
            createdRoutineIDs: ctx.state.createdRoutineIDs,
            taskRecords: Array(ctx.state.taskSnapshots.values),
            listRecords: Array(ctx.state.listSnapshots.values)
        )
        return NebliiWorkspaceApplyResult(
            appliedCount: ctx.state.appliedCount,
            statusText: "Applied \(ctx.state.appliedCount) \(noun)",
            undoSnapshot: snapshot
        )
    }

    @discardableResult
    public static func undo(
        _ snapshot: NebliiWorkspaceUndoSnapshot,
        in context: ModelContext,
        sharedDefaults: NebliiSharedDefaults = NebliiSharedDefaults(),
        calendar: Calendar = .current
    ) -> Bool {
        let existingTasks = (try? context.fetch(FetchDescriptor<NebliiTask>())) ?? []
        let existingLists = (try? context.fetch(FetchDescriptor<TaskList>())) ?? []
        let existingRoutines = (try? context.fetch(FetchDescriptor<RoutineTemplate>())) ?? []
        let taskMap = Dictionary(existingTasks.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let listMap = Dictionary(existingLists.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let routineMap = Dictionary(existingRoutines.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })

        for id in snapshot.createdTaskIDs { if let task = taskMap[id] { context.delete(task) } }
        for id in snapshot.createdListIDs { if let list = listMap[id] { context.delete(list) } }
        for id in snapshot.createdRoutineIDs { if let routine = routineMap[id] { context.delete(routine) } }

        for rec in snapshot.listRecords { restoreList(rec, existing: listMap[rec.id], in: context) }
        for rec in snapshot.taskRecords { restoreTask(rec, existing: taskMap[rec.id], in: context) }

        let saved = context.nebliiSave(operation: "WorkspaceChangeApplier.undo")
        sharedDefaults.syncWidgetSnapshots(in: context, forDay: Date(), calendar: calendar)
        return saved
    }

    static func priorityOrder(_ kind: NebliiWorkspaceOperationKind) -> Int {
        switch kind {
        case .createList: return 0
        case .updateList: return 1
        case .createTask, .updateTask, .moveTask, .addSubtasks, .completeTask, .reopenTask: return 2
        case .mergeTasks, .reorderTasks, .convertToRoutine: return 3
        case .deleteTask, .deleteList: return 4
        }
    }

    static func restoreList(_ rec: NebliiListUndoRecord, existing: TaskList?, in context: ModelContext) {
        let list = existing ?? TaskList(id: rec.id, name: rec.name)
        list.name = rec.name
        list.details = rec.details
        list.emoji = rec.emoji
        list.badgeColorRaw = rec.badgeColorRaw
        list.category = rec.category
        list.sortOrder = rec.sortOrder
        list.isPinned = rec.isPinned
        if existing == nil { context.insert(list) }
    }

    static func restoreTask(_ rec: NebliiTaskUndoRecord, existing: NebliiTask?, in context: ModelContext) {
        let task = existing ?? NebliiTask(id: rec.id, title: rec.title)
        task.title = rec.title
        task.emoji = rec.emoji
        task.badgeColorRaw = rec.badgeColorRaw
        task.durationMinutes = rec.durationMinutes
        task.sectionRaw = rec.sectionRaw
        task.priorityRaw = rec.priorityRaw
        task.listID = rec.listID
        task.categoryName = rec.categoryName
        task.scheduledDate = rec.scheduledDate
        task.startTime = rec.startTime
        task.sortOrder = rec.sortOrder
        task.isCompleted = rec.isCompleted
        task.completedAt = rec.completedAt
        for sub in task.subtasks { context.delete(sub) }
        task.subtasks.removeAll()
        for (idx, item) in rec.subtaskTitles.enumerated() {
            let sub = SubTask(title: item.title, isCompleted: item.isCompleted, sortOrder: idx, parentTask: task)
            context.insert(sub)
            task.subtasks.append(sub)
        }
        if existing == nil { context.insert(task) }
    }
}
