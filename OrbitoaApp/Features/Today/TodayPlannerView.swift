import SwiftData
import SwiftUI

private struct CalendarAddTaskRequest: Identifiable {
    let id = UUID()
    let section: TimeOfDaySection
    let date: Date
}

/// Primary visual Calendar planner supporting List and Timeline grouping modes on pure-black OLED.
@MainActor
public struct TodayPlannerView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \OrbitoaTask.sortOrder) private var allTasks: [OrbitoaTask]
    @Query private var profiles: [UserProfile]

    @State private var viewModel: TodayPlannerViewModel
    @State private var taskToSchedule: OrbitoaTask?
    @State private var addTaskRequest: CalendarAddTaskRequest?
    @State private var isShowingDailyBrief = false

    private let onAddTask: () -> Void
    private let onSelectTask: (OrbitoaTask) -> Void
    private let onStartFocus: (OrbitoaTask) -> Void
    private let onOpenSettings: () -> Void
    private let onExploreRoutines: () -> Void
    private let onLogMood: () -> Void

    public init(
        viewModel: TodayPlannerViewModel? = nil,
        onAddTask: @escaping () -> Void = {},
        onSelectTask: @escaping (OrbitoaTask) -> Void = { _ in },
        onStartFocus: @escaping (OrbitoaTask) -> Void = { _ in },
        onOpenSettings: @escaping () -> Void = {},
        onExploreRoutines: @escaping () -> Void = {},
        onLogMood: @escaping () -> Void = {}
    ) {
        _viewModel = State(initialValue: viewModel ?? TodayPlannerViewModel())
        self.onAddTask = onAddTask
        self.onSelectTask = onSelectTask
        self.onStartFocus = onStartFocus
        self.onOpenSettings = onOpenSettings
        self.onExploreRoutines = onExploreRoutines
        self.onLogMood = onLogMood
    }

    private var streakDays: Int { profiles.first?.currentStreakDays ?? 0 }
    private var completedCount: Int { allTasks.filter(\.isCompleted).count }
    private var use24Hour: Bool { profiles.first?.use24HourClock ?? false }
    private var calendarSections: [TodaySectionGroup] { viewModel.calendarSections(from: allTasks) }
    private var dayTasksForBrief: [OrbitoaTask] { calendarSections.flatMap(\.tasks) }

    public var body: some View {
        VStack(spacing: OrbitoaSpacing.sm) {
            TodayPlannerHeaderView(
                dayTitle: viewModel.selectedDayTitle,
                monthYearTitle: viewModel.selectedShortMonthYearTitle,
                selectedDate: viewModel.selectedDate,
                weekDays: viewModel.weekDays(),
                onSelectDay: { viewModel.selectDate($0) },
                onPreviousWeek: { viewModel.goToPreviousWeek() },
                onNextWeek: { viewModel.goToNextWeek() }
            )
            .padding(.horizontal, OrbitoaSpacing.md)
            .padding(.top, OrbitoaSpacing.xxs)

            if let message = viewModel.statusMessage {
                statusBanner(message: message)
                    .padding(.horizontal, OrbitoaSpacing.md)
                    .orbitoaAutoDismiss(id: message, after: .seconds(3.5)) {
                        viewModel.statusMessage = nil
                    }
            }

            plannerList
        }
        .background(OrbitoaColor.canvas.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            TodayPlannerToolbarContent(
                streakDays: streakDays,
                completedCount: completedCount,
                sortOption: viewModel.sortOption,
                groupingMode: viewModel.groupingMode,
                showCompleted: viewModel.showCompleted,
                onJumpToToday: { jumpToToday() },
                onAddTask: { presentAddTask(for: .anytime) },
                onSelectSort: { viewModel.sortOption = $0 },
                onSelectGrouping: { viewModel.groupingMode = $0 },
                onDailyBrief: { isShowingDailyBrief = true },
                onReshuffle: { performReshuffle() },
                onExploreRoutines: onExploreRoutines,
                onLogMood: onLogMood,
                onToggleShowCompleted: { viewModel.showCompleted.toggle() },
                onOpenSettings: onOpenSettings
            )
        }
        .onAppear { viewModel.syncWidgetSnapshots(from: allTasks) }
        .onChange(of: viewModel.selectedDate) { viewModel.syncWidgetSnapshots(from: allTasks) }
        .onChange(of: allTasks.map(\.id)) { viewModel.syncWidgetSnapshots(from: allTasks) }
        .sheet(item: $addTaskRequest) { request in
            TaskComposerView(
                defaultSection: request.section,
                defaultDate: request.date,
                mode: .calendar
            ) { _ in
                viewModel.syncWidgetSnapshots(from: allTasks)
            }
        }
        .sheet(isPresented: $isShowingDailyBrief) {
            TodayDailyBriefSheet(
                dayTitle: viewModel.selectedDayTitle,
                monthYearTitle: viewModel.selectedShortMonthYearTitle,
                tasks: dayTasksForBrief,
                onStartFocus: onStartFocus
            )
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
        .sheet(item: $taskToSchedule) { task in
            TodayScheduleSheet(
                task: task,
                initialDate: viewModel.selectedDate,
                onSaveSchedule: { chosenDate, chosenStartTime in
                    viewModel.scheduleTask(task, on: chosenDate, startTime: chosenStartTime, in: modelContext)
                    viewModel.syncWidgetSnapshots(from: allTasks)
                },
                onMoveToAnytime: {
                    viewModel.moveTask(task, toSection: .anytime, in: modelContext)
                    viewModel.syncWidgetSnapshots(from: allTasks)
                }
            )
            .presentationDetents([.medium, .large])
        }
    }
}

private extension TodayPlannerView {
    var plannerList: some View {
        List {
            ForEach(calendarSections) { group in
                sectionBlock(for: group)
                if viewModel.groupingMode == .timeline {
                    timelineGap(after: group.section)
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
    }

    @ViewBuilder
    func sectionBlock(for group: TodaySectionGroup) -> some View {
        let showHeaderPlus = !(group.section == .anytime && group.tasks.isEmpty)
        HStack {
            OrbitoaSectionPillHeader(
                title: group.section.calendarDisplayTitle,
                count: group.tasks.count,
                systemImage: group.section.systemImage,
                isExpanded: viewModel.isSectionExpanded(group.section),
                tintSurface: pillSurface(for: group.section),
                iconTint: OrbitoaColor.primaryInk
            ) {
                viewModel.toggleSection(group.section)
            }

            Spacer()

            if showHeaderPlus {
                warmCreamPlusButton(label: "Add task to \(group.section.calendarDisplayTitle)") {
                    presentAddTask(for: group.section)
                }
            }
        }
        .listRowSeparator(.hidden)
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 4, trailing: 12))

        if viewModel.isSectionExpanded(group.section) {
            if group.section == .anytime && group.tasks.isEmpty {
                emptyAnytimeRow
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 6, trailing: 16))
            } else {
                ForEach(group.tasks) { task in
                    taskRow(for: task)
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 4, trailing: 16))
                }
            }
        }
    }

    @ViewBuilder
    var emptyAnytimeRow: some View {
        if viewModel.groupingMode == .timeline {
            Button { presentAddTask(for: .anytime) } label: {
                HStack(spacing: 16) {
                    Circle()
                        .fill(OrbitoaColor.tertiaryInk.opacity(0.65))
                        .frame(width: 7, height: 7)
                        .padding(.leading, 8)
                    Text("Add a task for anytime")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(OrbitoaColor.secondaryInk)
                    Spacer()
                    Image(systemName: "plus")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(OrbitoaColor.invertedInk)
                        .frame(width: 28, height: 28)
                        .background(OrbitoaColor.warmCream, in: Circle())
                }
                .padding(.vertical, 8)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Add a task for anytime")
        } else {
            Button { presentAddTask(for: .anytime) } label: {
                HStack {
                    Text("Anytime today works")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(OrbitoaColor.secondaryInk)
                    Spacer()
                    Image(systemName: "plus")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(OrbitoaColor.invertedInk)
                        .frame(width: 28, height: 28)
                        .background(OrbitoaColor.warmCream, in: Circle())
                }
                .padding(.horizontal, OrbitoaSpacing.md)
                .frame(minHeight: 54)
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(OrbitoaColor.divider, style: StrokeStyle(lineWidth: 1.2, dash: [7, 6]))
                )
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Anytime today works, add task")
        }
    }

    @ViewBuilder
    func timelineGap(after section: TimeOfDaySection) -> some View {
        switch section {
        case .morning:
            TodayTimelineGapRow(
                startLabel: "12:00 AM",
                endLabel: "12:00 PM",
                durationSummary: "12h",
                onAddTask: { presentAddTask(for: .morning) }
            )
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 12))
        case .day:
            TodayTimelineGapRow(
                startLabel: "12:00 PM",
                endLabel: "6:00 PM",
                durationSummary: "6h",
                onAddTask: { presentAddTask(for: .day) }
            )
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 12))
        case .anytime, .evening:
            EmptyView()
        }
    }

    func warmCreamPlusButton(label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: "plus")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(OrbitoaColor.invertedInk)
                .frame(width: 28, height: 28)
                .background(OrbitoaColor.warmCream, in: Circle())
        }
        .buttonStyle(.plain)
        .frame(width: 44, height: 44)
        .contentShape(Rectangle())
        .accessibilityLabel(label)
    }

    func pillSurface(for section: TimeOfDaySection) -> Color {
        switch section {
        case .anytime:
            return OrbitoaColor.oledElevated
        case .morning:
            return OrbitoaColor.morningPillSurface
        case .day:
            return OrbitoaColor.afternoonPillSurface
        case .evening:
            return OrbitoaColor.eveningPillSurface
        }
    }

    func taskRow(for task: OrbitoaTask) -> some View {
        TodayTaskRowView(
            task: task,
            use24Hour: use24Hour,
            layoutMode: viewModel.groupingMode,
            onToggleComplete: {
                viewModel.toggleCompletion(for: task, in: modelContext)
                viewModel.syncWidgetSnapshots(from: allTasks)
            },
            onSelect: { onSelectTask(task) },
            onStartFocus: { onStartFocus(task) },
            onMoveSection: { section in
                viewModel.moveTask(task, toSection: section, in: modelContext)
                viewModel.syncWidgetSnapshots(from: allTasks)
            },
            onMoveToTomorrow: {
                viewModel.moveToTomorrow(task, in: modelContext)
                viewModel.syncWidgetSnapshots(from: allTasks)
            },
            onReschedule: { taskToSchedule = task }
        )
        .swipeActions(edge: .leading, allowsFullSwipe: true) {
            Button {
                viewModel.toggleCompletion(for: task, in: modelContext)
                viewModel.syncWidgetSnapshots(from: allTasks)
            } label: {
                Label(
                    task.isCompleted ? "Undo" : "Complete",
                    systemImage: task.isCompleted ? "arrow.uturn.backward" : "checkmark"
                )
            }
            .tint(OrbitoaColor.success)

            Button { onStartFocus(task) } label: {
                Label("Focus", systemImage: "timer")
            }
            .tint(OrbitoaColor.warmCream)
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button { taskToSchedule = task } label: {
                Label("Schedule", systemImage: "calendar.badge.clock")
            }
            .tint(OrbitoaColor.warmCream)

            Button {
                viewModel.moveToTomorrow(task, in: modelContext)
                viewModel.syncWidgetSnapshots(from: allTasks)
            } label: {
                Label("Tomorrow", systemImage: "arrow.right.to.line")
            }
            .tint(OrbitoaColor.secondaryInk)
        }
    }

    func statusBanner(message: String) -> some View {
        HStack(spacing: OrbitoaSpacing.xs) {
            Image(systemName: "sparkles")
                .font(.caption.weight(.bold))
                .foregroundStyle(OrbitoaColor.warmCream)
                .accessibilityHidden(true)

            Text(message)
                .font(OrbitoaTypography.caption)
                .foregroundStyle(OrbitoaColor.primaryInk)

            Spacer()

            Button { viewModel.statusMessage = nil } label: {
                Image(systemName: "xmark")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(OrbitoaColor.secondaryInk)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Dismiss message")
        }
        .padding(.leading, OrbitoaSpacing.md)
        .padding(.trailing, OrbitoaSpacing.xxs)
        .background(OrbitoaColor.oledElevated, in: Capsule())
        .overlay(Capsule().strokeBorder(OrbitoaColor.divider, lineWidth: 1))
    }

    func presentAddTask(for section: TimeOfDaySection) {
        addTaskRequest = CalendarAddTaskRequest(section: section, date: viewModel.selectedDate)
    }

    func jumpToToday() {
        if reduceMotion {
            viewModel.goToToday()
        } else {
            withAnimation(.snappy(duration: 0.22)) { viewModel.goToToday() }
        }
    }

    func performReshuffle() {
        let anchor = Date()
        if reduceMotion {
            viewModel.reshuffleRemaining(tasks: allTasks, from: anchor, in: modelContext)
        } else {
            withAnimation(.snappy(duration: 0.25)) {
                _ = viewModel.reshuffleRemaining(tasks: allTasks, from: anchor, in: modelContext)
            }
        }
        viewModel.syncWidgetSnapshots(from: allTasks)
    }
}