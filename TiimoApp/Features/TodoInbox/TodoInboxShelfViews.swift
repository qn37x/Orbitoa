import SwiftUI

struct TodoListsShelfView: View {
    let lists: [TaskList]
    let tasks: [TiimoTask]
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
            HStack(spacing: TiimoSpacing.sm) {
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
            VStack(alignment: .leading, spacing: TiimoSpacing.xs) {
                HStack {
                    TiimoIconBadge(icon: "checklist", isSystemImage: true, color: .lavender, size: 36)
                    Spacer()
                    Text("\(activeCount)")
                        .font(TiimoTypography.cardTitle)
                        .foregroundStyle(TiimoColor.primaryInk)
                }
                Text("All To-Dos")
                    .font(TiimoTypography.cardTitle)
                    .foregroundStyle(TiimoColor.primaryInk)
                    .lineLimit(1)
            }
            .padding(TiimoSpacing.sm)
            .frame(width: 132, alignment: .leading)
            .background(
                isSelected ? TiimoColor.lavenderSurface : TiimoColor.elevatedSurface,
                in: RoundedRectangle(cornerRadius: TiimoRadius.card, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: TiimoRadius.card, style: .continuous)
                    .strokeBorder(
                        isSelected ? TiimoColor.periwinkleAccent : TiimoColor.divider,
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
            VStack(alignment: .leading, spacing: TiimoSpacing.xs) {
                HStack(spacing: TiimoSpacing.xs) {
                    TiimoIconBadge(icon: list.emoji, color: list.badgeColor, size: 36)
                    Spacer()
                    if list.isPinned {
                        Image(systemName: "pin.fill")
                            .font(.caption2)
                            .foregroundStyle(TiimoColor.periwinkleAccent)
                            .accessibilityHidden(true)
                    }
                    Text("\(count)")
                        .font(TiimoTypography.cardTitle)
                        .foregroundStyle(TiimoColor.primaryInk)
                }
                Text(list.name)
                    .font(TiimoTypography.cardTitle)
                    .foregroundStyle(TiimoColor.primaryInk)
                    .lineLimit(1)
            }
            .padding(TiimoSpacing.sm)
            .frame(width: 144, alignment: .leading)
            .background(
                isSelected ? TiimoColor.lavenderSurface : TiimoColor.elevatedSurface,
                in: RoundedRectangle(cornerRadius: TiimoRadius.card, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: TiimoRadius.card, style: .continuous)
                    .strokeBorder(
                        isSelected ? TiimoColor.periwinkleAccent : TiimoColor.divider,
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
            VStack(spacing: TiimoSpacing.xs) {
                Image(systemName: "plus.circle.fill")
                    .font(.title3)
                    .foregroundStyle(TiimoColor.periwinkleAccent)
                Text("+ New List")
                    .font(TiimoTypography.caption)
                    .foregroundStyle(TiimoColor.primaryInk)
            }
            .padding(.horizontal, TiimoSpacing.md)
            .frame(minWidth: 108, minHeight: 82)
            .background(
                TiimoColor.lavenderSurface.opacity(0.6),
                in: RoundedRectangle(cornerRadius: TiimoRadius.card, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: TiimoRadius.card, style: .continuous)
                    .strokeBorder(
                        TiimoColor.periwinkleSoft,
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
                HStack(spacing: TiimoSpacing.xs) {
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
                .font(isSelected ? TiimoTypography.caption.weight(.bold) : TiimoTypography.caption)
                .foregroundStyle(isSelected ? TiimoColor.invertedInk : TiimoColor.primaryInk)
                .padding(.horizontal, TiimoSpacing.sm)
                .frame(minHeight: 44)
                .background(
                    isSelected ? TiimoColor.periwinkleAccent : TiimoColor.elevatedSurface,
                    in: Capsule()
                )
                .overlay(
                    Capsule()
                        .strokeBorder(isSelected ? Color.clear : TiimoColor.divider, lineWidth: 1)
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
        VStack(spacing: TiimoSpacing.md) {
            TiimoOrbMascotView(mood: .idle, size: 56)

            Text(hasActiveFilters ? "No matching to-dos" : "Your To-Do inbox is clear")
                .font(TiimoTypography.editorialHeadline)
                .foregroundStyle(TiimoColor.primaryInk)
                .multilineTextAlignment(.center)

            Text(
                hasActiveFilters
                    ? "Try clearing your search or category filter to see more tasks."
                    : "Capture tasks here anytime and organize them into lists when ready."
            )
            .font(TiimoTypography.cardSubtitle)
            .foregroundStyle(TiimoColor.secondaryInk)
            .multilineTextAlignment(.center)

            if hasActiveFilters {
                TiimoSecondaryButton(
                    title: "Clear Filters",
                    leadingSystemImage: "xmark",
                    action: onClearFilters
                )
            } else {
                TiimoPrimaryButton(
                    title: "Add a To-Do",
                    trailingSystemImage: "plus",
                    action: onAddTask
                )
            }
        }
        .padding(TiimoSpacing.xl)
        .frame(maxWidth: .infinity)
        .tiimoCardStyle()
    }
}

struct TodoUndoDeletionBanner: View {
    let deletedTitle: String
    let onUndo: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        HStack(spacing: TiimoSpacing.sm) {
            Text("Deleted \"\(deletedTitle)\"")
                .font(TiimoTypography.caption)
                .foregroundStyle(TiimoColor.primaryInk)
                .lineLimit(1)

            Spacer(minLength: TiimoSpacing.xs)

            Button(action: onUndo) {
                Text("Undo")
                    .font(TiimoTypography.caption.weight(.bold))
                    .foregroundStyle(TiimoColor.periwinkleAccent)
                    .padding(.horizontal, TiimoSpacing.sm)
                    .frame(minHeight: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Undo delete \(deletedTitle)")

            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(TiimoColor.tertiaryInk)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Dismiss undo banner")
        }
        .padding(.leading, TiimoSpacing.md)
        .padding(.trailing, TiimoSpacing.xs)
        .tiimoGlassSurface(cornerRadius: TiimoRadius.pill)
        .padding(.horizontal, TiimoSpacing.md)
        .padding(.bottom, TiimoSpacing.sm)
    }
}
