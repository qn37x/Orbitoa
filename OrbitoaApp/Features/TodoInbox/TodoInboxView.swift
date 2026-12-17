import SwiftData
import SwiftUI

/// Main To-Do Inbox screen featuring editorial serif header, lists, categories, search, and task cards.
public struct TodoInboxView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query(sort: \OrbitoaTask.sortOrder) private var tasks: [OrbitoaTask]
    @Query(sort: \TaskList.sortOrder) private var lists: [TaskList]

    @State private var viewModel: TodoInboxViewModel
    @State private var isShowingNewListSheet = false
    @State private var editingList: TaskList?
    @State private var editingTask: OrbitoaTask?
    @State private var listPendingDeletion: TaskList?
    @State private var categoryTargetTask: OrbitoaTask?
    @State private var customCategoryDraft = ""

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

        mainScrollContent(
            sortedLists: sortedLists,
            categories: categories,
            visibleTasks: visibleTasks
        )
        .background(OrbitoaColor.canvas.ignoresSafeArea())
        .overlay(alignment: .bottom) {
            undoOverlay
        }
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
        return ScrollView {
            VStack(alignment: .leading, spacing: OrbitoaSpacing.md) {
                headerRow
                searchBar
                TodoListsShelfView(
                    lists: sortedLists,
                    tasks: tasks,
                    selectedListID: viewModel.criteria.selectedListID,
                    includeCompleted: viewModel.criteria.includeCompleted,
                    onSelectAll: { animateChange { viewModel.selectList(nil) } },
                    onSelectList: { list in
                        let isCurrent = viewModel.criteria.selectedListID == list.id
                        animateChange { viewModel.selectList(isCurrent ? nil : list.id) }
                    },
                    onNewList: { isShowingNewListSheet = true },
                    onEditList: { editingList = $0 },
                    onTogglePinList: { viewModel.togglePinList($0, in: modelContext) },
                    onRequestDeleteList: { listPendingDeletion = $0 }
                )
                TodoCategoryChipsBar(
                    categories: categories,
                    selectedCategory: viewModel.criteria.selectedCategory
                ) { category in
                    animateChange { viewModel.selectCategory(category) }
                }
                tasksSection(
                    visibleTasks: visibleTasks,
                    sortedLists: sortedLists,
                    categories: categories,
                    listNamesByID: listNamesByID
                )
            }
            .padding(OrbitoaSpacing.md)
        }
    }

    @ViewBuilder
    var undoOverlay: some View {
        if let deleted = viewModel.recentlyDeletedTask {
            TodoUndoDeletionBanner(
                deletedTitle: deleted.title,
                onUndo: {
                    animateChange {
                        _ = viewModel.restoreLastDeletedTask(in: modelContext)
                    }
                },
                onDismiss: {
                    animateChange { viewModel.dismissUndoBanner() }
                }
            )
        }
    }

    func detailSheet(
        for task: OrbitoaTask,
        sortedLists: [TaskList],
        categories: [String]
    ) -> some View {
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
                onDeleted: {
                    editingTask = nil
                }
            )
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") {
                        editingTask = nil
                    }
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
        Button("Cancel", role: .cancel) {
            listPendingDeletion = nil
        }
    }
}

private extension TodoInboxView {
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
                if !newValue {
                    listPendingDeletion = nil
                }
            }
        )
    }

    var hasActiveFilters: Bool {
        viewModel.criteria.selectedListID != nil
            || TodoOrganizationEngine.normalizedNonEmpty(viewModel.criteria.selectedCategory) != nil
            || !viewModel.criteria.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var headerRow: some View {
        HStack(alignment: .center, spacing: OrbitoaSpacing.sm) {
            VStack(alignment: .leading, spacing: 2) {
                Text("To-Do")
                    .font(OrbitoaTypography.displayTitle)
                    .foregroundStyle(OrbitoaColor.primaryInk)

                Text("Organize anytime ideas, lists, and priorities")
                    .font(OrbitoaTypography.cardSubtitle)
                    .foregroundStyle(OrbitoaColor.secondaryInk)
            }

            Spacer(minLength: OrbitoaSpacing.xs)

            sortAndFilterMenu

            Button(action: onAddTask) {
                Image(systemName: "plus")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(OrbitoaColor.invertedInk)
                    .frame(width: 44, height: 44)
                    .background(OrbitoaColor.periwinkleAccent, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Add to-do")
            .accessibilityHint("Creates a new task")
        }
    }

    var sortAndFilterMenu: some View {
        Menu {
            Picker("Sort by", selection: $viewModel.criteria.sortOption) {
                ForEach(TaskSortOption.allCases) { option in
                    Text(option.displayName).tag(option)
                }
            }

            Divider()

            Toggle("Show Completed", isOn: $viewModel.criteria.includeCompleted)
        } label: {
            Image(systemName: "arrow.up.arrow.down")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(OrbitoaColor.primaryInk)
                .frame(width: 44, height: 44)
                .background(OrbitoaColor.elevatedSurface, in: Circle())
                .overlay(
                    Circle().strokeBorder(OrbitoaColor.divider, lineWidth: 1)
                )
        }
        .accessibilityLabel("Sort and filter options")
    }

    var searchBar: some View {
        HStack(spacing: OrbitoaSpacing.xs) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(OrbitoaColor.tertiaryInk)
                .accessibilityHidden(true)

            TextField("Search to-dos, notes, or steps", text: $viewModel.criteria.searchQuery)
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
        .frame(minHeight: 46)
        .orbitoaCardStyle(cornerRadius: OrbitoaRadius.pill)
    }

    @ViewBuilder
    func tasksSection(
        visibleTasks: [OrbitoaTask],
        sortedLists: [TaskList],
        categories: [String],
        listNamesByID: [UUID: String]
    ) -> some View {
        if visibleTasks.isEmpty {
            TodoEmptyInboxCard(
                hasActiveFilters: hasActiveFilters,
                onClearFilters: { animateChange { viewModel.clearFilters() } },
                onAddTask: onAddTask
            )
        } else {
            LazyVStack(spacing: OrbitoaSpacing.sm) {
                ForEach(visibleTasks) { task in
                    TodoTaskRowCard(
                        task: task,
                        listName: task.listID.flatMap { listNamesByID[$0] },
                        lists: sortedLists,
                        categories: categories,
                        onToggleComplete: {
                            viewModel.toggleTaskCompletion(task, in: modelContext)
                        },
                        onEdit: {
                            onSelectTask(task)
                            editingTask = task
                        },
                        onMoveToList: { targetListID in
                            animateChange {
                                viewModel.moveTask(task, toListID: targetListID, in: modelContext)
                            }
                        },
                        onAssignCategory: { category in
                            animateChange {
                                viewModel.assignCategory(category, to: task, in: modelContext)
                            }
                        },
                        onRequestCustomCategory: {
                            customCategoryDraft = task.categoryName ?? ""
                            categoryTargetTask = task
                        },
                        onStartFocus: {
                            onStartFocus(task)
                        },
                        onDelete: {
                            animateChange {
                                viewModel.deleteTask(task, in: modelContext)
                            }
                        }
                    )
                }
            }
        }
    }

    func animateChange(_ action: () -> Void) {
        if reduceMotion {
            action()
        } else {
            withAnimation(.snappy(duration: 0.24)) {
                action()
            }
        }
    }
}
