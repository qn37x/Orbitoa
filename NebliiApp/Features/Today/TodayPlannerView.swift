import SwiftData
import SwiftUI

private enum TodayPlannerModal: Identifiable {
    case dailyBrief
    case remainingTasks
    case exploreRoutines
    case fullComposer(QuickAddDraftPayload)
    case scheduleTask(NebliiTask)
    case taskQuickAction(NebliiTask)
    case editTask(NebliiTask)

    var id: String {
        switch self {
        case .dailyBrief: return "dailyBrief"
        case .remainingTasks: return "remainingTasks"
        case .exploreRoutines: return "exploreRoutines"
        case let .fullComposer(payload): return "fullComposer-\(payload.id.uuidString)"
        case let .scheduleTask(task): return "scheduleTask-\(task.id.uuidString)"
        case let .taskQuickAction(task): return "taskQuickAction-\(task.id.uuidString)"
        case let .editTask(task): return "editTask-\(task.id.uuidString)"
        }
    }
}

/// Primary visual Calendar planner supporting List and Timeline grouping modes on pure-black OLED.
@MainActor
public struct TodayPlannerView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \NebliiTask.sortOrder) private var allTasks: [NebliiTask]
    @Query(sort: \TaskList.sortOrder) private var taskLists: [TaskList]
    @Query private var profiles: [UserProfile]

    @AppStorage("neblii.today.groupingMode") private var storedGroupingMode: TodayGroupingMode = .list
    @AppStorage("neblii.today.sortOption") private var storedSortOption: TaskSortOption = .chronological
    @AppStorage("neblii.today.showCompleted") private var storedShowCompleted = true
    @State private var hasRestoredPreferences = false
    @State private var viewModel: TodayPlannerViewModel
    @State private var activeModal: TodayPlannerModal?
    @State private var inlineQuickAddSection: TimeOfDaySection?
    @State private var pendingFullComposer: QuickAddDraftPayload?
    @State private var pendingEditTask: NebliiTask?
    @State private var pendingScheduleTask: NebliiTask?
    @State private var shouldOpenMoodAfterDismiss = false

    private let onAddTask: () -> Void
    private let onSelectTask: (NebliiTask) -> Void
    private let onStartFocus: (NebliiTask) -> Void
    private let onOpenSettings: () -> Void
    private let onExploreRoutines: () -> Void
    private let onLogMood: () -> Void

    public init(
        viewModel: TodayPlannerViewModel? = nil,
        onAddTask: @escaping () -> Void = {},
        onSelectTask: @escaping (NebliiTask) -> Void = { _ in },
        onStartFocus: @escaping (NebliiTask) -> Void = { _ in },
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
    private var dayTasksForBrief: [NebliiTask] { calendarSections.flatMap(\.tasks) }
    private var incompleteDayTasks: [NebliiTask] { dayTasksForBrief.filter { !$0.isCompleted } }

    public var body: some View {
        VStack(spacing: NebliiSpacing.sm) {
            TodayPlannerHeaderView(
                dayTitle: viewModel.selectedDayTitle,
                monthYearTitle: viewModel.selectedShortMonthYearTitle,
                selectedDate: viewModel.selectedDate,
                weekDays: viewModel.weekDays(),
                onSelectDay: { viewModel.selectDate($0) },
                onPreviousWeek: { viewModel.goToPreviousWeek() },
                onNextWeek: { viewModel.goToNextWeek() }
            )
            .padding(.horizontal, NebliiSpacing.md)
            .padding(.top, NebliiSpacing.xxs)

            if let message = viewModel.statusMessage {
                statusBanner(message: message)
                    .padding(.horizontal, NebliiSpacing.md)
                    .nebliiAutoDismiss(id: message, after: .seconds(3.5)) {
                        viewModel.statusMessage = nil
                    }
            }

            plannerList
        }
        .background(NebliiColor.canvas.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            TodayPlannerToolbarContent(
                streakDays: streakDays,
                completedCount: completedCount,
                sortOption: viewModel.sortOption,
                groupingMode: viewModel.groupingMode,
                showCompleted: viewModel.showCompleted,
                onJumpToToday: { jumpToToday() },
                onAddTask: { presentQuickAdd(for: .anytime) },
                onSelectSort: { viewModel.sortOption = $0 },
                onSelectGrouping: { viewModel.groupingMode = $0 },
                onDailyBrief: { activeModal = .dailyBrief },
                onReshuffle: { activeModal = .remainingTasks },
                onExploreRoutines: { activeModal = .exploreRoutines },
                onLogMood: onLogMood,
                onToggleShowCompleted: { viewModel.showCompleted.toggle() },
                onOpenSettings: onOpenSettings
            )
        }
        .onAppear {
            if !hasRestoredPreferences {
                viewModel.groupingMode = storedGroupingMode
                viewModel.sortOption = storedSortOption
                viewModel.showCompleted = storedShowCompleted
                hasRestoredPreferences = true
            }
            viewModel.syncWidgetSnapshots(from: allTasks)
            AppBlockingStore.shared.syncUnlockStatus(
                completedTodayCount: AppBlockingEngine.completedTasksToday(from: allTasks)
            )
        }
        .onChange(of: viewModel.groupingMode) { _, newValue in storedGroupingMode = newValue }
        .onChange(of: viewModel.sortOption) { _, newValue in storedSortOption = newValue }
        .onChange(of: viewModel.showCompleted) { _, newValue in storedShowCompleted = newValue }
        .onChange(of: viewModel.selectedDate) { viewModel.syncWidgetSnapshots(from: allTasks) }
        .onChange(of: allTasks.map(\.id)) { viewModel.syncWidgetSnapshots(from: allTasks) }
        .onChange(of: completedCount) {
            AppBlockingStore.shared.syncUnlockStatus(
                completedTodayCount: AppBlockingEngine.completedTasksToday(from: allTasks)
            )
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { inlineQuickAddBar }
        .sheet(item: $activeModal, onDismiss: handleModalDismissal) { modal in
            modalContent(for: modal)
        }
    }
}

private extension TodayPlannerView {
    @ViewBuilder
    func modalContent(for modal: TodayPlannerModal) -> some View {
        switch modal {
        case .dailyBrief:
            TodayDailyBriefSheet(
                dayTitle: viewModel.selectedDayTitle,
                monthYearTitle: viewModel.selectedShortMonthYearTitle,
                tasks: dayTasksForBrief,
                onStartFocus: onStartFocus,
                onLogMood: { shouldOpenMoodAfterDismiss = true }
            )
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)

        case .remainingTasks:
            RemainingTasksSheetView(
                tasks: incompleteDayTasks,
                referenceDate: viewModel.selectedDate,
                calendar: viewModel.calendar
            ) { selectedTasks, targetDate, targetSection in
                viewModel.moveTasks(selectedTasks, toDate: targetDate, section: targetSection, in: modelContext)
                viewModel.syncWidgetSnapshots(from: allTasks)
            }
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)

        case .exploreRoutines:
            ExploreRoutinesSheetView(
                selectedDate: viewModel.selectedDate,
                dayTitle: viewModel.selectedDayTitle
            ) {
                viewModel.syncWidgetSnapshots(from: allTasks)
            }
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)

        case let .fullComposer(payload):
            TaskComposerView(
                defaultSection: payload.section,
                defaultDate: payload.date,
                defaultRepeatRule: payload.repeatRule,
                initialTitle: payload.title,
                mode: .calendar
            ) { _ in
                viewModel.syncWidgetSnapshots(from: allTasks)
            }

        case let .scheduleTask(task):
            scheduleTaskModal(for: task)

        case let .taskQuickAction(task):
            taskQuickActionModal(for: task)

        case let .editTask(task):
            TaskComposerView(editingTask: task, mode: .calendar) { _ in
                viewModel.syncWidgetSnapshots(from: allTasks)
            }
        }
    }
    func scheduleTaskModal(for task: NebliiTask) -> some View {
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
    func taskQuickActionModal(for task: NebliiTask) -> some View {
        TaskQuickActionSheet(
            task: task,
            lists: taskLists,
            onEdit: { pendingEditTask = task },
            onMoveToList: { targetListID in
                task.listID = targetListID
                modelContext.nebliiSave(operation: "TodayPlannerView.moveToList")
            },
            onStartTask: { onStartFocus(task) },
            onSkipTask: {
                viewModel.moveToTomorrow(task, in: modelContext)
                viewModel.syncWidgetSnapshots(from: allTasks)
            },
            onSchedule: { pendingScheduleTask = task }
        )
    }

    func handleModalDismissal() {
        if let payload = pendingFullComposer {
            pendingFullComposer = nil
            activeModal = .fullComposer(payload)
            return
        }
        if let task = pendingEditTask {
            pendingEditTask = nil
            activeModal = .editTask(task)
            return
        }
        if let task = pendingScheduleTask {
            pendingScheduleTask = nil
            activeModal = .scheduleTask(task)
            return
        }
        if shouldOpenMoodAfterDismiss {
            shouldOpenMoodAfterDismiss = false
            onLogMood()
        }
    }

    @ViewBuilder
    var plannerList: some View {
        if viewModel.groupingMode == .dayRing {
            TodayDayRingView(
                selectedDate: viewModel.selectedDate,
                tasks: dayTasksForBrief,
                use24Hour: use24Hour,
                onToggleComplete: {
                    viewModel.toggleCompletion(for: $0, in: modelContext)
                    viewModel.syncWidgetSnapshots(from: allTasks)
                },
                onSelectTask: { activeModal = .taskQuickAction($0) },
                onStartFocus: onStartFocus,
                onQuickAdd: { presentQuickAdd(for: $0) }
            )
        } else {
            List {
                ForEach(calendarSections) { group in
                    sectionBlock(for: group)
                    if viewModel.groupingMode == .timeline { timelineGap(after: group.section) }
                }
            }
            .listStyle(.plain).scrollContentBackground(.hidden).scrollDismissesKeyboard(.interactively)
        }
    }

    @ViewBuilder
    var inlineQuickAddBar: some View {
        if let section = inlineQuickAddSection {
            QuickAddTaskBarSheet(
                defaultSection: section,
                selectedDate: viewModel.selectedDate,
                onTaskCreated: { _ in
                    viewModel.syncWidgetSnapshots(from: allTasks)
                },
                onPromoteToComposer: { payload in
                    inlineQuickAddSection = nil
                    activeModal = .fullComposer(payload)
                },
                onDismiss: {
                    inlineQuickAddSection = nil
                }
            )
            .id(section)
        }
    }

    @ViewBuilder
    func sectionBlock(for group: TodaySectionGroup) -> some View {
        let showHeaderPlus = !(group.section == .anytime && group.tasks.isEmpty)
        HStack {
            NebliiSectionPillHeader(
                title: group.section.calendarDisplayTitle,
                count: group.tasks.count,
                systemImage: group.section.systemImage,
                isExpanded: viewModel.isSectionExpanded(group.section),
                tintSurface: pillSurface(for: group.section),
                iconTint: NebliiColor.warmCream
            ) {
                viewModel.toggleSection(group.section)
            }

            Spacer()

            if showHeaderPlus {
                warmCreamPlusButton(label: "Add task to \(group.section.calendarDisplayTitle)") {
                    presentQuickAdd(for: group.section)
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
                .onMove { source, destination in
                    if viewModel.reorderTasks(
                        in: group, fromOffsets: source, toOffset: destination, allTasks: allTasks, in: modelContext
                    ) {
                        NebliiHaptics.selection()
                        viewModel.syncWidgetSnapshots(from: allTasks)
                    }
                }
            }
        }
    }

    var emptyAnytimeRow: some View {
        let isTimeline = viewModel.groupingMode == .timeline
        return Button { presentQuickAdd(for: .anytime) } label: {
            HStack(spacing: isTimeline ? 16 : 8) {
                if isTimeline {
                    Circle()
                        .fill(NebliiColor.tertiaryInk.opacity(0.65))
                        .frame(width: 7, height: 7)
                        .padding(.leading, 8)
                }
                Text(isTimeline ? "Add a task for anytime" : "Anytime today works")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(NebliiColor.secondaryInk)
                Spacer()
                Image(systemName: "plus")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(NebliiColor.cosmicLatteInk)
                    .frame(width: 28, height: 28)
                    .background(NebliiColor.cosmicLatte, in: Circle())
            }
            .padding(.horizontal, isTimeline ? 0 : NebliiSpacing.md)
            .padding(.vertical, isTimeline ? 8 : 0)
            .frame(minHeight: isTimeline ? 44 : 54)
            .overlay {
                if !isTimeline {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(NebliiColor.divider, style: StrokeStyle(lineWidth: 1.2, dash: [7, 6]))
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isTimeline ? "Add a task for anytime" : "Anytime today works, add task")
    }

    @ViewBuilder
    func timelineGap(after section: TimeOfDaySection) -> some View {
        if section == .morning || section == .day {
            TodayTimelineGapRow(
                startLabel: section == .morning ? "12:00 AM" : "12:00 PM",
                endLabel: section == .morning ? "12:00 PM" : "6:00 PM",
                durationSummary: section == .morning ? "12h" : "6h",
                onAddTask: { presentQuickAdd(for: section) }
            )
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 12))
        }
    }

    func warmCreamPlusButton(label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: "plus")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(NebliiColor.cosmicLatteInk)
                .frame(width: 28, height: 28)
                .background(NebliiColor.cosmicLatte, in: Circle())
        }
        .buttonStyle(.plain)
        .frame(width: 44, height: 44)
        .contentShape(Rectangle())
        .accessibilityLabel(label)
    }

    func pillSurface(for section: TimeOfDaySection) -> Color {
        switch section {
        case .anytime: return NebliiColor.anytimePillSurface
        case .morning: return NebliiColor.morningPillSurface
        case .day: return NebliiColor.afternoonPillSurface
        case .evening: return NebliiColor.eveningPillSurface
        }
    }

    func taskRow(for task: NebliiTask) -> some View {
        TodayTaskRowView(
            task: task,
            use24Hour: use24Hour,
            layoutMode: viewModel.groupingMode,
            onToggleComplete: {
                viewModel.toggleCompletion(for: task, in: modelContext)
                viewModel.syncWidgetSnapshots(from: allTasks)
                if task.isCompleted {
                    NebliiHaptics.success()
                } else {
                    NebliiHaptics.lightImpact()
                }
            },
            onSelect: { activeModal = .taskQuickAction(task) },
            onStartFocus: { onStartFocus(task) },
            onMoveSection: { section in
                viewModel.moveTask(task, toSection: section, in: modelContext)
                viewModel.syncWidgetSnapshots(from: allTasks)
            },
            onMoveToTomorrow: {
                viewModel.moveToTomorrow(task, in: modelContext)
                viewModel.syncWidgetSnapshots(from: allTasks)
            },
            onReschedule: { activeModal = .scheduleTask(task) }
        )
    }

    func statusBanner(message: String) -> some View {
        HStack(spacing: NebliiSpacing.xs) {
            Image(systemName: "sparkles").font(.caption.weight(.bold))
                .foregroundStyle(NebliiColor.warmCream).accessibilityHidden(true)
            Text(message).font(NebliiTypography.caption).foregroundStyle(NebliiColor.primaryInk)
            Spacer()
            Button { viewModel.statusMessage = nil } label: {
                Image(systemName: "xmark").font(.caption2.weight(.bold))
                    .foregroundStyle(NebliiColor.secondaryInk).frame(width: 44, height: 44)
            }
            .buttonStyle(.plain).accessibilityLabel("Dismiss message")
        }
        .padding(.leading, NebliiSpacing.md).padding(.trailing, NebliiSpacing.xxs)
        .background(NebliiColor.oledElevated, in: Capsule())
        .overlay(Capsule().strokeBorder(NebliiColor.divider, lineWidth: 1))
    }

    func presentQuickAdd(for section: TimeOfDaySection) {
        if reduceMotion { inlineQuickAddSection = section } else {
            withAnimation(.snappy(duration: 0.2)) { inlineQuickAddSection = section }
        }
    }

    func jumpToToday() {
        if reduceMotion { viewModel.goToToday() } else {
            withAnimation(.snappy(duration: 0.22)) { viewModel.goToToday() }
        }
    }
}
