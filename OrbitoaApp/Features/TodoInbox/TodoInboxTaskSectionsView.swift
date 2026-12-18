import SwiftUI

/// Renders flat, priority, task-size, or Eisenhower-matrix grouped task lists inside `TodoInboxView`.
struct TodoInboxTaskSectionsView: View {
    let groupOption: TodoGroupingOption
    let visibleTasks: [OrbitoaTask]
    let sortedLists: [TaskList]
    let categories: [String]
    let listNamesByID: [UUID: String]
    let activeListLabel: String
    let showTaskDuration: Bool
    let collapsedSectionKeys: Set<String>
    let isTodoBucketExpanded: Bool
    let isDoneBucketExpanded: Bool
    let onToggleSection: (String) -> Void
    let onToggleTodoBucket: () -> Void
    let onToggleDoneBucket: () -> Void
    let onQuickAdd: (TaskPriority) -> Void
    let onToggleComplete: (OrbitoaTask) -> Void
    let onEdit: (OrbitoaTask) -> Void
    let onMoveToList: (OrbitoaTask, UUID?) -> Void
    let onAssignCategory: (OrbitoaTask, String?) -> Void
    let onRequestCustomCategory: (OrbitoaTask) -> Void
    let onStartFocus: (OrbitoaTask) -> Void
    let onDelete: (OrbitoaTask) -> Void

    var body: some View {
        let activeTasks = visibleTasks.filter { !$0.isCompleted }
        let completedTasks = visibleTasks.filter(\.isCompleted)

        VStack(alignment: .leading, spacing: OrbitoaSpacing.md) {
            switch groupOption {
            case .none:
                flatListSection(activeTasks: activeTasks)
            case .priority:
                prioritySections(activeTasks: activeTasks)
            case .taskSize:
                taskSizeSections(activeTasks: activeTasks)
            case .eisenhowerMatrix:
                eisenhowerSections(activeTasks: activeTasks)
            }

            if !completedTasks.isEmpty {
                completedSection(completedTasks: completedTasks)
            }
        }
    }

    private func flatListSection(activeTasks: [OrbitoaTask]) -> some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.xs) {
            TodoPrioritySectionHeader(
                title: activeListLabel,
                count: activeTasks.count,
                systemImage: nil,
                surfaceColor: OrbitoaColor.oledElevated,
                inkColor: OrbitoaColor.primaryInk,
                isExpanded: isTodoBucketExpanded,
                onToggle: onToggleTodoBucket,
                onAdd: { onQuickAdd(.medium) }
            )
            if isTodoBucketExpanded {
                if activeTasks.isEmpty {
                    TodoDashedPlaceholderRow(placeholder: "Add it to your list") {
                        onQuickAdd(.medium)
                    }
                } else {
                    taskStack(activeTasks)
                }
            }
        }
    }

    private func prioritySections(activeTasks: [OrbitoaTask]) -> some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.md) {
            ForEach(TodoPriorityBucketDescriptor.all) { bucket in
                let sectionKey = "priority-\(bucket.id.rawValue)"
                let sectionTasks = activeTasks.filter { $0.priority == bucket.priority }
                let isExpanded = !collapsedSectionKeys.contains(sectionKey)
                VStack(alignment: .leading, spacing: OrbitoaSpacing.xs) {
                    TodoPrioritySectionHeader(
                        title: bucket.title,
                        count: sectionTasks.count,
                        systemImage: bucket.icon,
                        surfaceColor: bucket.surface,
                        inkColor: bucket.ink,
                        isExpanded: isExpanded,
                        onToggle: { onToggleSection(sectionKey) },
                        onAdd: { onQuickAdd(bucket.priority) }
                    )
                    if isExpanded {
                        if sectionTasks.isEmpty {
                            TodoDashedPlaceholderRow(placeholder: bucket.placeholder) {
                                onQuickAdd(bucket.priority)
                            }
                        } else {
                            taskStack(sectionTasks)
                        }
                    }
                }
            }
        }
    }

    private func taskSizeSections(activeTasks: [OrbitoaTask]) -> some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.md) {
            ForEach(TodoTaskSizeBucket.allCases) { bucket in
                let sectionKey = "size-\(bucket.id)"
                let sectionTasks = activeTasks.filter {
                    TodoTaskSizeBucket.bucket(for: $0.durationMinutes) == bucket
                }
                let isExpanded = !collapsedSectionKeys.contains(sectionKey)
                VStack(alignment: .leading, spacing: OrbitoaSpacing.xs) {
                    TodoPrioritySectionHeader(
                        title: bucket.title,
                        count: sectionTasks.count,
                        systemImage: bucket.systemImage,
                        surfaceColor: OrbitoaColor.oledElevated,
                        inkColor: OrbitoaColor.primaryInk,
                        isExpanded: isExpanded,
                        onToggle: { onToggleSection(sectionKey) },
                        onAdd: { onQuickAdd(.medium) }
                    )
                    if isExpanded, !sectionTasks.isEmpty {
                        taskStack(sectionTasks)
                    }
                }
            }
        }
    }

    private func eisenhowerSections(activeTasks: [OrbitoaTask]) -> some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.md) {
            ForEach(TodoEisenhowerQuadrant.allCases) { quadrant in
                let sectionKey = "eisenhower-\(quadrant.id)"
                let sectionTasks = activeTasks.filter {
                    TodoEisenhowerQuadrant.quadrant(for: $0) == quadrant
                }
                let isExpanded = !collapsedSectionKeys.contains(sectionKey)
                VStack(alignment: .leading, spacing: OrbitoaSpacing.xs) {
                    TodoPrioritySectionHeader(
                        title: quadrant.title,
                        count: sectionTasks.count,
                        systemImage: quadrant.systemImage,
                        surfaceColor: OrbitoaColor.oledElevated,
                        inkColor: OrbitoaColor.primaryInk,
                        isExpanded: isExpanded,
                        onToggle: { onToggleSection(sectionKey) },
                        onAdd: { onQuickAdd(quadrant == .doFirst ? .high : .medium) }
                    )
                    if isExpanded, !sectionTasks.isEmpty {
                        taskStack(sectionTasks)
                    }
                }
            }
        }
    }

    private func completedSection(completedTasks: [OrbitoaTask]) -> some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.xs) {
            TodoPrioritySectionHeader(
                title: "DONE",
                count: completedTasks.count,
                systemImage: nil,
                surfaceColor: OrbitoaColor.oledElevated,
                inkColor: OrbitoaColor.secondaryInk,
                isExpanded: isDoneBucketExpanded,
                onToggle: onToggleDoneBucket,
                onAdd: nil
            )
            if isDoneBucketExpanded {
                taskStack(completedTasks)
            }
        }
    }

    private func taskStack(_ items: [OrbitoaTask]) -> some View {
        LazyVStack(spacing: OrbitoaSpacing.xs) {
            ForEach(items) { task in
                TodoTaskRowCard(
                    task: task,
                    listName: task.listID.flatMap { listNamesByID[$0] },
                    lists: sortedLists,
                    categories: categories,
                    showDuration: showTaskDuration,
                    onToggleComplete: { onToggleComplete(task) },
                    onEdit: { onEdit(task) },
                    onMoveToList: { onMoveToList(task, $0) },
                    onAssignCategory: { onAssignCategory(task, $0) },
                    onRequestCustomCategory: { onRequestCustomCategory(task) },
                    onStartFocus: { onStartFocus(task) },
                    onDelete: { onDelete(task) }
                )
            }
        }
    }
}
