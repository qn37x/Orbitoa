import SwiftUI

struct TodoListsShelfView: View {
    let lists: [TaskList]
    let tasks: [YolloaTask]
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
            HStack(spacing: YolloaSpacing.sm) {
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
            VStack(alignment: .leading, spacing: YolloaSpacing.xs) {
                HStack {
                    YolloaIconBadge(icon: "checklist", isSystemImage: true, color: .lavender, size: 36)
                    Spacer()
                    Text("\(activeCount)")
                        .font(YolloaTypography.cardTitle)
                        .foregroundStyle(YolloaColor.primaryInk)
                }
                Text("All To-Dos")
                    .font(YolloaTypography.cardTitle)
                    .foregroundStyle(YolloaColor.primaryInk)
                    .lineLimit(1)
            }
            .padding(YolloaSpacing.sm)
            .frame(width: 132, alignment: .leading)
            .background(
                isSelected ? YolloaColor.lavenderSurface : YolloaColor.elevatedSurface,
                in: RoundedRectangle(cornerRadius: YolloaRadius.card, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: YolloaRadius.card, style: .continuous)
                    .strokeBorder(
                        isSelected ? YolloaColor.periwinkleAccent : YolloaColor.divider,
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
            VStack(alignment: .leading, spacing: YolloaSpacing.xs) {
                HStack(spacing: YolloaSpacing.xs) {
                    YolloaIconBadge(icon: list.emoji, color: list.badgeColor, size: 36)
                    Spacer()
                    if list.isPinned {
                        Image(systemName: "pin.fill")
                            .font(.caption2)
                            .foregroundStyle(YolloaColor.periwinkleAccent)
                            .accessibilityHidden(true)
                    }
                    Text("\(count)")
                        .font(YolloaTypography.cardTitle)
                        .foregroundStyle(YolloaColor.primaryInk)
                }
                Text(list.name)
                    .font(YolloaTypography.cardTitle)
                    .foregroundStyle(YolloaColor.primaryInk)
                    .lineLimit(1)
            }
            .padding(YolloaSpacing.sm)
            .frame(width: 144, alignment: .leading)
            .background(
                isSelected ? YolloaColor.lavenderSurface : YolloaColor.elevatedSurface,
                in: RoundedRectangle(cornerRadius: YolloaRadius.card, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: YolloaRadius.card, style: .continuous)
                    .strokeBorder(
                        isSelected ? YolloaColor.periwinkleAccent : YolloaColor.divider,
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
            VStack(spacing: YolloaSpacing.xs) {
                Image(systemName: "plus.circle.fill")
                    .font(.title3)
                    .foregroundStyle(YolloaColor.periwinkleAccent)
                Text("+ New List")
                    .font(YolloaTypography.caption)
                    .foregroundStyle(YolloaColor.primaryInk)
            }
            .padding(.horizontal, YolloaSpacing.md)
            .frame(minWidth: 108, minHeight: 82)
            .background(
                YolloaColor.lavenderSurface.opacity(0.6),
                in: RoundedRectangle(cornerRadius: YolloaRadius.card, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: YolloaRadius.card, style: .continuous)
                    .strokeBorder(
                        YolloaColor.periwinkleSoft,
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
                HStack(spacing: YolloaSpacing.xs) {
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
                .font(isSelected ? YolloaTypography.caption.weight(.bold) : YolloaTypography.caption)
                .foregroundStyle(isSelected ? YolloaColor.invertedInk : YolloaColor.primaryInk)
                .padding(.horizontal, YolloaSpacing.sm)
                .frame(minHeight: 44)
                .background(
                    isSelected ? YolloaColor.periwinkleAccent : YolloaColor.elevatedSurface,
                    in: Capsule()
                )
                .overlay(
                    Capsule()
                        .strokeBorder(isSelected ? Color.clear : YolloaColor.divider, lineWidth: 1)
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
        VStack(spacing: YolloaSpacing.md) {
            YolloaOrbMascotView(mood: .idle, size: 56)

            Text(hasActiveFilters ? "No matching to-dos" : "Your To-Do inbox is clear")
                .font(YolloaTypography.editorialHeadline)
                .foregroundStyle(YolloaColor.primaryInk)
                .multilineTextAlignment(.center)

            Text(
                hasActiveFilters
                    ? "Try clearing your search or category filter to see more tasks."
                    : "Capture tasks here anytime and organize them into lists when ready."
            )
            .font(YolloaTypography.cardSubtitle)
            .foregroundStyle(YolloaColor.secondaryInk)
            .multilineTextAlignment(.center)

            if hasActiveFilters {
                YolloaSecondaryButton(
                    title: "Clear Filters",
                    leadingSystemImage: "xmark",
                    action: onClearFilters
                )
            } else {
                YolloaPrimaryButton(
                    title: "Add a To-Do",
                    trailingSystemImage: "plus",
                    action: onAddTask
                )
            }
        }
        .padding(YolloaSpacing.xl)
        .frame(maxWidth: .infinity)
        .yolloaCardStyle()
    }
}

struct TodoUndoDeletionBanner: View {
    let deletedTitle: String
    let onUndo: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        HStack(spacing: YolloaSpacing.sm) {
            Text("Deleted \"\(deletedTitle)\"")
                .font(YolloaTypography.caption)
                .foregroundStyle(YolloaColor.primaryInk)
                .lineLimit(1)

            Spacer(minLength: YolloaSpacing.xs)

            Button(action: onUndo) {
                Text("Undo")
                    .font(YolloaTypography.caption.weight(.bold))
                    .foregroundStyle(YolloaColor.periwinkleAccent)
                    .padding(.horizontal, YolloaSpacing.sm)
                    .frame(minHeight: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Undo delete \(deletedTitle)")

            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(YolloaColor.tertiaryInk)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Dismiss undo banner")
        }
        .padding(.leading, YolloaSpacing.md)
        .padding(.trailing, YolloaSpacing.xs)
        .yolloaGlassSurface(cornerRadius: YolloaRadius.pill)
        .padding(.horizontal, YolloaSpacing.md)
        .padding(.bottom, YolloaSpacing.sm)
    }
}
