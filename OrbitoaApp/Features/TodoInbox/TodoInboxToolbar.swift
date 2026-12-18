import SwiftUI

/// Native iOS 26 navigation bar toolbar items for the To-Do screen matching Screens 01, 02, 04, 05, and 06.
struct TodoInboxToolbarContent: ToolbarContent {
    let streakDays: Int
    let completedCount: Int
    @Binding var groupOption: TodoGroupingOption
    @Binding var sortOption: TodoSortOption
    @Binding var includeCompleted: Bool
    @Binding var showSuggestedTasks: Bool
    @Binding var showTaskDuration: Bool
    let onEditLists: () -> Void
    let onNewList: () -> Void
    let onAddTask: () -> Void

    var body: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            HStack(spacing: OrbitoaSpacing.sm) {
                HStack(spacing: 4) {
                    Image(systemName: "flame.fill")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(OrbitoaColor.cosmicLatte)
                    Text("\(streakDays)")
                        .font(.system(size: 15, weight: .bold).monospacedDigit())
                        .foregroundStyle(OrbitoaColor.primaryInk)
                }

                HStack(spacing: 4) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(OrbitoaColor.cosmicLatte)
                    Text("\(completedCount)")
                        .font(.system(size: 15, weight: .bold).monospacedDigit())
                        .foregroundStyle(OrbitoaColor.primaryInk)
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Streak \(streakDays) days, \(completedCount) completed")
        }

        ToolbarItemGroup(placement: .topBarTrailing) {
            Button(action: onNewList) {
                Image(systemName: "rectangle.stack.badge.plus")
                    .font(.system(size: 15, weight: .semibold))
            }
            .accessibilityLabel("Create new list")

            optionsMenu

            Button(action: onAddTask) {
                Image(systemName: "plus")
                    .font(.system(size: 16, weight: .semibold))
            }
            .accessibilityLabel("Quick add to-do")
        }
    }

    private var optionsMenu: some View {
        Menu {
            Button(action: onEditLists) {
                Label("Edit lists", systemImage: "pencil")
            }

            Divider()

            groupBySubmenu
            sortBySubmenu
            viewOptionsSubmenu
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 16, weight: .semibold))
        }
        .accessibilityLabel("To-do options")
    }

    private var groupBySubmenu: some View {
        Menu {
            ForEach(TodoGroupingOption.allCases) { option in
                Button {
                    groupOption = option
                } label: {
                    if groupOption == option {
                        Label(option.displayName, systemImage: "checkmark")
                    } else {
                        Label(option.displayName, systemImage: option.systemImage)
                    }
                }
            }
        } label: {
            Label("Group by", systemImage: "square.grid.2x2")
        }
    }

    private var sortBySubmenu: some View {
        Menu {
            ForEach(TodoSortOption.allCases) { option in
                Button {
                    sortOption = option
                } label: {
                    if sortOption == option {
                        Label(option.displayName, systemImage: "checkmark")
                    } else {
                        Label(option.displayName, systemImage: option.systemImage)
                    }
                }
            }
        } label: {
            Label("Sort by", systemImage: "arrow.up.arrow.down")
        }
    }

    private var viewOptionsSubmenu: some View {
        Menu {
            Section("Show:") {
                Toggle("Completed tasks", isOn: $includeCompleted)
                Toggle("Suggested tasks", isOn: $showSuggestedTasks)
                Toggle("Task duration", isOn: $showTaskDuration)
            }
        } label: {
            Label("View options", systemImage: "slider.horizontal.3")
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
