import SwiftData
import SwiftUI

/// Primary visual day planner matching Orbitoa's OLED Today timeline and week strip.
@MainActor
public struct TodayPlannerView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \OrbitoaTask.sortOrder) private var allTasks: [OrbitoaTask]
    @Query private var profiles: [UserProfile]

    @State private var viewModel: TodayPlannerViewModel
    @State private var taskToSchedule: OrbitoaTask?

    private let onAddTask: () -> Void
    private let onSelectTask: (OrbitoaTask) -> Void
    private let onStartFocus: (OrbitoaTask) -> Void
    private let onOpenSettings: () -> Void

    public init(
        viewModel: TodayPlannerViewModel? = nil,
        onAddTask: @escaping () -> Void = {},
        onSelectTask: @escaping (OrbitoaTask) -> Void = { _ in },
        onStartFocus: @escaping (OrbitoaTask) -> Void = { _ in },
        onOpenSettings: @escaping () -> Void = {}
    ) {
        _viewModel = State(initialValue: viewModel ?? TodayPlannerViewModel())
        self.onAddTask = onAddTask
        self.onSelectTask = onSelectTask
        self.onStartFocus = onStartFocus
        self.onOpenSettings = onOpenSettings
    }

    private var streakDays: Int { profiles.first?.currentStreakDays ?? 0 }
    private var use24Hour: Bool { profiles.first?.use24HourClock ?? false }
    private var sectionGroups: [TodaySectionGroup] { viewModel.groupedTasks(from: allTasks) }

    public var body: some View {
        VStack(spacing: OrbitoaSpacing.sm) {
            TodayPlannerHeaderView(
                dayTitle: viewModel.selectedDayTitle,
                monthYearTitle: viewModel.selectedMonthYearTitle,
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

            plannerContent
        }
        .background(OrbitoaColor.canvas.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            TodayPlannerToolbarContent(
                streakDays: streakDays,
                sortOption: viewModel.sortOption,
                showCompleted: viewModel.showCompleted,
                onJumpToToday: { jumpToToday() },
                onAddTask: onAddTask,
                onSelectSort: { viewModel.sortOption = $0 },
                onReshuffle: { performReshuffle() },
                onToggleShowCompleted: { viewModel.showCompleted.toggle() },
                onOpenSettings: onOpenSettings
            )
        }
        .onAppear { viewModel.syncWidgetSnapshots(from: allTasks) }
        .onChange(of: viewModel.selectedDate) { viewModel.syncWidgetSnapshots(from: allTasks) }
        .onChange(of: allTasks.map(\.id)) { viewModel.syncWidgetSnapshots(from: allTasks) }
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
    @ViewBuilder
    var plannerContent: some View {
        if sectionGroups.isEmpty {
            emptyDayState
        } else {
            List {
                ForEach(sectionGroups) { group in
                    sectionBlock(for: group)
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
        }
    }

    @ViewBuilder
    func sectionBlock(for group: TodaySectionGroup) -> some View {
        HStack {
            OrbitoaSectionPillHeader(
                title: group.section.displayTitle,
                count: group.tasks.count,
                systemImage: group.section.systemImage,
                isExpanded: viewModel.isSectionExpanded(group.section),
                tintSurface: pillSurface(for: group.section),
                iconTint: OrbitoaColor.warmCream
            ) {
                viewModel.toggleSection(group.section)
            }

            Spacer()

            Button(action: onAddTask) {
                Image(systemName: "plus")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(OrbitoaColor.secondaryInk)
                    .frame(width: 30, height: 30)
                    .background(OrbitoaColor.oledElevated, in: Circle())
            }
            .buttonStyle(.plain)
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
            .accessibilityLabel("Add task to \(group.section.displayTitle)")
        }
        .listRowSeparator(.hidden)
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 2, trailing: 12))

        if viewModel.isSectionExpanded(group.section) {
            ForEach(group.tasks) { task in
                taskRow(for: task)
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 4, trailing: 16))
            }
        }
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

    var emptyDayState: some View {
        ScrollView {
            VStack(spacing: OrbitoaSpacing.md) {
                OrbitoaOrbMascotView(mood: .happy, size: 64)

                Text("A calm open day")
                    .font(OrbitoaTypography.editorialHeadline)
                    .foregroundStyle(OrbitoaColor.primaryInk)

                Text("Nothing scheduled for \(viewModel.selectedDayTitle). Add a gentle task or reshuffle later.")
                    .font(OrbitoaTypography.cardSubtitle)
                    .foregroundStyle(OrbitoaColor.secondaryInk)
                    .multilineTextAlignment(.center)

                OrbitoaPrimaryButton(title: "Plan a task", trailingSystemImage: "plus", action: onAddTask)
            }
            .padding(OrbitoaSpacing.xl)
            .frame(maxWidth: .infinity)
            .orbitoaCardStyle()
            .padding(OrbitoaSpacing.md)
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