import SwiftUI

/// Renders priority-grouped or flat task lists inside `TodoInboxView`.
struct TodoInboxTaskSectionsView: View {
    let groupOption: TodoGroupOption
    let visibleTasks: [OrbitoaTask]
    let sortedLists: [TaskList]
    let categories: [String]
    let listNamesByID: [UUID: String]
    let activeListLabel: String
    let collapsedPriorities: Set<TaskPriority>
    let isTodoBucketExpanded: Bool
    let onTogglePriority: (TaskPriority) -> Void
    let onToggleTodoBucket: () -> Void
    let onQuickAdd: (TaskPriority) -> Void
    let onToggleComplete: (OrbitoaTask) -> Void
    let onEdit: (OrbitoaTask) -> Void
    let onMoveToList: (OrbitoaTask, UUID?) -> Void
    let onAssignCategory: (OrbitoaTask, String?) -> Void
    let onRequestCustomCategory: (OrbitoaTask) -> Void
    let onStartFocus: (OrbitoaTask) -> Void
    let onDelete: (OrbitoaTask) -> Void

    var body: some View {
        if groupOption == .priority {
            prioritySections
        } else {
            flatListSection
        }
    }

    private var prioritySections: some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.md) {
            ForEach(TodoPriorityBucketDescriptor.all) { bucket in
                let sectionTasks = visibleTasks.filter { $0.priority == bucket.priority }
                let isExpanded = !collapsedPriorities.contains(bucket.priority)
                VStack(alignment: .leading, spacing: OrbitoaSpacing.xs) {
                    TodoPrioritySectionHeader(
                        title: bucket.title,
                        count: sectionTasks.count,
                        systemImage: bucket.icon,
                        surfaceColor: bucket.surface,
                        inkColor: bucket.ink,
                        isExpanded: isExpanded,
                        onToggle: { onTogglePriority(bucket.priority) },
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

            VStack(alignment: .leading, spacing: OrbitoaSpacing.xs) {
                TodoPrioritySectionHeader(
                    title: activeListLabel,
                    count: nil,
                    systemImage: nil,
                    surfaceColor: OrbitoaColor.oledElevated,
                    inkColor: OrbitoaColor.primaryInk,
                    isExpanded: isTodoBucketExpanded,
                    onToggle: onToggleTodoBucket,
                    onAdd: nil
                )
                if isTodoBucketExpanded {
                    TodoDashedPlaceholderRow(placeholder: "Add it to your list") {
                        onQuickAdd(.medium)
                    }
                }
            }
        }
    }

    private var flatListSection: some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.xs) {
            TodoPrioritySectionHeader(
                title: activeListLabel,
                count: visibleTasks.count,
                systemImage: nil,
                surfaceColor: OrbitoaColor.oledElevated,
                inkColor: OrbitoaColor.primaryInk,
                isExpanded: isTodoBucketExpanded,
                onToggle: onToggleTodoBucket,
                onAdd: { onQuickAdd(.medium) }
            )
            if isTodoBucketExpanded {
                if visibleTasks.isEmpty {
                    TodoDashedPlaceholderRow(placeholder: "Add it to your list") {
                        onQuickAdd(.medium)
                    }
                } else {
                    taskStack(visibleTasks)
                }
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
