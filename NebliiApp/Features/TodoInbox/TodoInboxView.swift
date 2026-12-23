import SwiftData
import SwiftUI

private enum TodoQuickActionPendingStep {
    case edit(NebliiTask)
    case schedule(NebliiTask)
    case start(NebliiTask)
}

/// Refactored To-Do screen matching Screens 01–06 with multi-list switcher, overflow options, and Edit lists flow.
public struct TodoInboxView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query(sort: \NebliiTask.sortOrder) private var tasks: [NebliiTask]
    @Query(sort: \TaskList.sortOrder) private var lists: [TaskList]
    @Query private var profiles: [UserProfile]

    @State private var viewModel: TodoInboxViewModel
    @State private var isShowingNewListSheet = false
    @State private var isShowingEditLists = false
    @State private var editingList: TaskList?
    @State private var quickActionTask: NebliiTask?
    @State private var pendingQuickAction: TodoQuickActionPendingStep?
    @State private var editingTask: NebliiTask?
    @State private var schedulingTask: NebliiTask?
    @State private var listPendingDeletion: TaskList?
    @State private var categoryTargetTask: NebliiTask?
    @State private var customCategoryDraft = ""
    @AppStorage("neblii.todo.groupOption") private var groupOption: TodoGroupingOption = .none
    @AppStorage("neblii.todo.sortOption") private var todoSortOption: TodoSortOption = .manual
    @AppStorage("neblii.todo.showSuggestedTasks") private var showSuggestedTasks = true
    @AppStorage("neblii.todo.showTaskDuration") private var showTaskDuration = true
    @AppStorage("neblii.todo.includeCompleted") private var includeCompletedPref = false
    @AppStorage("neblii.todo.todoBucketExpanded") private var isTodoBucketExpanded = true
    @AppStorage("neblii.todo.doneBucketExpanded") private var isDoneBucketExpanded = false
    @State private var collapsedSectionKeys: Set<String> = []
    @State private var suggestionSeed = 0
    @State private var isShowingInlineQuickAdd = false
    @State private var quickAddTitle = ""
    @State private var quickAddDuration = 15
    @State private var quickAddListID: UUID?
    @State private var quickAddPriority: TaskPriority = .medium
    @State private var isShowingFullComposerSheet = false
    @State private var isQuickAddListening = false
    @State private var quickAddVoiceTask: Task<Void, Never>?

    private let onAddTask: () -> Void
    private let onSelectTask: (NebliiTask) -> Void
    private let onStartFocus: (NebliiTask) -> Void

    public init(
        viewModel: TodoInboxViewModel? = nil,
        onAddTask: @escaping () -> Void = {},
        onSelectTask: @escaping (NebliiTask) -> Void = { _ in },
        onStartFocus: @escaping (NebliiTask) -> Void = { _ in }
    ) {
        _viewModel = State(initialValue: viewModel ?? TodoInboxViewModel())
        self.onAddTask = onAddTask
        self.onSelectTask = onSelectTask
        self.onStartFocus = onStartFocus
    }

    public var body: some View {
        let sortedLists = viewModel.sortedLists(from: lists)
        let categories = viewModel.availableCategories(from: tasks, lists: sortedLists)
        let visibleTasks = viewModel.filteredTasks(from: tasks, todoSortOption: todoSortOption)

        mainScrollContent(sortedLists: sortedLists, categories: categories, visibleTasks: visibleTasks)
            .background(NebliiColor.canvas.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .task(id: viewModel.suggestionRequestKey(
                lists: sortedLists, tasks: tasks, showSuggestedTasks: showSuggestedTasks, seed: suggestionSeed
            )) {
                await viewModel.refreshSuggestedTasks(
                    lists: sortedLists, tasks: tasks, showSuggestedTasks: showSuggestedTasks, seed: suggestionSeed
                )
            }
            .toolbar {
                TodoInboxToolbarContent(
                    streakDays: profiles.first?.currentStreakDays ?? 0,
                    completedCount: tasks.filter(\.isCompleted).count,
                    groupOption: $groupOption,
                    sortOption: $todoSortOption,
                    includeCompleted: $viewModel.criteria.includeCompleted,
                    showSuggestedTasks: $showSuggestedTasks,
                    showTaskDuration: $showTaskDuration,
                    onEditLists: { isShowingEditLists = true },
                    onAddTask: { openInlineQuickAdd(priority: .medium) }
                )
            }
            .safeAreaInset(edge: .bottom, spacing: 0) { inlineQuickAddBar(sortedLists: sortedLists) }
            .overlay(alignment: .bottom) { undoOverlay }
            .sheet(isPresented: $isShowingNewListSheet) {
                TodoListEditorSheet(
                    viewModel: viewModel,
                    availableCategories: categories,
                    onSaved: { created in
                        if let created { animateChange { viewModel.selectList(created.id) } }
                    }
                )
            }
            .fullScreenCover(isPresented: $isShowingEditLists) {
                TodoEditListsView(
                    lists: sortedLists,
                    onAddList: {
                        isShowingEditLists = false
                        isShowingNewListSheet = true
                    },
                    onEditList: { list in
                        isShowingEditLists = false
                        editingList = list
                    },
                    onDeleteList: { listPendingDeletion = $0 },
                    onReorderLists: { reordered in
                        _ = viewModel.reorderLists(reordered, in: modelContext)
                    }
                )
            }
            .sheet(item: $editingList) { list in
                TodoListEditorSheet(
                    viewModel: viewModel,
                    editingList: list,
                    availableCategories: categories,
                    onDeleted: { editingList = nil }
                )
            }
            .sheet(isPresented: $isShowingFullComposerSheet) {
                TaskComposerView(
                    defaultSection: .anytime,
                    defaultListID: quickAddListID ?? viewModel.criteria.selectedListID,
                    defaultDurationMinutes: quickAddDuration,
                    defaultPriority: quickAddPriority,
                    initialTitle: quickAddTitle
                ) { _ in quickAddTitle = "" }
            }
            .sheet(item: $quickActionTask, onDismiss: handlePendingQuickAction) { task in
                quickActionSheet(for: task, sortedLists: sortedLists)
            }
            .sheet(item: $editingTask) { task in
                TaskComposerView(editingTask: task, mode: .todo) { _ in
                    editingTask = nil
                }
            }
            .sheet(item: $schedulingTask) { task in
                scheduleSheet(for: task)
            }
            .alert("Set Category", isPresented: isShowingCategoryAlert) {
                categoryAlertActions
            } message: {
                Text("Assign a category tag to organize and filter this to-do.")
            }
            .confirmationDialog(
                "Delete \"\(listPendingDeletion?.name ?? "List")\"?",
                isPresented: isShowingListDeleteConfirmation,
                titleVisibility: .visible
            ) {
                listDeleteDialogActions
            } message: {
                Text("Tasks inside this list will stay in your inbox without a list.")
            }
            .onAppear { viewModel.criteria.includeCompleted = includeCompletedPref }
            .onChange(of: viewModel.criteria.includeCompleted) { _, newValue in includeCompletedPref = newValue }
            .onDisappear { stopQuickAddVoice() }
    }
}

private extension TodoInboxView {
    @ViewBuilder
    func inlineQuickAddBar(sortedLists: [TaskList]) -> some View {
        if isShowingInlineQuickAdd {
            TodoInlineQuickAddBar(
                title: $quickAddTitle,
                selectedListID: $quickAddListID,
                durationMinutes: $quickAddDuration,
                lists: sortedLists,
                isListeningVoice: isQuickAddListening,
                onOpenFullComposer: {
                    stopQuickAddVoice()
                    isShowingInlineQuickAdd = false
                    isShowingFullComposerSheet = true
                },
                onToggleVoice: toggleQuickAddVoice,
                onSave: commitInlineQuickAdd,
                onDismiss: dismissInlineQuickAdd
            )
        }
    }
    func mainScrollContent(
        sortedLists: [TaskList],
        categories: [String],
        visibleTasks: [NebliiTask]
    ) -> some View {
        let listNamesByID = Dictionary(uniqueKeysWithValues: sortedLists.map { ($0.id, $0.name) })
        let activeListName = viewModel.criteria.selectedListID.flatMap { listNamesByID[$0] }

        return ScrollView {
            VStack(alignment: .leading, spacing: NebliiSpacing.md) {
                TodoListsHeaderBar(
                    lists: sortedLists,
                    selectedListID: viewModel.criteria.selectedListID,
                    onSelectList: { listID in animateChange { viewModel.selectList(listID) } },
                    onAddList: { isShowingNewListSheet = true },
                    onEditList: { editingList = $0 },
                    onDeleteList: { listPendingDeletion = $0 }
                )

                TodoActiveFiltersBar(
                    selectedListName: activeListName,
                    selectedCategory: TodoOrganizationEngine.normalizedNonEmpty(viewModel.criteria.selectedCategory),
                    onClearList: { animateChange { viewModel.selectList(nil) } },
                    onClearCategory: { animateChange { viewModel.selectCategory(nil) } }
                )

                TodoInboxTaskSectionsView(
                    groupOption: groupOption,
                    visibleTasks: visibleTasks,
                    sortedLists: sortedLists,
                    categories: categories,
                    listNamesByID: listNamesByID,
                    activeListLabel: activeListName ?? "TO-DO",
                    showTaskDuration: showTaskDuration,
                    collapsedSectionKeys: collapsedSectionKeys,
                    isTodoBucketExpanded: isTodoBucketExpanded,
                    isDoneBucketExpanded: isDoneBucketExpanded,
                    onToggleSection: toggleSectionKey,
                    onToggleTodoBucket: { animateChange { isTodoBucketExpanded.toggle() } },
                    onToggleDoneBucket: { animateChange { isDoneBucketExpanded.toggle() } },
                    onQuickAdd: openInlineQuickAdd,
                    onToggleComplete: { viewModel.toggleTaskCompletion($0, in: modelContext) },
                    onEdit: { task in
                        onSelectTask(task)
                        quickActionTask = task
                    },
                    onMoveToList: { task, targetListID in
                        animateChange { viewModel.moveTask(task, toListID: targetListID, in: modelContext) }
                    },
                    onAssignCategory: { task, category in
                        animateChange { viewModel.assignCategory(category, to: task, in: modelContext) }
                    },
                    onRequestCustomCategory: { task in
                        customCategoryDraft = task.categoryName ?? ""
                        categoryTargetTask = task
                    },
                    onStartFocus: onStartFocus,
                    onDelete: { task in
                        animateChange { viewModel.deleteTask(task, in: modelContext) }
                        viewModel.syncWidgetSnapshots(from: tasks)
                    },
                    onDropToPriority: { id, priority in
                        performDrop { viewModel.dropTask(id: id, in: tasks, toPriority: priority, in: modelContext) }
                    },
                    onDropToTaskSize: { id, bucket in
                        performDrop { viewModel.dropTask(id: id, in: tasks, toSizeBucket: bucket, in: modelContext) }
                    },
                    onDropToEisenhower: { id, quadrant in
                        performDrop { viewModel.dropTask(id: id, in: tasks, toEisenhowerQuadrant: quadrant, in: modelContext) }
                    },
                    onReorderTask: { draggedID, targetID, sectionTasks, targetGroup in
                        let moved = performDrop {
                            viewModel.moveAndReorderTask(
                                draggedID: draggedID, onto: targetID, within: sectionTasks,
                                targetGroup: targetGroup, allTasks: tasks, in: modelContext
                            )
                        }
                        if moved { todoSortOption = .manual }
                        return moved
                    }
                )

                if showSuggestedTasks && (viewModel.isLoadingSuggestions || !viewModel.suggestedTasks.isEmpty) {
                    TodoSuggestedTasksSection(
                        suggestions: viewModel.suggestedTasks,
                        selectedListName: viewModel.selectedListName(in: sortedLists),
                        showDuration: showTaskDuration,
                        isLoading: viewModel.isLoadingSuggestions,
                        onRefresh: { animateChange { suggestionSeed += 1 } },
                        onAddSuggestion: { addSuggestedTask($0) }
                    )
                }
            }
            .padding(.horizontal, NebliiSpacing.md)
            .padding(.vertical, NebliiSpacing.sm)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    func openInlineQuickAdd(priority: TaskPriority) {
        quickAddPriority = priority
        quickAddListID = viewModel.criteria.selectedListID
        quickAddDuration = 15
        animateChange { isShowingInlineQuickAdd = true }
    }
    func dismissInlineQuickAdd() {
        stopQuickAddVoice()
        animateChange { isShowingInlineQuickAdd = false }
    }
    func commitInlineQuickAdd() {
        stopQuickAddVoice()
        let trimmed = quickAddTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            dismissInlineQuickAdd()
            return
        }
        let style = TaskBreakdownEngine.inferVisualStyle(forTitle: trimmed)
        let task = NebliiTask(
            title: trimmed,
            emoji: style.emoji,
            badgeColor: style.color,
            section: .anytime,
            priority: quickAddPriority,
            durationMinutes: quickAddDuration,
            listID: quickAddListID,
            categoryName: viewModel.criteria.selectedCategory
        )
        modelContext.insert(task)
        modelContext.nebliiSave(operation: "TodoInboxView")
        NebliiHaptics.success()
        viewModel.syncWidgetSnapshots(from: tasks)
        quickAddTitle = ""
        animateChange { isShowingInlineQuickAdd = false }
    }
    func performDrop(_ action: () -> Bool) -> Bool {
        var moved = false
        animateChange { moved = action() }
        if moved {
            viewModel.syncWidgetSnapshots(from: tasks)
        }
        return moved
    }
    func toggleQuickAddVoice() {
        if isQuickAddListening {
            stopQuickAddVoice()
            return
        }
        isQuickAddListening = true
        let client = LiveTaskVoiceCaptureClient()
        quickAddVoiceTask = Task { @MainActor in
            let authorized = await client.requestAuthorization()
            guard authorized, !Task.isCancelled else {
                isQuickAddListening = false
                return
            }
            _ = try? await client.streamLiveTranscript(localeIdentifier: nil) { partial in
                Task { @MainActor in
                    guard isQuickAddListening else { return }
                    quickAddTitle = partial
                }
            }
            isQuickAddListening = false
        }
    }
    func stopQuickAddVoice() {
        quickAddVoiceTask?.cancel()
        quickAddVoiceTask = nil
        isQuickAddListening = false
    }
    func addSuggestedTask(_ suggestion: TodoSuggestedTask) {
        let task = NebliiTask(
            title: suggestion.title,
            emoji: suggestion.emoji,
            badgeColor: suggestion.badgeColor,
            section: .anytime,
            priority: suggestion.priority,
            durationMinutes: suggestion.durationMinutes,
            listID: viewModel.criteria.selectedListID,
            categoryName: viewModel.criteria.selectedCategory
        )
        modelContext.insert(task)
        modelContext.nebliiSave(operation: "TodoInboxView")
        animateChange { viewModel.removeSuggestedTask(id: suggestion.id) }
    }
    func toggleSectionKey(_ key: String) {
        animateChange {
            if collapsedSectionKeys.contains(key) {
                collapsedSectionKeys.remove(key)
            } else {
                collapsedSectionKeys.insert(key)
            }
        }
    }

    @ViewBuilder
    var undoOverlay: some View {
        if let deleted = viewModel.recentlyDeletedTask, !isShowingInlineQuickAdd {
            TodoUndoDeletionBanner(
                deletedTitle: deleted.title,
                onUndo: { animateChange { _ = viewModel.restoreLastDeletedTask(in: modelContext) } },
                onDismiss: { animateChange { viewModel.dismissUndoBanner() } }
            )
            .nebliiAutoDismiss(id: deleted.title, after: .seconds(5.0)) {
                viewModel.dismissUndoBanner()
            }
        }
    }
    func quickActionSheet(for task: NebliiTask, sortedLists: [TaskList]) -> some View {
        TaskQuickActionSheet(
            task: task,
            lists: sortedLists,
            onEdit: { pendingQuickAction = .edit(task) },
            onMoveToList: { targetListID in
                animateChange { viewModel.moveTask(task, toListID: targetListID, in: modelContext) }
            },
            onStartTask: { pendingQuickAction = .start(task) },
            onSkipTask: { skipTaskFromInbox(task) },
            onSchedule: { pendingQuickAction = .schedule(task) }
        )
    }
    func handlePendingQuickAction() {
        guard let action = pendingQuickAction else { return }
        pendingQuickAction = nil
        switch action {
        case .edit(let task):
            editingTask = task
        case .schedule(let task):
            schedulingTask = task
        case .start(let task):
            onStartFocus(task)
        }
    }

    func scheduleSheet(for task: NebliiTask) -> some View {
        TodayScheduleSheet(
            task: task,
            initialDate: task.scheduledDate ?? Date(),
            onSaveSchedule: { chosenDate, chosenStartTime in
                task.reschedule(to: chosenDate, startTime: chosenStartTime)
                try? modelContext.save()
            },
            onMoveToAnytime: {
                task.reschedule(to: nil, startTime: nil, section: .anytime)
                try? modelContext.save()
            }
        )
        .presentationDetents([.medium, .large])
    }

    func skipTaskFromInbox(_ task: NebliiTask) {
        let nextOrder = (tasks.map(\.sortOrder).max() ?? 0) + 1
        task.sortOrder = nextOrder
        if task.isScheduled {
            let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: Date()) ?? Date()
            task.reschedule(to: tomorrow, startTime: nil, section: task.section)
        }
        try? modelContext.save()
    }

    @ViewBuilder
    var categoryAlertActions: some View {
        TextField("Category name", text: $customCategoryDraft)
        Button("Save") {
            if let target = categoryTargetTask {
                viewModel.assignCategory(customCategoryDraft, to: target, in: modelContext)
            }
            categoryTargetTask = nil
            customCategoryDraft = ""
        }
        Button("Cancel", role: .cancel) {
            categoryTargetTask = nil
            customCategoryDraft = ""
        }
    }

    @ViewBuilder
    var listDeleteDialogActions: some View {
        Button("Delete List", role: .destructive) {
            if let target = listPendingDeletion { viewModel.deleteList(target, in: modelContext) }
            listPendingDeletion = nil
        }
        Button("Cancel", role: .cancel) { listPendingDeletion = nil }
    }

    var isShowingCategoryAlert: Binding<Bool> {
        Binding(
            get: { categoryTargetTask != nil },
            set: { if !$0 { categoryTargetTask = nil; customCategoryDraft = "" } }
        )
    }

    var isShowingListDeleteConfirmation: Binding<Bool> {
        Binding(
            get: { listPendingDeletion != nil },
            set: { if !$0 { listPendingDeletion = nil } }
        )
    }

    func animateChange(_ action: () -> Void) {
        if reduceMotion { action() } else { withAnimation(.snappy(duration: 0.24)) { action() } }
    }
}

#Preview("To-do Inbox") {
    let config = ModelConfiguration(isStoredInMemoryOnly: true, groupContainer: .none, cloudKitDatabase: .none)
    if let container = try? ModelContainer(
        for: NebliiTask.self, SubTask.self, TaskList.self, UserProfile.self, configurations: config
    ) {
        NavigationStack { TodoInboxView() }
            .modelContainer(container)
            .preferredColorScheme(.dark)
    }
}
