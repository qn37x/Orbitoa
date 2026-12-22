import Foundation

public extension TodoOrganizationEngine {
    /// Updates `task.priority` when dropped into a different priority bucket.
    /// Returns `true` if the task was modified, or `false` when dropped in its current group.
    @discardableResult
    static func applyPriorityDrop(_ task: OrbitoaTask, to targetPriority: TaskPriority) -> Bool {
        guard task.priority != targetPriority else {
            return false
        }
        task.priority = targetPriority
        return true
    }

    /// Updates `task.durationMinutes` to the canonical duration of `targetBucket`.
    /// Returns `true` if the task moved to a different size bucket, or `false` if already in `targetBucket`.
    @discardableResult
    static func applyTaskSizeDrop(_ task: OrbitoaTask, to targetBucket: TodoTaskSizeBucket) -> Bool {
        guard TodoTaskSizeBucket.bucket(for: task) != targetBucket else {
            return false
        }
        task.durationMinutes = targetBucket.defaultDurationMinutes
        return true
    }

    /// Deterministically reclassifies `task` into `targetQuadrant`, guaranteeing
    /// `TodoEisenhowerQuadrant.quadrant(for: task) == targetQuadrant`.
    @discardableResult
    static func applyEisenhowerDrop(
        _ task: OrbitoaTask,
        to targetQuadrant: TodoEisenhowerQuadrant,
        referenceDate: Date = Date(),
        calendar: Calendar = .current
    ) -> Bool {
        guard TodoEisenhowerQuadrant.quadrant(for: task) != targetQuadrant else {
            return false
        }
        switch targetQuadrant {
        case .doFirst:
            task.priority = .high
            if task.scheduledDate == nil && task.startTime == nil {
                task.scheduledDate = calendar.startOfDay(for: referenceDate)
            }
        case .schedule:
            task.priority = .high
            task.scheduledDate = nil
            task.startTime = nil
        case .delegate:
            task.priority = .medium
            task.scheduledDate = nil
            task.startTime = nil
        case .eliminate:
            task.priority = .low
        }
        return true
    }
}
