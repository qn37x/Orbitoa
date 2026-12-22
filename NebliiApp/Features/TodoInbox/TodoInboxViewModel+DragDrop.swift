import Foundation
import SwiftData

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
    /// Returns `false` when `draggedID` belongs to a different section so cross-group drops still propagate.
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
        var orderedAll = allTasks.sorted {
            if $0.sortOrder != $1.sortOrder { return $0.sortOrder < $1.sortOrder }
            return $0.createdAt < $1.createdAt
        }
        var replacementIndex = 0
        for index in orderedAll.indices where sectionIDSet.contains(orderedAll[index].id) {
            if replacementIndex < reordered.count {
                orderedAll[index] = reordered[replacementIndex]
                replacementIndex += 1
            }
        }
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

    /// Writes today's task snapshots to App Group defaults and requests a WidgetKit reload.
    func syncWidgetSnapshots(from tasks: [NebliiTask], referenceDate: Date = Date()) {
        let filtered = TodayReshuffleEngine.filterTasks(
            tasks,
            forDay: referenceDate,
            includeAnytime: true,
            calendar: .current
        )
        let sorted = TodayReshuffleEngine.sortTasks(filtered, by: .chronological)
        NebliiSharedDefaults().saveWidgetTasks(sorted.map { WidgetTaskSnapshot(task: $0) })
        NebliiLiveActivityManager().reloadWidgets(at: referenceDate)
    }
}
