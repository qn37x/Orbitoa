import SwiftUI

/// Date header with interactive native month calendar popover and 7-day week strip.
public struct TodayPlannerHeaderView: View {
    @State private var isShowingMonthPopover = false

    public let dayTitle: String
    public let monthYearTitle: String
    public let selectedDate: Date
    public let weekDays: [TodayWeekDay]
    public let onSelectDay: (Date) -> Void
    public let onPreviousWeek: () -> Void
    public let onNextWeek: () -> Void

    public init(
        dayTitle: String,
        monthYearTitle: String,
        selectedDate: Date = Date(),
        weekDays: [TodayWeekDay],
        onSelectDay: @escaping (Date) -> Void,
        onPreviousWeek: @escaping () -> Void,
        onNextWeek: @escaping () -> Void
    ) {
        self.dayTitle = dayTitle
        self.monthYearTitle = monthYearTitle
        self.selectedDate = selectedDate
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

                monthPopoverButton
            }

            TodayWeekStripView(
                days: weekDays,
                onSelectDay: onSelectDay,
                onPreviousWeek: onPreviousWeek,
                onNextWeek: onNextWeek
            )
        }
    }

    private var monthPopoverButton: some View {
        Button {
            isShowingMonthPopover.toggle()
        } label: {
            HStack(spacing: 5) {
                Text(monthYearTitle)
                    .font(.system(size: 13, weight: .bold))
                    .tracking(0.6)
                    .foregroundStyle(OrbitoaColor.primaryInk)

                Image(systemName: isShowingMonthPopover ? "chevron.down" : "chevron.right")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(OrbitoaColor.secondaryInk)
                    .accessibilityHidden(true)
            }
            .padding(.vertical, 6)
            .padding(.leading, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(monthYearTitle), open month calendar")
        .popover(isPresented: $isShowingMonthPopover, attachmentAnchor: .rect(.bounds), arrowEdge: .top) {
            DatePicker(
                "Select date",
                selection: Binding(
                    get: { selectedDate },
                    set: { newDate in
                        onSelectDay(newDate)
                        isShowingMonthPopover = false
                    }
                ),
                displayedComponents: [.date]
            )
            .datePickerStyle(.graphical)
            .labelsHidden()
            .tint(OrbitoaColor.warmCream)
            .padding(OrbitoaSpacing.sm)
            .frame(width: 320)
            .preferredColorScheme(.dark)
            .presentationCompactAdaptation(.popover)
        }
    }
}

/// Native iOS 26 navigation bar toolbar items for Calendar (streak + completed badges, `...` menu, and `+`).
public struct TodayPlannerToolbarContent: ToolbarContent {
    public let streakDays: Int
    public let completedCount: Int
    public let sortOption: TaskSortOption
    public let groupingMode: TodayGroupingMode
    public let showCompleted: Bool
    public let onJumpToToday: () -> Void
    public let onAddTask: () -> Void
    public let onSelectSort: (TaskSortOption) -> Void
    public let onSelectGrouping: (TodayGroupingMode) -> Void
    public let onDailyBrief: () -> Void
    public let onReshuffle: () -> Void
    public let onExploreRoutines: () -> Void
    public let onLogMood: () -> Void
    public let onToggleShowCompleted: () -> Void
    public let onOpenSettings: () -> Void

    public init(
        streakDays: Int,
        completedCount: Int = 0,
        sortOption: TaskSortOption = .chronological,
        groupingMode: TodayGroupingMode = .list,
        showCompleted: Bool = true,
        onJumpToToday: @escaping () -> Void,
        onAddTask: @escaping () -> Void,
        onSelectSort: @escaping (TaskSortOption) -> Void = { _ in },
        onSelectGrouping: @escaping (TodayGroupingMode) -> Void = { _ in },
        onDailyBrief: @escaping () -> Void = {},
        onReshuffle: @escaping () -> Void,
        onExploreRoutines: @escaping () -> Void = {},
        onLogMood: @escaping () -> Void = {},
        onToggleShowCompleted: @escaping () -> Void = {},
        onOpenSettings: @escaping () -> Void = {}
    ) {
        self.streakDays = streakDays
        self.completedCount = completedCount
        self.sortOption = sortOption
        self.groupingMode = groupingMode
        self.showCompleted = showCompleted
        self.onJumpToToday = onJumpToToday
        self.onAddTask = onAddTask
        self.onSelectSort = onSelectSort
        self.onSelectGrouping = onSelectGrouping
        self.onDailyBrief = onDailyBrief
        self.onReshuffle = onReshuffle
        self.onExploreRoutines = onExploreRoutines
        self.onLogMood = onLogMood
        self.onToggleShowCompleted = onToggleShowCompleted
        self.onOpenSettings = onOpenSettings
    }

    public var body: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button(action: onJumpToToday) {
                HStack(spacing: 12) {
                    HStack(spacing: 4) {
                        Image(systemName: "flame.fill")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(OrbitoaColor.warmCream)
                        Text("\(streakDays)")
                            .font(.system(size: 15, weight: .semibold).monospacedDigit())
                            .foregroundStyle(OrbitoaColor.primaryInk)
                    }

                    HStack(spacing: 4) {
                        Image(systemName: "star.fill")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(OrbitoaColor.warmCream)
                        Text("\(completedCount)")
                            .font(.system(size: 15, weight: .semibold).monospacedDigit())
                            .foregroundStyle(OrbitoaColor.primaryInk)
                    }
                }
            }
            .accessibilityLabel("Streak \(streakDays) days, \(completedCount) tasks completed")
            .accessibilityHint("Double tap to jump to today")
        }

        ToolbarItemGroup(placement: .topBarTrailing) {
            overflowMenu

            Button(action: onAddTask) {
                Image(systemName: "plus")
                    .font(.system(size: 17, weight: .semibold))
            }
            .accessibilityLabel("Add task")
        }
    }

    private var overflowMenu: some View {
        Menu {
            Button(action: onDailyBrief) {
                Label("Your Daily Brief", systemImage: "sunrise")
            }

            Button(action: onReshuffle) {
                Label("Reschedule tasks", systemImage: "calendar.badge.clock")
            }

            Button(action: onExploreRoutines) {
                Label("Explore routines", systemImage: "magnifyingglass")
            }

            Button(action: onLogMood) {
                Label("Log mood", systemImage: "heart.circle")
            }

            Divider()

            Menu {
                ForEach(TodayGroupingMode.allCases) { mode in
                    Button {
                        onSelectGrouping(mode)
                    } label: {
                        if groupingMode == mode {
                            Label(mode.displayName, systemImage: "checkmark")
                        } else {
                            Label(mode.displayName, systemImage: mode.systemImage)
                        }
                    }
                }
            } label: {
                Text("Grouping options")
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 17, weight: .semibold))
        }
        .accessibilityLabel("Calendar options")
    }
}