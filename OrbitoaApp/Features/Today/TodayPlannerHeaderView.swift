import SwiftUI

/// Top streak pill, overflow menu, editorial serif date row, and week strip for Today.
public struct TodayPlannerHeaderView: View {
    public let streakDays: Int
    public let dayTitle: String
    public let monthYearTitle: String
    public let weekDays: [TodayWeekDay]
    public let sortOption: TaskSortOption
    public let showCompleted: Bool
    public let onSelectDay: (Date) -> Void
    public let onPreviousWeek: () -> Void
    public let onNextWeek: () -> Void
    public let onJumpToToday: () -> Void
    public let onAddTask: () -> Void
    public let onSelectSort: (TaskSortOption) -> Void
    public let onReshuffle: () -> Void
    public let onToggleShowCompleted: () -> Void
    public let onOpenSettings: () -> Void

    public init(
        streakDays: Int,
        dayTitle: String,
        monthYearTitle: String,
        weekDays: [TodayWeekDay],
        sortOption: TaskSortOption,
        showCompleted: Bool,
        onSelectDay: @escaping (Date) -> Void,
        onPreviousWeek: @escaping () -> Void,
        onNextWeek: @escaping () -> Void,
        onJumpToToday: @escaping () -> Void,
        onAddTask: @escaping () -> Void,
        onSelectSort: @escaping (TaskSortOption) -> Void,
        onReshuffle: @escaping () -> Void,
        onToggleShowCompleted: @escaping () -> Void,
        onOpenSettings: @escaping () -> Void
    ) {
        self.streakDays = streakDays
        self.dayTitle = dayTitle
        self.monthYearTitle = monthYearTitle
        self.weekDays = weekDays
        self.sortOption = sortOption
        self.showCompleted = showCompleted
        self.onSelectDay = onSelectDay
        self.onPreviousWeek = onPreviousWeek
        self.onNextWeek = onNextWeek
        self.onJumpToToday = onJumpToToday
        self.onAddTask = onAddTask
        self.onSelectSort = onSelectSort
        self.onReshuffle = onReshuffle
        self.onToggleShowCompleted = onToggleShowCompleted
        self.onOpenSettings = onOpenSettings
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.sm) {
            topActionRow

            HStack(alignment: .firstTextBaseline) {
                Text(dayTitle)
                    .font(OrbitoaTypography.displayTitle)
                    .foregroundStyle(OrbitoaColor.primaryInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                Spacer(minLength: OrbitoaSpacing.sm)

                Text(monthYearTitle)
                    .font(OrbitoaTypography.sectionPill)
                    .tracking(0.9)
                    .foregroundStyle(OrbitoaColor.secondaryInk)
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

    private var topActionRow: some View {
        HStack(spacing: OrbitoaSpacing.xs) {
            Button(action: onJumpToToday) {
                HStack(spacing: 6) {
                    Text("🎉")
                        .font(.subheadline)
                    Text("\(streakDays)")
                        .font(OrbitoaTypography.cardTitle)
                        .foregroundStyle(OrbitoaColor.primaryInk)
                        .monospacedDigit()
                }
                .padding(.horizontal, OrbitoaSpacing.sm)
                .frame(minHeight: 44)
                .background(OrbitoaColor.elevatedSurface, in: Capsule())
                .overlay(
                    Capsule()
                        .strokeBorder(OrbitoaColor.divider, lineWidth: 1)
                )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Streak: \(streakDays) days")
            .accessibilityHint("Double tap to jump to today")

            Spacer()

            Button(action: onAddTask) {
                Image(systemName: "plus")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(OrbitoaColor.primaryInk)
                    .frame(width: 44, height: 44)
                    .background(OrbitoaColor.elevatedSurface, in: Circle())
                    .overlay(
                        Circle()
                            .strokeBorder(OrbitoaColor.divider, lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Add task")

            overflowMenu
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
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(OrbitoaColor.primaryInk)
                .frame(width: 44, height: 44)
                .background(OrbitoaColor.elevatedSurface, in: Circle())
                .overlay(
                    Circle()
                        .strokeBorder(OrbitoaColor.divider, lineWidth: 1)
                )
        }
        .accessibilityLabel("Planner options")
    }
}
