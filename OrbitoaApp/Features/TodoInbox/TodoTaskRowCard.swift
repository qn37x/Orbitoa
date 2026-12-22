import SwiftUI

/// Accessible group-reassignment action exposed as a VoiceOver custom action on `TodoTaskRowCard`.
public struct TodoTaskMoveAction: Identifiable {
    public let id: String
    public let label: String
    public let action: () -> Void

    public init(id: String, label: String, action: @escaping () -> Void) {
        self.id = id
        self.label = label
        self.action = action
    }
}

/// Visual OLED card representing an `OrbitoaTask` in the To-Do inbox with optional duration visibility.
public struct TodoTaskRowCard: View {
    private let task: OrbitoaTask
    private let listName: String?
    private let lists: [TaskList]
    private let categories: [String]
    private let showDuration: Bool
    private let isDraggable: Bool
    private let accessibilityMoveActions: [TodoTaskMoveAction]
    private let onToggleComplete: () -> Void
    private let onEdit: () -> Void
    private let onMoveToList: (UUID?) -> Void
    private let onAssignCategory: (String?) -> Void
    private let onRequestCustomCategory: () -> Void
    private let onStartFocus: () -> Void
    private let onDelete: () -> Void

    public init(
        task: OrbitoaTask,
        listName: String?,
        lists: [TaskList],
        categories: [String],
        showDuration: Bool = true,
        isDraggable: Bool = false,
        accessibilityMoveActions: [TodoTaskMoveAction] = [],
        onToggleComplete: @escaping () -> Void,
        onEdit: @escaping () -> Void,
        onMoveToList: @escaping (UUID?) -> Void,
        onAssignCategory: @escaping (String?) -> Void,
        onRequestCustomCategory: @escaping () -> Void,
        onStartFocus: @escaping () -> Void,
        onDelete: @escaping () -> Void
    ) {
        self.task = task
        self.listName = listName
        self.lists = lists
        self.categories = categories
        self.showDuration = showDuration
        self.isDraggable = isDraggable
        self.accessibilityMoveActions = accessibilityMoveActions
        self.onToggleComplete = onToggleComplete
        self.onEdit = onEdit
        self.onMoveToList = onMoveToList
        self.onAssignCategory = onAssignCategory
        self.onRequestCustomCategory = onRequestCustomCategory
        self.onStartFocus = onStartFocus
        self.onDelete = onDelete
    }

    public var body: some View {
        HStack(alignment: .center, spacing: OrbitoaSpacing.sm) {
            Button(action: onEdit) {
                HStack(alignment: .center, spacing: OrbitoaSpacing.sm) {
                    OrbitoaIconBadge(icon: task.emoji, color: task.badgeColor, size: 40)

                    VStack(alignment: .leading, spacing: OrbitoaSpacing.xxs) {
                        Text(task.title)
                            .font(OrbitoaTypography.cardTitle)
                            .foregroundStyle(task.isCompleted ? OrbitoaColor.secondaryInk : OrbitoaColor.primaryInk)
                            .strikethrough(task.isCompleted)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)

                        metadataRow
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(taskAccessibilityLabel)
            .accessibilityHint("Double tap to edit to-do details")

            completionCheckbox
        }
        .padding(.horizontal, OrbitoaSpacing.md)
        .padding(.vertical, OrbitoaSpacing.sm)
        .orbitoaCardStyle(cornerRadius: OrbitoaRadius.card)
        .opacity(task.isCompleted ? 0.62 : 1.0)
        .contextMenu {
            quickActionButtons
        }
        .modifier(
            TodoDraggableRowModifier(
                payload: isDraggable ? task.id.uuidString : nil,
                title: task.title,
                emoji: task.emoji
            )
        )
        .modifier(TodoAccessibilityMoveActionsModifier(actions: accessibilityMoveActions))
    }
}

private struct TodoDraggableRowModifier: ViewModifier {
    let payload: String?
    let title: String
    let emoji: String

    func body(content: Content) -> some View {
        if let payload {
            content.draggable(payload) {
                HStack(spacing: OrbitoaSpacing.xs) {
                    Text(emoji)
                        .font(.system(size: 16))
                    Text(title)
                        .font(OrbitoaTypography.cardTitle)
                        .foregroundStyle(OrbitoaColor.primaryInk)
                        .lineLimit(1)
                }
                .padding(.horizontal, OrbitoaSpacing.md)
                .padding(.vertical, OrbitoaSpacing.sm)
                .orbitoaCardStyle(cornerRadius: OrbitoaRadius.card)
                .onAppear {
                    OrbitoaHaptics.lightImpact()
                }
            }
        } else {
            content
        }
    }
}

private struct TodoAccessibilityMoveActionsModifier: ViewModifier {
    let actions: [TodoTaskMoveAction]

    func body(content: Content) -> some View {
        actions.reduce(AnyView(content)) { view, moveAction in
            AnyView(
                view.accessibilityAction(named: Text(moveAction.label), moveAction.action)
            )
        }
    }
}

private extension TodoTaskRowCard {
    var completionCheckbox: some View {
        Button(action: onToggleComplete) {
            ZStack {
                Circle()
                    .fill(task.isCompleted ? OrbitoaColor.warmCream : Color.clear)
                    .frame(width: 26, height: 26)
                    .overlay {
                        if !task.isCompleted {
                            Circle()
                                .strokeBorder(OrbitoaColor.primaryInk.opacity(0.85), lineWidth: 1.75)
                        }
                    }

                if task.isCompleted {
                    Image(systemName: "checkmark")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(OrbitoaColor.invertedInk)
                }
            }
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(task.isCompleted ? "Mark \(task.title) incomplete" : "Complete \(task.title)")
    }

    var taskAccessibilityLabel: String {
        var parts = [task.title]
        if showDuration {
            parts.append(task.formattedDuration)
        }
        parts.append("\(task.priority.displayName) priority")
        if let listName {
            parts.append("in \(listName)")
        }
        if let category = TodoOrganizationEngine.normalizedNonEmpty(task.categoryName) {
            parts.append("category \(category)")
        }
        if task.isCompleted {
            parts.append("completed")
        }
        return parts.joined(separator: ", ")
    }

    var extraMetadataItems: [(icon: String, text: String)] {
        var items: [(String, String)] = []
        if let listName {
            items.append(("folder", listName))
        }
        if let category = TodoOrganizationEngine.normalizedNonEmpty(task.categoryName) {
            items.append(("tag", category))
        }
        if !task.subtasks.isEmpty {
            items.append(("checklist", "\(task.completedSubtaskCount)/\(task.subtasks.count)"))
        }
        return items
    }

    @ViewBuilder
    var metadataRow: some View {
        let extras = extraMetadataItems
        if extras.isEmpty {
            if showDuration {
                Text(task.formattedDuration)
                    .font(OrbitoaTypography.cardSubtitle)
                    .foregroundStyle(OrbitoaColor.secondaryInk)
                    .lineLimit(1)
            }
        } else {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 6) {
                    if showDuration {
                        durationLabel
                    }
                    ForEach(Array(extras.enumerated()), id: \.offset) { _, item in
                        pillBadge(text: item.text, icon: item.icon)
                    }
                }

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        if showDuration {
                            durationLabel
                        }
                        if let first = extras.first {
                            pillBadge(text: first.text, icon: first.icon)
                        }
                    }
                    if extras.count > 1 {
                        HStack(spacing: 6) {
                            ForEach(Array(extras.dropFirst().enumerated()), id: \.offset) { _, item in
                                pillBadge(text: item.text, icon: item.icon)
                            }
                        }
                    }
                }
            }
            .padding(.top, 1)
        }
    }

    var durationLabel: some View {
        Text(task.formattedDuration)
            .font(OrbitoaTypography.cardSubtitle)
            .foregroundStyle(OrbitoaColor.secondaryInk)
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
    }

    func pillBadge(text: String, icon: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.caption2.weight(.semibold))
            Text(text)
                .font(OrbitoaTypography.caption.weight(.semibold))
                .lineLimit(1)
        }
        .foregroundStyle(OrbitoaColor.secondaryInk)
        .fixedSize(horizontal: true, vertical: false)
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .background(OrbitoaColor.oledElevated, in: Capsule())
    }

    @ViewBuilder
    var quickActionButtons: some View {
        Button(action: onEdit) {
            Label("Edit", systemImage: "pencil")
        }

        Menu {
            Button {
                onMoveToList(nil)
            } label: {
                Label("Inbox (No List)", systemImage: task.listID == nil ? "checkmark" : "tray")
            }
            ForEach(lists) { list in
                Button {
                    onMoveToList(list.id)
                } label: {
                    Label(
                        "\(list.emoji) \(list.name)",
                        systemImage: task.listID == list.id ? "checkmark" : "folder"
                    )
                }
            }
        } label: {
            Label("Move to List", systemImage: "folder")
        }

        Menu {
            ForEach(categories, id: \.self) { category in
                let isCurrent = task.categoryName?.localizedCaseInsensitiveCompare(category) == .orderedSame
                Button {
                    onAssignCategory(category)
                } label: {
                    Label(category, systemImage: isCurrent ? "checkmark" : "tag")
                }
            }
            Button(action: onRequestCustomCategory) {
                Label("New Category...", systemImage: "plus")
            }
            if TodoOrganizationEngine.normalizedNonEmpty(task.categoryName) != nil {
                Button(role: .destructive) {
                    onAssignCategory(nil)
                } label: {
                    Label("Clear Category", systemImage: "xmark.circle")
                }
            }
        } label: {
            Label("Set Category", systemImage: "tag")
        }

        Button(action: onStartFocus) {
            Label("Start Focus", systemImage: "timer")
        }

        Divider()

        Button(role: .destructive, action: onDelete) {
            Label("Delete", systemImage: "trash")
        }
    }
}
