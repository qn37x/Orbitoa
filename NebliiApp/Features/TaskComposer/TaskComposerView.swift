import SwiftData
import SwiftUI

/// Pure-black OLED "Add task" sheet supporting both To-do and Calendar scheduling flows.
public struct TaskComposerView: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \TaskList.sortOrder) private var taskLists: [TaskList]
    @Query(filter: #Predicate<NebliiTask> { $0.actualDurationMinutes != nil }) private var timedTasks: [NebliiTask]

    @State private var viewModel: TaskComposerViewModel
    @State private var mode: TaskComposerMode
    @State private var newSubtaskTitle = ""
    @State private var saveErrorMessage: String?
    @State private var isShowingVisualsSheet = false
    @State private var isShowingTagsSheet = false
    @State private var hasCustomVisual: Bool

    private let editingTask: NebliiTask?
    private let onSaved: (NebliiTask) -> Void
    private static let durationOptions: [Int] = [5, 10, 15, 25, 30, 45, 60, 90, 120]

    public init(
        editingTask: NebliiTask? = nil,
        defaultSection: TimeOfDaySection = .anytime,
        defaultDate: Date? = nil,
        defaultListID: UUID? = nil,
        defaultDurationMinutes: Int = 15,
        defaultPriority: TaskPriority = .medium,
        defaultRepeatRule: TaskRepeatRule = .none,
        initialTitle: String = "",
        mode: TaskComposerMode? = nil,
        onSaved: @escaping (NebliiTask) -> Void = { _ in }
    ) {
        self.editingTask = editingTask
        self.onSaved = onSaved
        let resolvedMode: TaskComposerMode
        if let mode {
            resolvedMode = mode
        } else if let editingTask {
            resolvedMode = editingTask.isScheduled ? .calendar : .todo
        } else {
            resolvedMode = (defaultDate != nil || defaultSection != .anytime) ? .calendar : .todo
        }
        let model = TaskComposerViewModel(
            editingTask: editingTask,
            defaultSection: defaultSection,
            defaultDate: defaultDate ?? (resolvedMode == .calendar ? Calendar.current.startOfDay(for: Date()) : nil)
        )
        if editingTask == nil {
            model.selectedListID = defaultListID
            model.durationMinutes = max(5, resolvedMode == .calendar ? 30 : defaultDurationMinutes)
            model.priority = defaultPriority
            model.repeatRule = defaultRepeatRule
            model.title = initialTitle
        }
        _viewModel = State(initialValue: model)
        _mode = State(initialValue: resolvedMode)
        _hasCustomVisual = State(initialValue: editingTask != nil)
    }

    public init(
        viewModel: TaskComposerViewModel,
        editingTask: NebliiTask? = nil,
        mode: TaskComposerMode = .todo,
        onSaved: @escaping (NebliiTask) -> Void = { _ in }
    ) {
        self.editingTask = editingTask
        self.onSaved = onSaved
        _viewModel = State(initialValue: viewModel)
        _mode = State(initialValue: mode)
        _hasCustomVisual = State(initialValue: editingTask != nil)
    }

    public var body: some View {
        VStack(spacing: 0) {
            topNavigationBar
                .padding(.horizontal, NebliiSpacing.md)
                .padding(.top, NebliiSpacing.md)
                .padding(.bottom, NebliiSpacing.sm)

            ScrollView {
                VStack(alignment: .leading, spacing: NebliiSpacing.md) {
                    titleAndVisualCard

                    if mode == .calendar {
                        TaskComposerCalendarCard(viewModel: viewModel) {
                            viewModel.scheduledDate = nil
                            viewModel.includeStartTime = false
                            viewModel.isAllDay = false
                            viewModel.section = .anytime
                            mode = .todo
                        }
                    } else {
                        listAndDurationCard
                    }

                    subtasksCard

                    if mode == .calendar {
                        TaskComposerTravelTimeCard(travelTimeMinutes: $viewModel.travelTimeMinutes)
                    }

                    notesCard
                    tagsActionRow

                    if let saveErrorMessage {
                        Label(saveErrorMessage, systemImage: "exclamationmark.triangle.fill")
                            .font(NebliiTypography.caption)
                            .foregroundStyle(NebliiColor.destructive)
                            .padding(.horizontal, NebliiSpacing.xs)
                    }
                }
                .padding(.horizontal, NebliiSpacing.md)
                .padding(.top, NebliiSpacing.xs)
                .padding(.bottom, NebliiSpacing.xl)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .background(NebliiColor.canvas.ignoresSafeArea())
        .sheet(isPresented: $isShowingVisualsSheet) {
            TaskVisualsPickerSheet(
                selectedEmoji: $viewModel.emoji,
                selectedBadgeColor: $viewModel.badgeColor,
                hasCustomVisual: $hasCustomVisual
            )
        }
        .sheet(isPresented: $isShowingTagsSheet) {
            TaskTagsPickerSheet(selectedCategory: $viewModel.categoryName, taskTitle: viewModel.title)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .onDisappear { viewModel.cancelVoiceCapture() }
    }
}

private extension TaskComposerView {
    var topNavigationBar: some View {
        HStack {
            Button {
                viewModel.cancelVoiceCapture()
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(NebliiColor.primaryInk)
                    .frame(width: 44, height: 44)
                    .contentShape(Circle())
                    .background(reduceTransparency ? NebliiColor.oledElevated : .clear, in: Circle())
                    .glassEffect(reduceTransparency ? .identity : .regular.interactive(), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Cancel and close task composer")

            Spacer()

            Text(editingTask == nil ? "Add task" : "Edit task")
                .font(NebliiTypography.modalNavTitle)
                .foregroundStyle(NebliiColor.primaryInk)

            Spacer()

            Button(action: saveAndDismiss) {
                Image(systemName: "checkmark")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(viewModel.canSave ? NebliiColor.cosmicLatteInk : NebliiColor.tertiaryInk)
                    .frame(width: 44, height: 44)
                    .background(
                        Circle().fill(viewModel.canSave ? NebliiColor.cosmicLatte : NebliiColor.oledElevated)
                    )
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .disabled(!viewModel.canSave)
            .accessibilityLabel(editingTask == nil ? "Create task" : "Save changes")
        }
        .opacity(reduceTransparency ? 1.0 : 1.0)
    }
    var titleAndVisualCard: some View {
        HStack(spacing: NebliiSpacing.sm) {
            TextField(
                "",
                text: $viewModel.title,
                prompt: Text("Task title").foregroundStyle(NebliiColor.tertiaryInk)
            )
            .font(.system(size: 18, weight: .medium))
            .foregroundStyle(NebliiColor.primaryInk)
            .tint(NebliiColor.warmCream)
            .submitLabel(.done)
            .accessibilityLabel("Task title")

            Button {
                isShowingVisualsSheet = true
            } label: {
                Circle()
                    .fill(hasCustomVisual ? viewModel.badgeColor.fillColor : NebliiColor.oledElevated)
                    .frame(width: 40, height: 40)
                    .overlay {
                        if hasCustomVisual && !viewModel.emoji.isEmpty {
                            Text(viewModel.emoji).font(.system(size: 19))
                        }
                    }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Choose task visuals")
        }
        .padding(.horizontal, NebliiSpacing.md)
        .padding(.vertical, 14)
        .background(NebliiColor.oledSurface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
    var listAndDurationCard: some View {
        VStack(spacing: 0) {
            HStack {
                Text("List")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(NebliiColor.primaryInk)
                Spacer()
                Menu {
                    Button {
                        viewModel.selectedListID = nil
                    } label: {
                        Label("To-do", systemImage: viewModel.selectedListID == nil ? "checkmark" : "checklist")
                    }
                    ForEach(taskLists) { list in
                        Button {
                            viewModel.selectedListID = list.id
                        } label: {
                            Label(list.name, systemImage: viewModel.selectedListID == list.id ? "checkmark" : "folder")
                        }
                    }
                } label: {
                    Text(selectedListTitle)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(NebliiColor.primaryInk)
                        .padding(.horizontal, 14)
                        .frame(height: 34)
                        .background(NebliiColor.oledElevated, in: Capsule())
                }
            }
            .padding(.horizontal, NebliiSpacing.md)
            .padding(.vertical, 14)

            Divider().overlay(NebliiColor.divider).padding(.horizontal, NebliiSpacing.md)

            HStack {
                Text("Duration")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(NebliiColor.primaryInk)
                Spacer()
                Menu {
                    ForEach(Self.durationOptions, id: \.self) { minutes in
                        Button {
                            viewModel.durationMinutes = minutes
                        } label: {
                            let label = TaskComposerViewModel.presetLabel(for: minutes)
                            if viewModel.durationMinutes == minutes {
                                Label(label, systemImage: "checkmark")
                            } else {
                                Text(label)
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "clock").font(.system(size: 13, weight: .semibold))
                        Text(TaskComposerViewModel.presetLabel(for: viewModel.durationMinutes))
                            .font(.system(size: 14, weight: .semibold).monospacedDigit())
                    }
                    .foregroundStyle(NebliiColor.primaryInk)
                    .padding(.horizontal, 14)
                    .frame(height: 34)
                    .background(NebliiColor.oledElevated, in: Capsule())
                }
            }
            .padding(.horizontal, NebliiSpacing.md)
            .padding(.vertical, 14)

            if let suggestion = durationSuggestion, suggestion.suggestedMinutes != viewModel.durationMinutes {
                durationSuggestionBanner(suggestion)
            }
        }
        .background(NebliiColor.oledSurface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
    var durationSuggestion: TaskDurationEstimate? {
        TaskDurationEstimator.estimate(
            forTitle: viewModel.title,
            listID: viewModel.selectedListID,
            categoryName: viewModel.categoryName,
            baseEstimateMinutes: viewModel.durationMinutes,
            from: timedTasks
        )
    }

    func durationSuggestionBanner(_ suggestion: TaskDurationEstimate) -> some View {
        let formatted = TaskComposerViewModel.presetLabel(for: suggestion.suggestedMinutes)
        return HStack(spacing: NebliiSpacing.xs) {
            Image(systemName: "sparkles")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(NebliiColor.warmCream)
            Text("~\(formatted) · \(suggestion.summaryLabel)")
                .font(NebliiTypography.caption)
                .foregroundStyle(NebliiColor.secondaryInk)
                .lineLimit(1)
            Spacer(minLength: NebliiSpacing.xs)
            Button("Apply") {
                viewModel.durationMinutes = suggestion.suggestedMinutes
                NebliiHaptics.selection()
            }
            .font(.system(size: 12, weight: .bold))
            .foregroundStyle(NebliiColor.cosmicLatteInk)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(NebliiColor.cosmicLatte, in: Capsule())
            .buttonStyle(.plain)
        }
        .padding(.horizontal, NebliiSpacing.md)
        .padding(.bottom, 12)
    }
    var subtasksCard: some View {
        VStack(alignment: .leading, spacing: NebliiSpacing.sm) {
            HStack {
                Text("Sub-tasks")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(NebliiColor.primaryInk)
                Spacer()
                if !viewModel.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Button {
                        let listName = taskLists.first(where: { $0.id == viewModel.selectedListID })?.name
                        Task { await viewModel.generateAISubtaskSuggestions(listName: listName) }
                    } label: {
                        if viewModel.isSuggestingBreakdown {
                            ProgressView().controlSize(.mini).tint(NebliiColor.warmCream)
                        } else {
                            Image(systemName: "sparkles")
                                .font(.system(size: 13, weight: .semibold)).foregroundStyle(NebliiColor.warmCream)
                        }
                    }
                    .buttonStyle(.plain).disabled(viewModel.isSuggestingBreakdown).accessibilityLabel("Suggest sub-tasks")
                }
            }
            if let feedback = viewModel.breakdownFeedbackMessage {
                Text(feedback).font(NebliiTypography.caption).foregroundStyle(NebliiColor.tertiaryInk)
            }

            ForEach(viewModel.draftSubtasks) { subtask in
                HStack(spacing: NebliiSpacing.xs) {
                    Button { viewModel.toggleDraftSubtask(subtask.id) } label: {
                        Image(systemName: subtask.isIncluded ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(subtask.isIncluded ? NebliiColor.warmCream : NebliiColor.tertiaryInk)
                    }
                    .buttonStyle(.plain)

                    Text(subtask.title)
                        .font(.system(size: 15))
                        .foregroundStyle(NebliiColor.primaryInk)
                        .lineLimit(2)

                    Spacer()

                    Button { viewModel.removeDraftSubtask(subtask.id) } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(NebliiColor.tertiaryInk)
                    }
                    .buttonStyle(.plain)
                }
            }

            HStack(spacing: NebliiSpacing.xs) {
                TextField(
                    "",
                    text: $newSubtaskTitle,
                    prompt: Text("Add a sub-task…").foregroundStyle(NebliiColor.tertiaryInk)
                )
                .font(.system(size: 15))
                .foregroundStyle(NebliiColor.primaryInk)
                .tint(NebliiColor.warmCream)
                .submitLabel(.done)
                .onSubmit(commitNewSubtask)

                if !newSubtaskTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Button(action: commitNewSubtask) {
                        Image(systemName: "plus.circle.fill").foregroundStyle(NebliiColor.warmCream)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, NebliiSpacing.sm)
            .frame(minHeight: 46)
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(NebliiColor.divider, style: StrokeStyle(lineWidth: 1.2, dash: [6, 5]))
            )
        }
        .padding(NebliiSpacing.md)
        .background(NebliiColor.oledSurface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
    var notesCard: some View {
        TextField(
            "",
            text: $viewModel.notes,
            prompt: Text("Write your notes here...").foregroundStyle(NebliiColor.tertiaryInk),
            axis: .vertical
        )
        .font(.system(size: 16))
        .foregroundStyle(NebliiColor.primaryInk)
        .tint(NebliiColor.warmCream)
        .lineLimit(4...8)
        .padding(NebliiSpacing.md)
        .frame(minHeight: 110, alignment: .topLeading)
        .background(NebliiColor.oledSurface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .accessibilityLabel("Task notes")
    }

    var tagsActionRow: some View {
        HStack(spacing: NebliiSpacing.sm) {
            Button { isShowingTagsSheet = true } label: {
                Image(systemName: "plus")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(NebliiColor.invertedInk)
                    .frame(width: 44, height: 44)
                    .background(NebliiColor.warmCream, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Add tag")

            if let category = viewModel.categoryName,
               !category.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Button { isShowingTagsSheet = true } label: {
                    HStack(spacing: 6) {
                        Text(tagEmoji(for: category))
                        Text(category)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(NebliiColor.primaryInk)
                    }
                    .padding(.horizontal, 14)
                    .frame(height: 38)
                    .background(NebliiColor.oledSurface, in: Capsule())
                    .overlay(Capsule().strokeBorder(NebliiColor.hairlineBorder, lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.top, NebliiSpacing.xs)
    }

    var selectedListTitle: String {
        if let listID = viewModel.selectedListID,
           let matched = taskLists.first(where: { $0.id == listID }) {
            return matched.name
        }
        return "To-do"
    }

    func tagEmoji(for category: String) -> String {
        NebliiTagPreset.defaults.first {
            $0.name.localizedCaseInsensitiveCompare(category) == .orderedSame
        }?.emoji ?? "🏷️"
    }

    func commitNewSubtask() {
        let trimmed = newSubtaskTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        viewModel.addCustomSubtask(trimmed)
        newSubtaskTitle = ""
    }

    func saveAndDismiss() {
        saveErrorMessage = nil
        if !newSubtaskTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            commitNewSubtask()
        }
        if !hasCustomVisual {
            viewModel.applyInferredVisualStyle()
        }
        do {
            let savedTask = try viewModel.saveTask(editing: editingTask, in: modelContext)
            NebliiHaptics.success()
            onSaved(savedTask)
            dismiss()
        } catch {
            NebliiHaptics.error()
            saveErrorMessage = error.localizedDescription
        }
    }
}

#Preview("Edit To-do Task") {
    let config = ModelConfiguration(isStoredInMemoryOnly: true, groupContainer: .none, cloudKitDatabase: .none)
    if let container = try? ModelContainer(for: NebliiTask.self, SubTask.self, TaskList.self, configurations: config) {
        let task = NebliiTask(title: "Organize desk", emoji: "🖥️", badgeColor: .sky, durationMinutes: 15, categoryName: "Home")
        return TaskComposerView(editingTask: task, mode: .todo).modelContainer(container).preferredColorScheme(.dark)
    }
    return EmptyView()
}
