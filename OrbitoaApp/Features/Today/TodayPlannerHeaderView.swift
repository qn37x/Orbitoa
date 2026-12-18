import SwiftUI

/// Date header and week strip for Today (top actions live in `TodayPlannerToolbarContent`).
public struct TodayPlannerHeaderView: View {
    public let dayTitle: String
    public let monthYearTitle: String
    public let weekDays: [TodayWeekDay]
    public let onSelectDay: (Date) -> Void
    public let onPreviousWeek: () -> Void
    public let onNextWeek: () -> Void

    public init(
        dayTitle: String,
        monthYearTitle: String,
        weekDays: [TodayWeekDay],
        onSelectDay: @escaping (Date) -> Void,
        onPreviousWeek: @escaping () -> Void,
        onNextWeek: @escaping () -> Void
    ) {
        self.dayTitle = dayTitle
        self.monthYearTitle = monthYearTitle
        self.weekDays = weekDays
        self.onSelectDay = onSelectDay
        self.onPreviousWeek = onPreviousWeek
        self.onNextWeek = onNextWeek
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.sm) {
            HStack(alignment: .firstTextBaseline) {
                Text(dayTitle)
                    .font(OrbitoaTypography.displayTitle)
                    .foregroundStyle(OrbitoaColor.primaryInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                Spacer(minLength: OrbitoaSpacing.sm)

                HStack(spacing: 4) {
                    Text(monthYearTitle)
                        .font(OrbitoaTypography.sectionPill)
                        .tracking(0.8)
                        .foregroundStyle(OrbitoaColor.secondaryInk)

                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(OrbitoaColor.tertiaryInk)
                        .accessibilityHidden(true)
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("\(dayTitle), \(monthYearTitle)")

            TodayWeekStripView(
                days: weekDays,
                onSelectDay: onSelectDay,
                onPreviousWeek: onPreviousWeek,
                onNextWeek: onNextWeek
            )
        }
    }
}

/// Native navigation bar toolbar items for the Today planner (streak pill, options menu, and add task).
public struct TodayPlannerToolbarContent: ToolbarContent {
    public let streakDays: Int
    public let sortOption: TaskSortOption
    public let showCompleted: Bool
    public let onJumpToToday: () -> Void
    public let onAddTask: () -> Void
    public let onSelectSort: (TaskSortOption) -> Void
    public let onReshuffle: () -> Void
    public let onToggleShowCompleted: () -> Void
    public let onOpenSettings: () -> Void

    public init(
        streakDays: Int,
        sortOption: TaskSortOption,
        showCompleted: Bool,
        onJumpToToday: @escaping () -> Void,
        onAddTask: @escaping () -> Void,
        onSelectSort: @escaping (TaskSortOption) -> Void,
        onReshuffle: @escaping () -> Void,
        onToggleShowCompleted: @escaping () -> Void,
        onOpenSettings: @escaping () -> Void
    ) {
        self.streakDays = streakDays
        self.sortOption = sortOption
        self.showCompleted = showCompleted
        self.onJumpToToday = onJumpToToday
        self.onAddTask = onAddTask
        self.onSelectSort = onSelectSort
        self.onReshuffle = onReshuffle
        self.onToggleShowCompleted = onToggleShowCompleted
        self.onOpenSettings = onOpenSettings
    }

    public var body: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button(action: onJumpToToday) {
                HStack(spacing: 5) {
                    Image(systemName: "flame.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(OrbitoaColor.warmCream)
                    Text("\(streakDays)")
                        .font(OrbitoaTypography.cardTitle)
                        .foregroundStyle(OrbitoaColor.primaryInk)
                        .monospacedDigit()
                }
            }
            .accessibilityLabel("Streak: \(streakDays) days")
            .accessibilityHint("Double tap to jump to today")
        }

        ToolbarItemGroup(placement: .topBarTrailing) {
            overflowMenu

            Button(action: onAddTask) {
                Image(systemName: "plus")
                    .font(.system(size: 16, weight: .semibold))
            }
            .accessibilityLabel("Add task")
        }
    }

    private var overflowMenu: some View {
        Menu {
            Menu {
                ForEach(TaskSortOption.allCases) { option in
                    Button {
                        onSelectSort(option)
                    } label: {
                        if sortOption == option {
                            Label(option.displayName, systemImage: "checkmark")
                        } else {
                            Text(option.displayName)
                        }
                    }
                }
            } label: {
                Label("Sort Tasks", systemImage: "arrow.up.arrow.down")
            }

            Button(action: onReshuffle) {
                Label("Reshuffle Remaining", systemImage: "arrow.triangle.2.circlepath")
            }

            Button(action: onToggleShowCompleted) {
                Label(
                    showCompleted ? "Hide Completed" : "Show Completed",
                    systemImage: showCompleted ? "eye.slash" : "eye"
                )
            }

            Button(action: onJumpToToday) {
                Label("Jump to Today", systemImage: "calendar")
            }

            Divider()

            Button(action: onOpenSettings) {
                Label("Settings", systemImage: "gearshape")
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 16, weight: .semibold))
        }
        .accessibilityLabel("Planner options")
    }
}