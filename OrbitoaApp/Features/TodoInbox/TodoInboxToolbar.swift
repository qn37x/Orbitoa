import SwiftUI

/// Native navigation bar toolbar items for the To-Do inbox (streak badge, options menu, and quick add).
struct TodoInboxToolbarContent: ToolbarContent {
    let streakDays: Int
    let sortedLists: [TaskList]
    let categories: [String]
    let selectedListID: UUID?
    let selectedCategory: String?
    @Binding var sortOption: TaskSortOption
    @Binding var includeCompleted: Bool
    let onNewList: () -> Void
    let onSelectList: (UUID?) -> Void
    let onSelectCategory: (String?) -> Void
    let onAddTask: () -> Void

    var body: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            HStack(spacing: 5) {
                Image(systemName: "flame.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(OrbitoaColor.warmCream)
                Text("\(streakDays)")
                    .font(OrbitoaTypography.cardTitle)
                    .foregroundStyle(OrbitoaColor.primaryInk)
                    .monospacedDigit()
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Streak: \(streakDays) days")
        }

        ToolbarItemGroup(placement: .topBarTrailing) {
            optionsMenu

            Button(action: onAddTask) {
                Image(systemName: "plus")
                    .font(.system(size: 16, weight: .semibold))
            }
            .accessibilityLabel("Add to-do")
        }
    }

    private var optionsMenu: some View {
        Menu {
            Button(action: onNewList) {
                Label("New List", systemImage: "folder.badge.plus")
            }

            if !sortedLists.isEmpty {
                listsSubmenu
            }

            if !categories.isEmpty {
                categoriesSubmenu
            }

            Picker("Sort by", selection: $sortOption) {
                ForEach(TaskSortOption.allCases) { option in
                    Text(option.displayName).tag(option)
                }
            }

            Divider()

            Toggle("Show Completed", isOn: $includeCompleted)
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 16, weight: .semibold))
        }
        .accessibilityLabel("To-do options")
    }

    private var listsSubmenu: some View {
        Menu {
            Button {
                onSelectList(nil)
            } label: {
                Label("All Lists", systemImage: selectedListID == nil ? "checkmark" : "tray")
            }
            ForEach(sortedLists) { list in
                Button {
                    onSelectList(list.id)
                } label: {
                    let isCurrent = selectedListID == list.id
                    Label("\(list.emoji) \(list.name)", systemImage: isCurrent ? "checkmark" : "folder")
                }
            }
        } label: {
            Label("Lists", systemImage: "list.bullet")
        }
    }

    private var categoriesSubmenu: some View {
        Menu {
            Button {
                onSelectCategory(nil)
            } label: {
                Label("All Categories", systemImage: selectedCategory == nil ? "checkmark" : "tag")
            }
            ForEach(categories, id: \.self) { category in
                Button {
                    onSelectCategory(category)
                } label: {
                    let isCurrent = selectedCategory?.localizedCaseInsensitiveCompare(category) == .orderedSame
                    Label(category, systemImage: isCurrent ? "checkmark" : "tag")
                }
            }
        } label: {
            Label("Categories", systemImage: "tag")
        }
    }
}

/// Visual styling descriptor for a priority group in `TodoInboxView`.
struct TodoPriorityBucketDescriptor: Identifiable {
    let priority: TaskPriority
    let title: String
    let icon: String
    let placeholder: String
    let surface: Color
    let ink: Color

    var id: TaskPriority { priority }

    static let all: [TodoPriorityBucketDescriptor] = [
        TodoPriorityBucketDescriptor(
            priority: .high,
            title: "HIGH",
            icon: "arrowtriangle.up.fill",
            placeholder: "Need focus",
            surface: OrbitoaColor.priorityHighSurface,
            ink: OrbitoaColor.priorityHighInk
        ),
        TodoPriorityBucketDescriptor(
            priority: .medium,
            title: "MEDIUM",
            icon: "circle.fill",
            placeholder: "Not urgent",
            surface: OrbitoaColor.priorityMediumSurface,
            ink: OrbitoaColor.priorityMediumInk
        ),
        TodoPriorityBucketDescriptor(
            priority: .low,
            title: "LOW",
            icon: "arrowtriangle.down.fill",
            placeholder: "Whenever ready",
            surface: OrbitoaColor.priorityLowSurface,
            ink: OrbitoaColor.priorityLowInk
        )
    ]
}
