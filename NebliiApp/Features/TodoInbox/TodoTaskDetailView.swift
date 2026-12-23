import SwiftData
import SwiftUI

/// Detail editor screen for editing a `NebliiTask`, moving lists, setting category, subtasks, and deleting.
public struct TodoTaskDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query(sort: \TaskList.sortOrder) private var queriedLists: [TaskList]

    private let task: NebliiTask
    private let viewModel: TodoInboxViewModel
    private let providedLists: [TaskList]?
    private let availableCategories: [String]
    private let onStartFocus: ((NebliiTask) -> Void)?
    private let onDeleted: () -> Void

    @State private var title: String
    @State private var notes: String
    @State private var emoji: String
    @State private var badgeColor: NebliiBadgeColor
    @State private var priority: TaskPriority
    @State private var durationMinutes: Int
    @State private var selectedListID: UUID?
    @State private var categoryText: String
    @State private var newSubtaskTitle = ""
    @State private var isSuggestingSubtasks = false
    @State private var subtaskSuggestionFeedback: String?
    @State private var showDeleteConfirmation = false
    @State private var validationError: String?

    public init(
        task: NebliiTask,
        viewModel: TodoInboxViewModel,
        lists: [TaskList]? = nil,
        availableCategories: [String] = [],
        onStartFocus: ((NebliiTask) -> Void)? = nil,
        onDeleted: @escaping () -> Void = {}
    ) {
        self.task = task
        self.viewModel = viewModel
        self.providedLists = lists
        self.availableCategories = availableCategories
        self.onStartFocus = onStartFocus
        self.onDeleted = onDeleted
        _title = State(initialValue: task.title)
        _notes = State(initialValue: task.notes)
        _emoji = State(initialValue: task.emoji)
        _badgeColor = State(initialValue: task.badgeColor)
        _priority = State(initialValue: task.priority)
        _durationMinutes = State(initialValue: task.durationMinutes)
        _selectedListID = State(initialValue: task.listID)
        _categoryText = State(initialValue: task.categoryName ?? "")
    }

    public var body: some View {
        ScrollView {
            if !task.isDeleted, task.modelContext != nil {
                formSections
                    .padding(NebliiSpacing.md)
            }
        }
        .background(NebliiColor.canvas.ignoresSafeArea())
        .navigationTitle("To-Do Details")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog(
            "Delete \"\(TodoOrganizationEngine.normalizedNonEmpty(title) ?? "To-Do")\"?",
            isPresented: $showDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("Delete To-Do", role: .destructive) {
                viewModel.deleteTask(task, in: modelContext)
                onDeleted()
                dismiss()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes the to-do and any nested checklist steps.")
        }
    }

    private var formSections: some View {
        VStack(alignment: .leading, spacing: NebliiSpacing.lg) {
            TodoTaskDetailHeaderCard(
                task: task,
                emoji: emoji,
                badgeColor: badgeColor,
                titlePreview: TodoOrganizationEngine.normalizedNonEmpty(title) ?? "Untitled to-do",
                priority: priority,
                durationMinutes: durationMinutes,
                onToggleComplete: {
                    viewModel.toggleTaskCompletion(task, in: modelContext)
                },
                onStartFocus: onStartFocus.map { callback in
                    { callback(task) }
                }
            )

            TodoTaskCoreFieldsSection(
                title: $title,
                notes: $notes,
                priority: $priority,
                durationMinutes: $durationMinutes,
                validationError: $validationError
            )

            TodoTaskOrganizationSection(
                lists: viewModel.sortedLists(from: providedLists ?? queriedLists),
                selectedListID: $selectedListID,
                categoryText: $categoryText,
                suggestedCategories: mergedCategories,
                reduceMotion: reduceMotion
            )

            TodoTaskAppearanceSection(
                emoji: $emoji,
                badgeColor: $badgeColor,
                reduceMotion: reduceMotion
            )

            TodoTaskSubtasksSection(
                task: task,
                newSubtaskTitle: $newSubtaskTitle,
                canSuggestSubtasks: TodoOrganizationEngine.normalizedNonEmpty(title) != nil,
                isSuggestingSubtasks: isSuggestingSubtasks,
                suggestionFeedback: subtaskSuggestionFeedback,
                onSuggestSubtasks: { Task { await suggestSubtasksWithAI() } },
                onAddSubtask: addSubtask,
                onToggleSubtask: { subtask in
                    viewModel.toggleSubtask(subtask, in: modelContext)
                },
                onDeleteSubtask: { subtask in
                    viewModel.deleteSubtask(subtask, from: task, in: modelContext)
                }
            )

            NebliiPrimaryButton(
                title: "Save To-Do",
                trailingSystemImage: "checkmark",
                isEnabled: TodoOrganizationEngine.normalizedNonEmpty(title) != nil
            ) {
                saveAndDismiss()
            }

            deleteTaskButton
        }
    }

    private var mergedCategories: [String] {
        var seen: Set<String> = []
        var items: [String] = []
        let defaults = ["Life", "Work", "Home", "Focus", "Errands", "Wellness"]
        for raw in availableCategories + defaults {
            guard let trimmed = TodoOrganizationEngine.normalizedNonEmpty(raw) else {
                continue
            }
            if seen.insert(trimmed.lowercased()).inserted {
                items.append(trimmed)
            }
        }
        return items
    }

    private var deleteTaskButton: some View {
        Button(role: .destructive) {
            showDeleteConfirmation = true
        } label: {
            Label("Delete To-Do", systemImage: "trash")
                .font(NebliiTypography.ctaLabel)
                .foregroundStyle(NebliiColor.destructive)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(NebliiColor.elevatedSurface, in: Capsule())
                .overlay(
                    Capsule()
                        .strokeBorder(NebliiColor.destructive.opacity(0.35), lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Delete to-do")
    }

    private func addSubtask() {
        subtaskSuggestionFeedback = nil
        if viewModel.addSubtask(title: newSubtaskTitle, to: task, in: modelContext) != nil {
            newSubtaskTitle = ""
        }
    }

    private func suggestSubtasksWithAI() async {
        guard !isSuggestingSubtasks else { return }
        isSuggestingSubtasks = true
        subtaskSuggestionFeedback = nil
        defer { isSuggestingSubtasks = false }

        let allLists = providedLists ?? queriedLists
        let listName = selectedListID.flatMap { id in allLists.first { $0.id == id }?.name }
        let existingTitles = task.subtasks.map(\.title)
        let context = NebliiSubtaskSuggestionContext(
            title: title,
            notes: notes,
            listName: listName,
            existingSubtasks: existingTitles
        )
        let steps = await NebliiTaskSuggestionEngine.shared.suggestSubtasks(for: context)
        guard !Task.isCancelled else { return }
        var added = 0
        for step in steps where viewModel.addSubtask(title: step, to: task, in: modelContext) != nil {
            added += 1
        }
        if added == 0 {
            subtaskSuggestionFeedback = "No additional steps needed for this task."
        }
    }

    private func saveAndDismiss() {
        let draft = TodoTaskDraft(
            title: title,
            notes: notes,
            priority: priority,
            durationMinutes: durationMinutes
        )
        let updated = viewModel.updateTask(
            task,
            with: draft,
            in: modelContext
        )
        guard updated else {
            validationError = "Please enter a title for this to-do."
            return
        }
        viewModel.moveTask(task, toListID: selectedListID, in: modelContext)
        viewModel.assignCategory(categoryText, to: task, in: modelContext)
        viewModel.updateTaskAppearance(task, emoji: emoji, badgeColor: badgeColor, in: modelContext)
        dismiss()
    }
}
