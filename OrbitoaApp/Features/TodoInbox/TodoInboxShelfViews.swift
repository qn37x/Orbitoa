import SwiftUI

struct TodoListsShelfView: View {
    let lists: [TaskList]
    let tasks: [OrbitoaTask]
    let selectedListID: UUID?
    let includeCompleted: Bool
    let onSelectAll: () -> Void
    let onSelectList: (TaskList) -> Void
    let onNewList: () -> Void
    let onEditList: (TaskList) -> Void
    let onTogglePinList: (TaskList) -> Void
    let onRequestDeleteList: (TaskList) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: OrbitoaSpacing.sm) {
                allTasksCard
                ForEach(lists) { list in
                    taskListCard(list)
                }
                newListPill
            }
            .padding(.vertical, 2)
        }
    }

    private var allTasksCard: some View {
        let isSelected = selectedListID == nil
        let activeCount = tasks.filter { includeCompleted || !$0.isCompleted }.count
        return Button(action: onSelectAll) {
            VStack(alignment: .leading, spacing: OrbitoaSpacing.xs) {
                HStack {
                    OrbitoaIconBadge(icon: "checklist", isSystemImage: true, color: .lavender, size: 36)
                    Spacer()
                    Text("\(activeCount)")
                        .font(OrbitoaTypography.cardTitle)
                        .foregroundStyle(OrbitoaColor.primaryInk)
                }
                Text("All To-Dos")
                    .font(OrbitoaTypography.cardTitle)
                    .foregroundStyle(OrbitoaColor.primaryInk)
                    .lineLimit(1)
            }
            .padding(OrbitoaSpacing.sm)
            .frame(width: 132, alignment: .leading)
            .background(
                isSelected ? OrbitoaColor.lavenderSurface : OrbitoaColor.elevatedSurface,
                in: RoundedRectangle(cornerRadius: OrbitoaRadius.card, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: OrbitoaRadius.card, style: .continuous)
                    .strokeBorder(
                        isSelected ? OrbitoaColor.periwinkleAccent : OrbitoaColor.divider,
                        lineWidth: isSelected ? 2 : 1
                    )
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("All to-dos, \(activeCount) items")
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }

    private func taskListCard(_ list: TaskList) -> some View {
        let isSelected = selectedListID == list.id
        let count = TodoOrganizationEngine.taskCount(
            for: list.id,
            in: tasks,
            includeCompleted: includeCompleted
        )
        return Button {
            onSelectList(list)
        } label: {
            VStack(alignment: .leading, spacing: OrbitoaSpacing.xs) {
                HStack(spacing: OrbitoaSpacing.xs) {
                    OrbitoaIconBadge(icon: list.emoji, color: list.badgeColor, size: 36)
                    Spacer()
                    if list.isPinned {
                        Image(systemName: "pin.fill")
                            .font(.caption2)
                            .foregroundStyle(OrbitoaColor.periwinkleAccent)
                            .accessibilityHidden(true)
                    }
                    Text("\(count)")
                        .font(OrbitoaTypography.cardTitle)
                        .foregroundStyle(OrbitoaColor.primaryInk)
                }
                Text(list.name)
                    .font(OrbitoaTypography.cardTitle)
                    .foregroundStyle(OrbitoaColor.primaryInk)
                    .lineLimit(1)
            }
            .padding(OrbitoaSpacing.sm)
            .frame(width: 144, alignment: .leading)
            .background(
                isSelected ? OrbitoaColor.lavenderSurface : OrbitoaColor.elevatedSurface,
                in: RoundedRectangle(cornerRadius: OrbitoaRadius.card, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: OrbitoaRadius.card, style: .continuous)
                    .strokeBorder(
                        isSelected ? OrbitoaColor.periwinkleAccent : OrbitoaColor.divider,
                        lineWidth: isSelected ? 2 : 1
                    )
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(list.name) list, \(count) items")
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
        .contextMenu {
            Button {
                onEditList(list)
            } label: {
                Label("Edit List", systemImage: "pencil")
            }
            Button {
                onTogglePinList(list)
            } label: {
                Label(list.isPinned ? "Unpin List" : "Pin List", systemImage: "pin")
            }
            Divider()
            Button(role: .destructive) {
                onRequestDeleteList(list)
            } label: {
                Label("Delete List", systemImage: "trash")
            }
        }
    }

    private var newListPill: some View {
        Button(action: onNewList) {
            VStack(spacing: OrbitoaSpacing.xs) {
                Image(systemName: "plus.circle.fill")
                    .font(.title3)
                    .foregroundStyle(OrbitoaColor.periwinkleAccent)
                Text("+ New List")
                    .font(OrbitoaTypography.caption)
                    .foregroundStyle(OrbitoaColor.primaryInk)
            }
            .padding(.horizontal, OrbitoaSpacing.md)
            .frame(minWidth: 108, minHeight: 82)
            .background(
                OrbitoaColor.lavenderSurface.opacity(0.6),
                in: RoundedRectangle(cornerRadius: OrbitoaRadius.card, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: OrbitoaRadius.card, style: .continuous)
                    .strokeBorder(
                        OrbitoaColor.periwinkleSoft,
                        style: StrokeStyle(lineWidth: 1.5, dash: [5])
                    )
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("New list")
        .accessibilityHint("Creates a custom task list")
    }
}

struct TodoCategoryChipsBar: View {
    let categories: [String]
    let selectedCategory: String?
    let onSelectCategory: (String?) -> Void

    var body: some View {
        if !categories.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: OrbitoaSpacing.xs) {
                    chipButton(title: "All Categories", isSelected: selectedCategory == nil) {
                        onSelectCategory(nil)
                    }

                    ForEach(categories, id: \.self) { category in
                        let isSelected = selectedCategory?
                            .localizedCaseInsensitiveCompare(category) == .orderedSame
                        chipButton(title: category, isSelected: isSelected) {
                            onSelectCategory(category)
                        }
                    }
                }
            }
        }
    }

    private func chipButton(
        title: String,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .font(isSelected ? OrbitoaTypography.caption.weight(.bold) : OrbitoaTypography.caption)
                .foregroundStyle(isSelected ? OrbitoaColor.invertedInk : OrbitoaColor.primaryInk)
                .padding(.horizontal, OrbitoaSpacing.sm)
                .frame(minHeight: 44)
                .background(
                    isSelected ? OrbitoaColor.periwinkleAccent : OrbitoaColor.elevatedSurface,
                    in: Capsule()
                )
                .overlay(
                    Capsule()
                        .strokeBorder(isSelected ? Color.clear : OrbitoaColor.divider, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Category filter \(title)")
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }
}

struct TodoEmptyInboxCard: View {
    let hasActiveFilters: Bool
    let onClearFilters: () -> Void
    let onAddTask: () -> Void

    var body: some View {
        VStack(spacing: OrbitoaSpacing.md) {
            OrbitoaOrbMascotView(mood: .idle, size: 56)

            Text(hasActiveFilters ? "No matching to-dos" : "Your To-Do inbox is clear")
                .font(OrbitoaTypography.editorialHeadline)
                .foregroundStyle(OrbitoaColor.primaryInk)
                .multilineTextAlignment(.center)

            Text(
                hasActiveFilters
                    ? "Try clearing your search or category filter to see more tasks."
                    : "Capture tasks here anytime and organize them into lists when ready."
            )
            .font(OrbitoaTypography.cardSubtitle)
            .foregroundStyle(OrbitoaColor.secondaryInk)
            .multilineTextAlignment(.center)

            if hasActiveFilters {
                OrbitoaSecondaryButton(
                    title: "Clear Filters",
                    leadingSystemImage: "xmark",
                    action: onClearFilters
                )
            } else {
                OrbitoaPrimaryButton(
                    title: "Add a To-Do",
                    trailingSystemImage: "plus",
                    action: onAddTask
                )
            }
        }
        .padding(OrbitoaSpacing.xl)
        .frame(maxWidth: .infinity)
        .orbitoaCardStyle()
    }
}

struct TodoUndoDeletionBanner: View {
    let deletedTitle: String
    let onUndo: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        HStack(spacing: OrbitoaSpacing.sm) {
            Text("Deleted \"\(deletedTitle)\"")
                .font(OrbitoaTypography.caption)
                .foregroundStyle(OrbitoaColor.primaryInk)
                .lineLimit(1)

            Spacer(minLength: OrbitoaSpacing.xs)

            Button(action: onUndo) {
                Text("Undo")
                    .font(OrbitoaTypography.caption.weight(.bold))
                    .foregroundStyle(OrbitoaColor.periwinkleAccent)
                    .padding(.horizontal, OrbitoaSpacing.sm)
                    .frame(minHeight: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Undo delete \(deletedTitle)")

            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(OrbitoaColor.tertiaryInk)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Dismiss undo banner")
        }
        .padding(.leading, OrbitoaSpacing.md)
        .padding(.trailing, OrbitoaSpacing.xs)
        .orbitoaGlassSurface(cornerRadius: OrbitoaRadius.pill)
        .padding(.horizontal, OrbitoaSpacing.md)
        .padding(.bottom, OrbitoaSpacing.sm)
    }
}
