import Foundation
import SwiftData

/// Target grouping bucket when dropping a dragged task onto another task row in To-Do.
public enum TodoDropGroupTarget: Equatable, Sendable {
    case none
    case priority(TaskPriority)
    case taskSize(TodoTaskSizeBucket)
    case eisenhower(TodoEisenhowerQuadrant)
}

/// Groups the drag-and-drop source, target, section items, and target group for `moveAndReorderTask`.
public struct TodoMoveReorderRequest {
    public let draggedID: UUID
    public let targetID: UUID
    public let sectionTasks: [NebliiTask]
    public let targetGroup: TodoDropGroupTarget

    public init(
        draggedID: UUID,
        targetID: UUID,
        sectionTasks: [NebliiTask],
        targetGroup: TodoDropGroupTarget
    ) {
        self.draggedID = draggedID
        self.targetID = targetID
        self.sectionTasks = sectionTasks
        self.targetGroup = targetGroup
    }
}

public extension TodoInboxViewModel {
    /// Resolves `id` inside `tasks`, updates priority if needed, and persists.
    @discardableResult
    func dropTask(
        id: UUID,
        in tasks: [NebliiTask],
        toPriority priority: TaskPriority,
        in context: ModelContext
    ) -> Bool {
        guard let task = tasks.first(where: { $0.id == id }) else {
            return false
        }
        return moveTask(task, toPriority: priority, in: context)
    }

    /// Resolves `id` inside `tasks`, updates duration bucket if needed, and persists.
    @discardableResult
    func dropTask(
        id: UUID,
        in tasks: [NebliiTask],
        toSizeBucket bucket: TodoTaskSizeBucket,
        in context: ModelContext
    ) -> Bool {
        guard let task = tasks.first(where: { $0.id == id }) else {
            return false
        }
        return moveTask(task, toSizeBucket: bucket, in: context)
    }

    /// Resolves `id` inside `tasks`, updates Eisenhower quadrant if needed, and persists.
    @discardableResult
    func dropTask(
        id: UUID,
        in tasks: [NebliiTask],
        toEisenhowerQuadrant quadrant: TodoEisenhowerQuadrant,
        referenceDate: Date = Date(),
        calendar: Calendar = .current,
        in context: ModelContext
    ) -> Bool {
        guard let task = tasks.first(where: { $0.id == id }) else {
            return false
        }
        return moveTask(
            task,
            toEisenhowerQuadrant: quadrant,
            referenceDate: referenceDate,
            calendar: calendar,
            in: context
        )
    }

    /// Reorders `draggedID` vertically onto `targetID` inside `sectionTasks` and persists `sortOrder`.
    /// Returns `false` when `draggedID` belongs to a different section.
    @discardableResult
    func reorderTask(
        draggedID: UUID,
        onto targetID: UUID,
        within sectionTasks: [NebliiTask],
        allTasks: [NebliiTask],
        in context: ModelContext
    ) -> Bool {
        guard draggedID != targetID,
              let fromIndex = sectionTasks.firstIndex(where: { $0.id == draggedID }),
              let toIndex = sectionTasks.firstIndex(where: { $0.id == targetID }) else {
            return false
        }
        var reordered = sectionTasks
        let moved = reordered.remove(at: fromIndex)
        reordered.insert(moved, at: toIndex)

        let sectionIDSet = Set(sectionTasks.map(\.id))
        var orderedAll = sortedByManualOrder(allTasks)
        var replacementIndex = 0
        for index in orderedAll.indices where sectionIDSet.contains(orderedAll[index].id) {
            if replacementIndex < reordered.count {
                orderedAll[index] = reordered[replacementIndex]
                replacementIndex += 1
            }
        }
        return persistSortOrder(orderedAll, in: context)
    }

    /// Handles dropping `draggedID` onto `targetID` both within the same group AND across different groups.
    /// When moving from another group (e.g., Medium -> High), updates the task's group attribute and places
    /// it directly at `targetID`'s vertical position in one atomic save.
    @discardableResult
    func moveAndReorderTask(
        _ request: TodoMoveReorderRequest,
        allTasks: [NebliiTask],
        referenceDate: Date = Date(),
        calendar: Calendar = .current,
        in context: ModelContext
    ) -> Bool {
        guard request.draggedID != request.targetID else { return false }

        if request.sectionTasks.contains(where: { $0.id == request.draggedID }) {
            return reorderTask(
                draggedID: request.draggedID,
                onto: request.targetID,
                within: request.sectionTasks,
                allTasks: allTasks,
                in: context
            )
        }

        guard let draggedTask = allTasks.first(where: { $0.id == request.draggedID }),
              request.sectionTasks.contains(where: { $0.id == request.targetID }) else {
            return false
        }

        let didChangeGroup = applyGroupTarget(
            request.targetGroup,
            to: draggedTask,
            referenceDate: referenceDate,
            calendar: calendar
        )
        guard didChangeGroup else { return false }

        var orderedAll = sortedByManualOrder(allTasks)
        if let fromAllIndex = orderedAll.firstIndex(where: { $0.id == request.draggedID }) {
            let moved = orderedAll.remove(at: fromAllIndex)
            if let toAllIndex = orderedAll.firstIndex(where: { $0.id == request.targetID }) {
                orderedAll.insert(moved, at: toAllIndex)
            } else {
                orderedAll.append(moved)
            }
        }
        return persistSortOrder(orderedAll, in: context)
    }

    /// Writes today's task snapshots to App Group defaults and requests a WidgetKit reload.
    func syncWidgetSnapshots(from tasks: [NebliiTask], referenceDate: Date = Date()) {
        NebliiSharedDefaults().syncWidgetSnapshots(from: tasks, forDay: referenceDate)
        NebliiLiveActivityManager().reloadWidgets(at: referenceDate)
    }

    private func applyGroupTarget(
        _ targetGroup: TodoDropGroupTarget,
        to task: NebliiTask,
        referenceDate: Date,
        calendar: Calendar
    ) -> Bool {
        switch targetGroup {
        case .none:
            return false
        case .priority(let priority):
            return TodoOrganizationEngine.applyPriorityDrop(task, to: priority)
        case .taskSize(let bucket):
            return TodoOrganizationEngine.applyTaskSizeDrop(task, to: bucket)
        case .eisenhower(let quadrant):
            return TodoOrganizationEngine.applyEisenhowerDrop(
                task,
                to: quadrant,
                referenceDate: referenceDate,
                calendar: calendar
            )
        }
    }

    private func sortedByManualOrder(_ tasks: [NebliiTask]) -> [NebliiTask] {
        tasks.sorted {
            if $0.sortOrder != $1.sortOrder { return $0.sortOrder < $1.sortOrder }
            return $0.createdAt < $1.createdAt
        }
    }

    private func persistSortOrder(_ orderedAll: [NebliiTask], in context: ModelContext) -> Bool {
        for (index, task) in orderedAll.enumerated() {
            task.sortOrder = index
        }
        do {
            try context.save()
            return true
        } catch {
            return false
        }
    }
}
