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
