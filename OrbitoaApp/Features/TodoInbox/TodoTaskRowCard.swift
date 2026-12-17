import SwiftUI

/// Visual card representing a `OrbitoaTask` in the To-Do inbox with quick organization actions.
public struct TodoTaskRowCard: View {
    private let task: OrbitoaTask
    private let listName: String?
    private let lists: [TaskList]
    private let categories: [String]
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
        self.onToggleComplete = onToggleComplete
        self.onEdit = onEdit
        self.onMoveToList = onMoveToList
        self.onAssignCategory = onAssignCategory
        self.onRequestCustomCategory = onRequestCustomCategory
        self.onStartFocus = onStartFocus
        self.onDelete = onDelete
    }

    public var body: some View {
        HStack(alignment: .top, spacing: OrbitoaSpacing.sm) {
            Button(action: onToggleComplete) {
                Image(systemName: task.isCompleted ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(task.isCompleted ? OrbitoaColor.success : OrbitoaColor.tertiaryInk)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(task.isCompleted ? "Mark \(task.title) incomplete" : "Complete \(task.title)")

            Button(action: onEdit) {
                HStack(alignment: .top, spacing: OrbitoaSpacing.sm) {
                    OrbitoaIconBadge(icon: task.emoji, color: task.badgeColor, size: 42)

                    VStack(alignment: .leading, spacing: OrbitoaSpacing.xxs) {
                        Text(task.title)
                            .font(OrbitoaTypography.cardTitle)
                            .foregroundStyle(task.isCompleted ? OrbitoaColor.secondaryInk : OrbitoaColor.primaryInk)
                            .strikethrough(task.isCompleted)
                            .multilineTextAlignment(.leading)

                        if !task.notes.isEmpty {
                            Text(task.notes)
                                .font(OrbitoaTypography.cardSubtitle)
                                .foregroundStyle(OrbitoaColor.secondaryInk)
                                .lineLimit(2)
                                .multilineTextAlignment(.leading)
                        }

                        metadataPills
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(minHeight: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(taskAccessibilityLabel)
            .accessibilityHint("Double tap to edit to-do details")

            Menu {
                quickActionButtons
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(OrbitoaColor.secondaryInk)
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel("Actions for \(task.title)")
        }
        .padding(OrbitoaSpacing.sm)
        .orbitoaCardStyle()
        .contextMenu {
            quickActionButtons
        }
    }
}

private extension TodoTaskRowCard {
    var taskAccessibilityLabel: String {
        var parts = [task.title, task.formattedDuration, "\(task.priority.displayName) priority"]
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

    var metadataPills: some View {
        HStack(spacing: OrbitoaSpacing.xs) {
            pillBadge(text: task.formattedDuration, icon: "clock")

            if task.priority == .high {
                pillBadge(text: "High", icon: "exclamationmark.circle", tint: OrbitoaColor.primaryInk)
            }

            if let listName {
                pillBadge(text: listName, icon: "folder")
            }

            if let category = TodoOrganizationEngine.normalizedNonEmpty(task.categoryName) {
                pillBadge(text: category, icon: "tag", tint: OrbitoaColor.primaryInk)
            }

            if !task.subtasks.isEmpty {
                pillBadge(
                    text: "\(task.completedSubtaskCount)/\(task.subtasks.count)",
                    icon: "checklist"
                )
            }
        }
        .padding(.top, 2)
    }

    func pillBadge(
        text: String,
        icon: String,
        tint: Color = OrbitoaColor.secondaryInk
    ) -> some View {
        HStack(spacing: 3) {
            Image(systemName: icon)
                .font(.caption2.weight(.semibold))
            Text(text)
                .font(OrbitoaTypography.caption.weight(.bold))
                .lineLimit(1)
        }
        .foregroundStyle(tint)
        .padding(.horizontal, OrbitoaSpacing.xs)
        .padding(.vertical, 3)
        .background(OrbitoaColor.lavenderSurface.opacity(0.65), in: Capsule())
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
