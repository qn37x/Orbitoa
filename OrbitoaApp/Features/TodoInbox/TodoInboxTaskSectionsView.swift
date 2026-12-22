import SwiftUI

/// Renders flat, priority, task-size, or Eisenhower-matrix grouped task lists inside `TodoInboxView`.
struct TodoInboxTaskSectionsView: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @State private var targetedDropKey: String?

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
    let onDropToPriority: (UUID, TaskPriority) -> Bool
    let onDropToTaskSize: (UUID, TodoTaskSizeBucket) -> Bool
    let onDropToEisenhower: (UUID, TodoEisenhowerQuadrant) -> Bool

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
                    taskStack(activeTasks, draggable: false)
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

                dropTargetSection(
                    key: sectionKey,
                    accentColor: bucket.ink,
                    onDrop: { taskID in onDropToPriority(taskID, bucket.priority) },
                    content: {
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
                                taskStack(sectionTasks, draggable: true)
                            }
                        }
                    }
                )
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

                dropTargetSection(
                    key: sectionKey,
                    accentColor: OrbitoaColor.warmCream,
                    onDrop: { taskID in onDropToTaskSize(taskID, bucket) },
                    content: {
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
                        if isExpanded {
                            if sectionTasks.isEmpty {
                                TodoDashedPlaceholderRow(placeholder: bucket.emptyPlaceholder) {
                                    onQuickAdd(.medium)
                                }
                            } else {
                                taskStack(sectionTasks, draggable: true)
                            }
                        }
                    }
                )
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

                dropTargetSection(
                    key: sectionKey,
                    accentColor: OrbitoaColor.warmCream,
                    onDrop: { taskID in onDropToEisenhower(taskID, quadrant) },
                    content: {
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
                        if isExpanded {
                            if sectionTasks.isEmpty {
                                TodoDashedPlaceholderRow(placeholder: quadrant.emptyPlaceholder) {
                                    onQuickAdd(quadrant == .doFirst ? .high : .medium)
                                }
                            } else {
                                taskStack(sectionTasks, draggable: true)
                            }
                        }
                    }
                )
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
                taskStack(completedTasks, draggable: false)
            }
        }
    }

    private func dropTargetSection<Content: View>(
        key: String,
        accentColor: Color,
        onDrop: @escaping (UUID) -> Bool,
        @ViewBuilder content: () -> Content
    ) -> some View {
        let isTargeted = targetedDropKey == key
        let fill: Color = isTargeted
            ? (reduceTransparency ? OrbitoaColor.elevatedSurface : accentColor.opacity(0.12))
            : Color.clear
        let border: Color = isTargeted ? accentColor.opacity(0.75) : Color.clear

        return VStack(alignment: .leading, spacing: OrbitoaSpacing.xs) {
            content()
        }
        .padding(isTargeted ? OrbitoaSpacing.xs : 0)
        .background(
            fill,
            in: RoundedRectangle(cornerRadius: OrbitoaRadius.card, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: OrbitoaRadius.card, style: .continuous)
                .strokeBorder(border, lineWidth: isTargeted ? 1.5 : 0)
        )
        .dropDestination(for: String.self) { items, _ in
            guard let rawID = items.first, let taskID = UUID(uuidString: rawID) else {
                return false
            }
            return onDrop(taskID)
        } isTargeted: { targeted in
            if targeted {
                if targetedDropKey != key {
                    targetedDropKey = key
                    OrbitoaHaptics.selection()
                }
            } else if targetedDropKey == key {
                targetedDropKey = nil
            }
        }
    }

    private func taskStack(_ items: [OrbitoaTask], draggable: Bool) -> some View {
        LazyVStack(spacing: OrbitoaSpacing.xs) {
            ForEach(items) { task in
                TodoTaskRowCard(
                    task: task,
                    listName: task.listID.flatMap { listNamesByID[$0] },
                    lists: sortedLists,
                    categories: categories,
                    showDuration: showTaskDuration,
                    isDraggable: draggable && !task.isCompleted,
                    accessibilityMoveActions: draggable ? moveActions(for: task) : [],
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

    private func moveActions(for task: OrbitoaTask) -> [TodoTaskMoveAction] {
        switch groupOption {
        case .none:
            return []
        case .priority:
            return TaskPriority.allCases
                .filter { $0 != task.priority }
                .map { target in
                    TodoTaskMoveAction(
                        id: "move-priority-\(target.rawValue)",
                        label: "Move to \(target.displayName) priority"
                    ) {
                        _ = onDropToPriority(task.id, target)
                    }
                }
        case .taskSize:
            let current = TodoTaskSizeBucket.bucket(for: task)
            return TodoTaskSizeBucket.allCases
                .filter { $0 != current }
                .map { bucket in
                    TodoTaskMoveAction(
                        id: "move-size-\(bucket.id)",
                        label: "Move to \(bucket.title)"
                    ) {
                        _ = onDropToTaskSize(task.id, bucket)
                    }
                }
        case .eisenhowerMatrix:
            let current = TodoEisenhowerQuadrant.quadrant(for: task)
            return TodoEisenhowerQuadrant.allCases
                .filter { $0 != current }
                .map { quadrant in
                    TodoTaskMoveAction(
                        id: "move-eisenhower-\(quadrant.id)",
                        label: "Move to \(quadrant.title)"
                    ) {
                        _ = onDropToEisenhower(task.id, quadrant)
                    }
                }
        }
    }
}
