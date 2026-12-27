import SwiftUI

/// Renders flat, priority, task-size, or Eisenhower-matrix grouped task lists inside `TodoInboxView`.
struct TodoInboxTaskSectionsView: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @State private var targetedDropKey: String?
    @State private var targetedTaskID: UUID?

    let groupOption: TodoGroupingOption
    let visibleTasks: [LiviiTask]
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
    let onToggleComplete: (LiviiTask) -> Void
    let onEdit: (LiviiTask) -> Void
    let onMoveToList: (LiviiTask, UUID?) -> Void
    let onAssignCategory: (LiviiTask, String?) -> Void
    let onRequestCustomCategory: (LiviiTask) -> Void
    let onStartFocus: (LiviiTask) -> Void
    let onDelete: (LiviiTask) -> Void
    let onDropToPriority: (UUID, TaskPriority) -> Bool
    let onDropToTaskSize: (UUID, TodoTaskSizeBucket) -> Bool
    let onDropToEisenhower: (UUID, TodoEisenhowerQuadrant) -> Bool
    let onReorderTask: (UUID, UUID, [LiviiTask], TodoDropGroupTarget) -> Bool

    var body: some View {
        let activeTasks = visibleTasks.filter { !$0.isCompleted }
        let completedTasks = visibleTasks.filter(\.isCompleted)

        VStack(alignment: .leading, spacing: LiviiSpacing.md) {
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

    private func flatListSection(activeTasks: [LiviiTask]) -> some View {
        VStack(alignment: .leading, spacing: LiviiSpacing.xs) {
            TodoPrioritySectionHeader(
                title: activeListLabel,
                count: activeTasks.count,
                systemImage: nil,
                surfaceColor: LiviiColor.oledElevated,
                inkColor: LiviiColor.primaryInk,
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
                    taskStack(activeTasks, draggable: true, targetGroup: .none)
                }
            }
        }
    }

    private func prioritySections(activeTasks: [LiviiTask]) -> some View {
        VStack(alignment: .leading, spacing: LiviiSpacing.md) {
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
                                taskStack(sectionTasks, draggable: true, targetGroup: .priority(bucket.priority))
                            }
                        }
                    }
                )
            }
        }
    }

    private func taskSizeSections(activeTasks: [LiviiTask]) -> some View {
        VStack(alignment: .leading, spacing: LiviiSpacing.md) {
            ForEach(TodoTaskSizeBucket.allCases) { bucket in
                let sectionKey = "size-\(bucket.id)"
                let sectionTasks = activeTasks.filter {
                    TodoTaskSizeBucket.bucket(for: $0.durationMinutes) == bucket
                }
                let isExpanded = !collapsedSectionKeys.contains(sectionKey)

                dropTargetSection(
                    key: sectionKey,
                    accentColor: LiviiColor.warmCream,
                    onDrop: { taskID in onDropToTaskSize(taskID, bucket) },
                    content: {
                        TodoPrioritySectionHeader(
                            title: bucket.title,
                            count: sectionTasks.count,
                            systemImage: bucket.systemImage,
                            surfaceColor: LiviiColor.oledElevated,
                            inkColor: LiviiColor.primaryInk,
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
                                taskStack(sectionTasks, draggable: true, targetGroup: .taskSize(bucket))
                            }
                        }
                    }
                )
            }
        }
    }

    private func eisenhowerSections(activeTasks: [LiviiTask]) -> some View {
        VStack(alignment: .leading, spacing: LiviiSpacing.md) {
            ForEach(TodoEisenhowerQuadrant.allCases) { quadrant in
                let sectionKey = "eisenhower-\(quadrant.id)"
                let sectionTasks = activeTasks.filter {
                    TodoEisenhowerQuadrant.quadrant(for: $0) == quadrant
                }
                let isExpanded = !collapsedSectionKeys.contains(sectionKey)

                dropTargetSection(
                    key: sectionKey,
                    accentColor: LiviiColor.warmCream,
                    onDrop: { taskID in onDropToEisenhower(taskID, quadrant) },
                    content: {
                        TodoPrioritySectionHeader(
                            title: quadrant.title,
                            count: sectionTasks.count,
                            systemImage: quadrant.systemImage,
                            surfaceColor: LiviiColor.oledElevated,
                            inkColor: LiviiColor.primaryInk,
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
                                taskStack(sectionTasks, draggable: true, targetGroup: .eisenhower(quadrant))
                            }
                        }
                    }
                )
            }
        }
    }

}

private extension TodoInboxTaskSectionsView {
    func completedSection(completedTasks: [LiviiTask]) -> some View {
        VStack(alignment: .leading, spacing: LiviiSpacing.xs) {
            TodoPrioritySectionHeader(
                title: "DONE",
                count: completedTasks.count,
                systemImage: nil,
                surfaceColor: LiviiColor.oledElevated,
                inkColor: LiviiColor.secondaryInk,
                isExpanded: isDoneBucketExpanded,
                onToggle: onToggleDoneBucket,
                onAdd: nil
            )
            if isDoneBucketExpanded {
                taskStack(completedTasks, draggable: false, targetGroup: .none)
            }
        }
    }

    func dropTargetSection<Content: View>(
        key: String,
        accentColor: Color,
        onDrop: @escaping (UUID) -> Bool,
        @ViewBuilder content: () -> Content
    ) -> some View {
        let isTargeted = targetedDropKey == key
        let fill: Color = isTargeted
            ? (reduceTransparency ? LiviiColor.elevatedSurface : accentColor.opacity(0.12))
            : Color.clear
        let border: Color = isTargeted ? accentColor.opacity(0.75) : Color.clear

        return VStack(alignment: .leading, spacing: LiviiSpacing.xs) {
            content()
        }
        .padding(isTargeted ? LiviiSpacing.xs : 0)
        .background(
            fill,
            in: RoundedRectangle(cornerRadius: LiviiRadius.card, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: LiviiRadius.card, style: .continuous)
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
                    LiviiHaptics.selection()
                }
            } else if targetedDropKey == key {
                targetedDropKey = nil
            }
        }
    }

    func taskStack(_ items: [LiviiTask], draggable: Bool, targetGroup: TodoDropGroupTarget) -> some View {
        LazyVStack(spacing: LiviiSpacing.xs) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, task in
                let canReorder = draggable && !task.isCompleted
                let isRowTargeted = targetedTaskID == task.id

                TodoTaskRowCard(
                    task: task,
                    listName: task.listID.flatMap { listNamesByID[$0] },
                    lists: sortedLists,
                    categories: categories,
                    showDuration: showTaskDuration,
                    isDraggable: canReorder,
                    accessibilityMoveActions: canReorder
                        ? moveActions(for: task, at: index, in: items, targetGroup: targetGroup)
                        : [],
                    onToggleComplete: { onToggleComplete(task) },
                    onEdit: { onEdit(task) },
                    onMoveToList: { onMoveToList(task, $0) },
                    onAssignCategory: { onAssignCategory(task, $0) },
                    onRequestCustomCategory: { onRequestCustomCategory(task) },
                    onStartFocus: { onStartFocus(task) },
                    onDelete: { onDelete(task) }
                )
                .overlay(alignment: .top) {
                    if isRowTargeted {
                        Capsule()
                            .fill(LiviiColor.warmCream)
                            .frame(height: 2.5)
                            .padding(.horizontal, LiviiSpacing.sm)
                            .offset(y: -3)
                    }
                }
                .dropDestination(for: String.self) { droppedItems, _ in
                    guard canReorder,
                          let rawID = droppedItems.first,
                          let draggedID = UUID(uuidString: rawID) else {
                        return false
                    }
                    targetedTaskID = nil
                    return onReorderTask(draggedID, task.id, items, targetGroup)
                } isTargeted: { targeted in
                    guard canReorder else { return }
                    if targeted {
                        if targetedTaskID != task.id {
                            targetedTaskID = task.id
                            LiviiHaptics.selection()
                        }
                    } else if targetedTaskID == task.id {
                        targetedTaskID = nil
                    }
                }
            }
        }
    }

    func moveActions(
        for task: LiviiTask,
        at index: Int,
        in items: [LiviiTask],
        targetGroup: TodoDropGroupTarget
    ) -> [TodoTaskMoveAction] {
        var actions: [TodoTaskMoveAction] = []
        if index > 0 {
            let previousID = items[index - 1].id
            actions.append(
                TodoTaskMoveAction(id: "reorder-up-\(task.id.uuidString)", label: "Move up") {
                    _ = onReorderTask(task.id, previousID, items, targetGroup)
                }
            )
        }
        if index + 1 < items.count {
            let nextID = items[index + 1].id
            actions.append(
                TodoTaskMoveAction(id: "reorder-down-\(task.id.uuidString)", label: "Move down") {
                    _ = onReorderTask(task.id, nextID, items, targetGroup)
                }
            )
        }
        actions.append(contentsOf: groupMoveActions(for: task))
        return actions
    }

    func groupMoveActions(for task: LiviiTask) -> [TodoTaskMoveAction] {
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
