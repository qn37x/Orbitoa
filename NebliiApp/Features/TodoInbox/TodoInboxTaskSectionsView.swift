import SwiftUI

/// Renders flat, priority, task-size, or Eisenhower-matrix grouped task lists inside `TodoInboxView`.
struct TodoInboxTaskSectionsView: View {
    let groupOption: TodoGroupingOption
    let visibleTasks: [NebliiTask]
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
    let onToggleComplete: (NebliiTask) -> Void
    let onEdit: (NebliiTask) -> Void
    let onMoveToList: (NebliiTask, UUID?) -> Void
    let onAssignCategory: (NebliiTask, String?) -> Void
    let onRequestCustomCategory: (NebliiTask) -> Void
    let onStartFocus: (NebliiTask) -> Void
    let onDelete: (NebliiTask) -> Void

    var body: some View {
        let activeTasks = visibleTasks.filter { !$0.isCompleted }
        let completedTasks = visibleTasks.filter(\.isCompleted)

        VStack(alignment: .leading, spacing: NebliiSpacing.md) {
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

    private func flatListSection(activeTasks: [NebliiTask]) -> some View {
        VStack(alignment: .leading, spacing: NebliiSpacing.xs) {
            TodoPrioritySectionHeader(
                title: activeListLabel,
                count: activeTasks.count,
                systemImage: nil,
                surfaceColor: NebliiColor.oledElevated,
                inkColor: NebliiColor.primaryInk,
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

    private func prioritySections(activeTasks: [NebliiTask]) -> some View {
        VStack(alignment: .leading, spacing: NebliiSpacing.md) {
            ForEach(TodoPriorityBucketDescriptor.all) { bucket in
                let sectionKey = "priority-\(bucket.id.rawValue)"
                let sectionTasks = activeTasks.filter { $0.priority == bucket.priority }
                let isExpanded = !collapsedSectionKeys.contains(sectionKey)
                VStack(alignment: .leading, spacing: NebliiSpacing.xs) {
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

    private func taskSizeSections(activeTasks: [NebliiTask]) -> some View {
        VStack(alignment: .leading, spacing: NebliiSpacing.md) {
            ForEach(TodoTaskSizeBucket.allCases) { bucket in
                let sectionKey = "size-\(bucket.id)"
                let sectionTasks = activeTasks.filter {
                    TodoTaskSizeBucket.bucket(for: $0.durationMinutes) == bucket
                }
                let isExpanded = !collapsedSectionKeys.contains(sectionKey)
                VStack(alignment: .leading, spacing: NebliiSpacing.xs) {
                    TodoPrioritySectionHeader(
                        title: bucket.title,
                        count: sectionTasks.count,
                        systemImage: bucket.systemImage,
                        surfaceColor: NebliiColor.oledElevated,
                        inkColor: NebliiColor.primaryInk,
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

    private func eisenhowerSections(activeTasks: [NebliiTask]) -> some View {
        VStack(alignment: .leading, spacing: NebliiSpacing.md) {
            ForEach(TodoEisenhowerQuadrant.allCases) { quadrant in
                let sectionKey = "eisenhower-\(quadrant.id)"
                let sectionTasks = activeTasks.filter {
                    TodoEisenhowerQuadrant.quadrant(for: $0) == quadrant
                }
                let isExpanded = !collapsedSectionKeys.contains(sectionKey)
                VStack(alignment: .leading, spacing: NebliiSpacing.xs) {
                    TodoPrioritySectionHeader(
                        title: quadrant.title,
                        count: sectionTasks.count,
                        systemImage: quadrant.systemImage,
                        surfaceColor: NebliiColor.oledElevated,
                        inkColor: NebliiColor.primaryInk,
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

    private func completedSection(completedTasks: [NebliiTask]) -> some View {
        VStack(alignment: .leading, spacing: NebliiSpacing.xs) {
            TodoPrioritySectionHeader(
                title: "DONE",
                count: completedTasks.count,
                systemImage: nil,
                surfaceColor: NebliiColor.oledElevated,
                inkColor: NebliiColor.secondaryInk,
                isExpanded: isDoneBucketExpanded,
                onToggle: onToggleDoneBucket,
                onAdd: nil
            )
            if isDoneBucketExpanded {
                taskStack(completedTasks)
            }
        }
    }

    private func taskStack(_ items: [NebliiTask]) -> some View {
        LazyVStack(spacing: NebliiSpacing.xs) {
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
