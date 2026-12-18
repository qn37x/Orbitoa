import SwiftData
import SwiftUI

/// Main To-Do Inbox screen featuring pure-black OLED priority groups, dashed quick-add slots, and suggested tasks.
public struct TodoInboxView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query(sort: \OrbitoaTask.sortOrder) private var tasks: [OrbitoaTask]
    @Query(sort: \TaskList.sortOrder) private var lists: [TaskList]
    @Query private var profiles: [UserProfile]

    @State private var viewModel: TodoInboxViewModel
    @State private var isShowingNewListSheet = false
    @State private var editingList: TaskList?
    @State private var editingTask: OrbitoaTask?
    @State private var listPendingDeletion: TaskList?
    @State private var categoryTargetTask: OrbitoaTask?
    @State private var customCategoryDraft = ""
    @State private var collapsedPriorities: Set<TaskPriority> = []
    @State private var isTodoBucketExpanded = true
    @State private var suggestionSeed = 0

    private let onAddTask: () -> Void
    private let onSelectTask: (OrbitoaTask) -> Void
    private let onStartFocus: (OrbitoaTask) -> Void

    public init(
        viewModel: TodoInboxViewModel? = nil,
        onAddTask: @escaping () -> Void = {},
        onSelectTask: @escaping (OrbitoaTask) -> Void = { _ in },
        onStartFocus: @escaping (OrbitoaTask) -> Void = { _ in }
    ) {
        _viewModel = State(initialValue: viewModel ?? TodoInboxViewModel())
        self.onAddTask = onAddTask
        self.onSelectTask = onSelectTask
        self.onStartFocus = onStartFocus
    }

    public var body: some View {
        let sortedLists = viewModel.sortedLists(from: lists)
        let categories = viewModel.availableCategories(from: tasks, lists: sortedLists)
        let visibleTasks = viewModel.filteredTasks(from: tasks)

        mainScrollContent(sortedLists: sortedLists, categories: categories, visibleTasks: visibleTasks)
            .background(OrbitoaColor.canvas.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                TodoInboxToolbarContent(
                    streakDays: profiles.first?.currentStreakDays ?? 0,
                    sortedLists: sortedLists,
                    categories: categories,
                    selectedListID: viewModel.criteria.selectedListID,
                    selectedCategory: viewModel.criteria.selectedCategory,
                    sortOption: $viewModel.criteria.sortOption,
                    includeCompleted: $viewModel.criteria.includeCompleted,
                    onNewList: { isShowingNewListSheet = true },
                    onSelectList: { listID in animateChange { viewModel.selectList(listID) } },
                    onSelectCategory: { category in animateChange { viewModel.selectCategory(category) } },
                    onAddTask: onAddTask
                )
            }
            .overlay(alignment: .bottom) { undoOverlay }
            .sheet(isPresented: $isShowingNewListSheet) {
                TodoListEditorSheet(viewModel: viewModel, availableCategories: categories)
            }
            .sheet(item: $editingList) { list in
                TodoListEditorSheet(
                    viewModel: viewModel,
                    editingList: list,
                    availableCategories: categories,
                    onDeleted: { editingList = nil }
                )
            }
            .sheet(item: $editingTask) { task in
                detailSheet(for: task, sortedLists: sortedLists, categories: categories)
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
    }
}

private extension TodoInboxView {
    func mainScrollContent(
        sortedLists: [TaskList],
        categories: [String],
        visibleTasks: [OrbitoaTask]
    ) -> some View {
        let listNamesByID = Dictionary(uniqueKeysWithValues: sortedLists.map { ($0.id, $0.name) })
        let activeListName = viewModel.criteria.selectedListID.flatMap { listNamesByID[$0] }

        return ScrollView {
            VStack(alignment: .leading, spacing: OrbitoaSpacing.md) {
                Text(activeListName ?? "To-do")
                    .font(OrbitoaTypography.displayTitle)
                    .foregroundStyle(OrbitoaColor.primaryInk)

                searchBar

                TodoActiveFiltersBar(
                    selectedListName: activeListName,
                    selectedCategory: TodoOrganizationEngine.normalizedNonEmpty(viewModel.criteria.selectedCategory),
                    onClearList: { animateChange { viewModel.selectList(nil) } },
                    onClearCategory: { animateChange { viewModel.selectCategory(nil) } }
                )

                if visibleTasks.isEmpty && hasActiveFilters {
                    TodoEmptyInboxCard(
                        hasActiveFilters: true,
                        onClearFilters: { animateChange { viewModel.clearFilters() } },
                        onAddTask: onAddTask
                    )
                } else {
                    prioritySections(
                        visibleTasks: visibleTasks,
                        sortedLists: sortedLists,
                        categories: categories,
                        listNamesByID: listNamesByID
                    )
                }

                if viewModel.criteria.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    TodoSuggestedTasksSection(
                        suggestions: displayedSuggestions,
                        onRefresh: { animateChange { suggestionSeed += 1 } },
                        onAddSuggestion: { addSuggestedTask($0) }
                    )
                }
            }
            .padding(.horizontal, OrbitoaSpacing.md)
            .padding(.vertical, OrbitoaSpacing.sm)
        }
    }

    func prioritySections(
        visibleTasks: [OrbitoaTask],
        sortedLists: [TaskList],
        categories: [String],
        listNamesByID: [UUID: String]
    ) -> some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.md) {
            ForEach(TodoPriorityBucketDescriptor.all) { bucket in
                priorityBlock(
                    bucket: bucket,
                    sectionTasks: visibleTasks.filter { $0.priority == bucket.priority },
                    sortedLists: sortedLists,
                    categories: categories,
                    listNamesByID: listNamesByID
                )
            }

            VStack(alignment: .leading, spacing: OrbitoaSpacing.xs) {
                TodoPrioritySectionHeader(
                    title: "TO-DO",
                    count: nil,
                    systemImage: nil,
                    surfaceColor: OrbitoaColor.oledElevated,
                    inkColor: OrbitoaColor.primaryInk,
                    isExpanded: isTodoBucketExpanded,
                    onToggle: { animateChange { isTodoBucketExpanded.toggle() } },
                    onAdd: nil
                )
                if isTodoBucketExpanded {
                    TodoDashedPlaceholderRow(placeholder: "Add it to your list", onTap: onAddTask)
                }
            }
        }
    }

    @ViewBuilder
    func priorityBlock(
        bucket: TodoPriorityBucketDescriptor,
        sectionTasks: [OrbitoaTask],
        sortedLists: [TaskList],
        categories: [String],
        listNamesByID: [UUID: String]
    ) -> some View {
        let isExpanded = !collapsedPriorities.contains(bucket.priority)
        VStack(alignment: .leading, spacing: OrbitoaSpacing.xs) {
            TodoPrioritySectionHeader(
                title: bucket.title,
                count: sectionTasks.count,
                systemImage: bucket.icon,
                surfaceColor: bucket.surface,
                inkColor: bucket.ink,
                isExpanded: isExpanded,
                onToggle: { togglePrioritySection(bucket.priority) },
                onAdd: onAddTask
            )

            if isExpanded {
                if sectionTasks.isEmpty {
                    TodoDashedPlaceholderRow(placeholder: bucket.placeholder, onTap: onAddTask)
                } else {
                    LazyVStack(spacing: OrbitoaSpacing.xs) {
                        ForEach(sectionTasks) { task in
                            taskCard(
                                for: task,
                                sortedLists: sortedLists,
                                categories: categories,
                                listNamesByID: listNamesByID
                            )
                        }
                    }
                }
            }
        }
    }

    func taskCard(
        for task: OrbitoaTask,
        sortedLists: [TaskList],
        categories: [String],
        listNamesByID: [UUID: String]
    ) -> some View {
        TodoTaskRowCard(
            task: task,
            listName: task.listID.flatMap { listNamesByID[$0] },
            lists: sortedLists,
            categories: categories,
            onToggleComplete: { viewModel.toggleTaskCompletion(task, in: modelContext) },
            onEdit: {
                onSelectTask(task)
                editingTask = task
            },
            onMoveToList: { targetListID in
                animateChange { viewModel.moveTask(task, toListID: targetListID, in: modelContext) }
            },
            onAssignCategory: { category in
                animateChange { viewModel.assignCategory(category, to: task, in: modelContext) }
            },
            onRequestCustomCategory: {
                customCategoryDraft = task.categoryName ?? ""
                categoryTargetTask = task
            },
            onStartFocus: { onStartFocus(task) },
            onDelete: { animateChange { viewModel.deleteTask(task, in: modelContext) } }
        )
    }

    var displayedSuggestions: [TodoSuggestedTask] {
        let existingTitles = Set(tasks.map { $0.title.lowercased() })
        let available = TodoSuggestedTask.catalog.filter { !existingTitles.contains($0.title.lowercased()) }
        let pool = available.isEmpty ? TodoSuggestedTask.catalog : available
        guard !pool.isEmpty else { return [] }
        let offset = suggestionSeed % pool.count
        let rotated = Array(pool[offset...]) + Array(pool[..<offset])
        return Array(rotated.prefix(2))
    }

    func addSuggestedTask(_ suggestion: TodoSuggestedTask) {
        let task = OrbitoaTask(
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
        try? modelContext.save()
    }

    func togglePrioritySection(_ priority: TaskPriority) {
        animateChange {
            if collapsedPriorities.contains(priority) {
                collapsedPriorities.remove(priority)
            } else {
                collapsedPriorities.insert(priority)
            }
        }
    }

    @ViewBuilder
    var undoOverlay: some View {
        if let deleted = viewModel.recentlyDeletedTask {
            TodoUndoDeletionBanner(
                deletedTitle: deleted.title,
                onUndo: { animateChange { _ = viewModel.restoreLastDeletedTask(in: modelContext) } },
                onDismiss: { animateChange { viewModel.dismissUndoBanner() } }
            )
            .orbitoaAutoDismiss(id: deleted.title, after: .seconds(5.0)) {
                viewModel.dismissUndoBanner()
            }
        }
    }

    func detailSheet(for task: OrbitoaTask, sortedLists: [TaskList], categories: [String]) -> some View {
        NavigationStack {
            TodoTaskDetailView(
                task: task,
                viewModel: viewModel,
                lists: sortedLists,
                availableCategories: categories,
                onStartFocus: { focusedTask in
                    editingTask = nil
                    onStartFocus(focusedTask)
                },
                onDeleted: { editingTask = nil }
            )
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { editingTask = nil }
                }
            }
        }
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
            if let target = listPendingDeletion {
                viewModel.deleteList(target, in: modelContext)
            }
            listPendingDeletion = nil
        }
        Button("Cancel", role: .cancel) { listPendingDeletion = nil }
    }

    var isShowingCategoryAlert: Binding<Bool> {
        Binding(
            get: { categoryTargetTask != nil },
            set: { newValue in
                if !newValue {
                    categoryTargetTask = nil
                    customCategoryDraft = ""
                }
            }
        )
    }

    var isShowingListDeleteConfirmation: Binding<Bool> {
        Binding(
            get: { listPendingDeletion != nil },
            set: { newValue in
                if !newValue { listPendingDeletion = nil }
            }
        )
    }

    var hasActiveFilters: Bool {
        viewModel.criteria.selectedListID != nil
            || TodoOrganizationEngine.normalizedNonEmpty(viewModel.criteria.selectedCategory) != nil
            || !viewModel.criteria.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var searchBar: some View {
        HStack(spacing: OrbitoaSpacing.xs) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(OrbitoaColor.tertiaryInk)
                .accessibilityHidden(true)

            TextField("Search to-dos", text: $viewModel.criteria.searchQuery)
                .font(OrbitoaTypography.cardSubtitle)
                .foregroundStyle(OrbitoaColor.primaryInk)
                .accessibilityLabel("Search to-dos")

            if !viewModel.criteria.searchQuery.isEmpty {
                Button {
                    viewModel.criteria.searchQuery = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(OrbitoaColor.tertiaryInk)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.leading, OrbitoaSpacing.md)
        .padding(.trailing, viewModel.criteria.searchQuery.isEmpty ? OrbitoaSpacing.md : OrbitoaSpacing.xxs)
        .frame(minHeight: 44)
        .orbitoaCardStyle(cornerRadius: OrbitoaRadius.pill)
    }

    func animateChange(_ action: () -> Void) {
        if reduceMotion {
            action()
        } else {
            withAnimation(.snappy(duration: 0.24)) { action() }
        }
    }
}
