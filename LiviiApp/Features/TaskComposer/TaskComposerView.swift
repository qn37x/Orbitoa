import SwiftData
import SwiftUI

/// Pure-black OLED "Add task" sheet supporting both To-do and Calendar scheduling flows.
public struct TaskComposerView: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \TaskList.sortOrder) private var taskLists: [TaskList]
    @Query(filter: #Predicate<LiviiTask> { $0.actualDurationMinutes != nil }) private var timedTasks: [LiviiTask]

    @State private var viewModel: TaskComposerViewModel
    @State private var mode: TaskComposerMode
    @State private var newSubtaskTitle = ""
    @State private var saveErrorMessage: String?
    @State private var isShowingVisualsSheet = false
    @State private var isShowingTagsSheet = false
    @State private var hasCustomVisual: Bool

    private let editingTask: LiviiTask?
    private let onSaved: (LiviiTask) -> Void
    private static let durationOptions: [Int] = [5, 10, 15, 25, 30, 45, 60, 90, 120]

    public init(
        editingTask: LiviiTask? = nil,
        defaultSection: TimeOfDaySection = .anytime,
        defaultDate: Date? = nil,
        defaultListID: UUID? = nil,
        defaultDurationMinutes: Int = 15,
        defaultPriority: TaskPriority = .medium,
        defaultRepeatRule: TaskRepeatRule = .none,
        initialTitle: String = "",
        mode: TaskComposerMode? = nil,
        onSaved: @escaping (LiviiTask) -> Void = { _ in }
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
        editingTask: LiviiTask? = nil,
        mode: TaskComposerMode = .todo,
        onSaved: @escaping (LiviiTask) -> Void = { _ in }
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
                .padding(.horizontal, LiviiSpacing.md)
                .padding(.top, LiviiSpacing.md)
                .padding(.bottom, LiviiSpacing.sm)

            ScrollView {
                VStack(alignment: .leading, spacing: LiviiSpacing.md) {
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
                            .font(LiviiTypography.caption)
                            .foregroundStyle(LiviiColor.destructive)
                            .padding(.horizontal, LiviiSpacing.xs)
                    }
                }
                .padding(.horizontal, LiviiSpacing.md)
                .padding(.top, LiviiSpacing.xs)
                .padding(.bottom, LiviiSpacing.xl)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .background(LiviiColor.canvas.ignoresSafeArea())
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
                    .foregroundStyle(LiviiColor.primaryInk)
                    .frame(width: 44, height: 44)
                    .contentShape(Circle())
                    .background(reduceTransparency ? LiviiColor.oledElevated : .clear, in: Circle())
                    .glassEffect(reduceTransparency ? .identity : .regular.interactive(), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Cancel and close task composer")

            Spacer()

            Text(editingTask == nil ? "Add task" : "Edit task")
                .font(LiviiTypography.modalNavTitle)
                .foregroundStyle(LiviiColor.primaryInk)

            Spacer()

            Button(action: saveAndDismiss) {
                Image(systemName: "checkmark")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(viewModel.canSave ? LiviiColor.cosmicLatteInk : LiviiColor.tertiaryInk)
                    .frame(width: 44, height: 44)
                    .background(
                        Circle().fill(viewModel.canSave ? LiviiColor.cosmicLatte : LiviiColor.oledElevated)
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
        HStack(spacing: LiviiSpacing.sm) {
            TextField(
                "",
                text: $viewModel.title,
                prompt: Text("Task title").foregroundStyle(LiviiColor.tertiaryInk)
            )
            .font(.system(size: 18, weight: .medium))
            .foregroundStyle(LiviiColor.primaryInk)
            .tint(LiviiColor.warmCream)
            .submitLabel(.done)
            .accessibilityLabel("Task title")

            Button {
                isShowingVisualsSheet = true
            } label: {
                Circle()
                    .fill(hasCustomVisual ? viewModel.badgeColor.fillColor : LiviiColor.oledElevated)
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
        .padding(.horizontal, LiviiSpacing.md)
        .padding(.vertical, 14)
        .background(LiviiColor.oledSurface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
    var listAndDurationCard: some View {
        VStack(spacing: 0) {
            HStack {
                Text("List")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(LiviiColor.primaryInk)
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
                        .foregroundStyle(LiviiColor.primaryInk)
                        .padding(.horizontal, 14)
                        .frame(height: 34)
                        .background(LiviiColor.oledElevated, in: Capsule())
                }
            }
            .padding(.horizontal, LiviiSpacing.md)
            .padding(.vertical, 14)

            Divider().overlay(LiviiColor.divider).padding(.horizontal, LiviiSpacing.md)

            HStack {
                Text("Duration")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(LiviiColor.primaryInk)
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
                    .foregroundStyle(LiviiColor.primaryInk)
                    .padding(.horizontal, 14)
                    .frame(height: 34)
                    .background(LiviiColor.oledElevated, in: Capsule())
                }
            }
            .padding(.horizontal, LiviiSpacing.md)
            .padding(.vertical, 14)

            if let suggestion = durationSuggestion, suggestion.suggestedMinutes != viewModel.durationMinutes {
                durationSuggestionBanner(suggestion)
            }
        }
        .background(LiviiColor.oledSurface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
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
        return HStack(spacing: LiviiSpacing.xs) {
            Image(systemName: "sparkles")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(LiviiColor.warmCream)
            Text("~\(formatted) · \(suggestion.summaryLabel)")
                .font(LiviiTypography.caption)
                .foregroundStyle(LiviiColor.secondaryInk)
                .lineLimit(1)
            Spacer(minLength: LiviiSpacing.xs)
            Button("Apply") {
                viewModel.durationMinutes = suggestion.suggestedMinutes
                LiviiHaptics.selection()
            }
            .font(.system(size: 12, weight: .bold))
            .foregroundStyle(LiviiColor.cosmicLatteInk)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(LiviiColor.cosmicLatte, in: Capsule())
            .buttonStyle(.plain)
        }
        .padding(.horizontal, LiviiSpacing.md)
        .padding(.bottom, 12)
    }
    var subtasksCard: some View {
        VStack(alignment: .leading, spacing: LiviiSpacing.sm) {
            HStack {
                Text("Sub-tasks")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(LiviiColor.primaryInk)
                Spacer()
                if !viewModel.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Button {
                        let listName = taskLists.first(where: { $0.id == viewModel.selectedListID })?.name
                        Task { await viewModel.generateAISubtaskSuggestions(listName: listName) }
                    } label: {
                        if viewModel.isSuggestingBreakdown {
                            ProgressView().controlSize(.mini).tint(LiviiColor.warmCream)
                        } else {
                            Image(systemName: "sparkles")
                                .font(.system(size: 13, weight: .semibold)).foregroundStyle(LiviiColor.warmCream)
                        }
                    }
                    .buttonStyle(.plain).disabled(viewModel.isSuggestingBreakdown).accessibilityLabel("Suggest sub-tasks")
                }
            }
            if let feedback = viewModel.breakdownFeedbackMessage {
                Text(feedback).font(LiviiTypography.caption).foregroundStyle(LiviiColor.tertiaryInk)
            }

            ForEach(viewModel.draftSubtasks) { subtask in
                HStack(spacing: LiviiSpacing.xs) {
                    Button { viewModel.toggleDraftSubtask(subtask.id) } label: {
                        Image(systemName: subtask.isIncluded ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(subtask.isIncluded ? LiviiColor.warmCream : LiviiColor.tertiaryInk)
                    }
                    .buttonStyle(.plain)

                    Text(subtask.title)
                        .font(.system(size: 15))
                        .foregroundStyle(LiviiColor.primaryInk)
                        .lineLimit(2)

                    Spacer()

                    Button { viewModel.removeDraftSubtask(subtask.id) } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(LiviiColor.tertiaryInk)
                    }
                    .buttonStyle(.plain)
                }
            }

            HStack(spacing: LiviiSpacing.xs) {
                TextField(
                    "",
                    text: $newSubtaskTitle,
                    prompt: Text("Add a sub-task…").foregroundStyle(LiviiColor.tertiaryInk)
                )
                .font(.system(size: 15))
                .foregroundStyle(LiviiColor.primaryInk)
                .tint(LiviiColor.warmCream)
                .submitLabel(.done)
                .onSubmit(commitNewSubtask)

                if !newSubtaskTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Button(action: commitNewSubtask) {
                        Image(systemName: "plus.circle.fill").foregroundStyle(LiviiColor.warmCream)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, LiviiSpacing.sm)
            .frame(minHeight: 46)
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(LiviiColor.divider, style: StrokeStyle(lineWidth: 1.2, dash: [6, 5]))
            )
        }
        .padding(LiviiSpacing.md)
        .background(LiviiColor.oledSurface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
    var notesCard: some View {
        TextField(
            "",
            text: $viewModel.notes,
            prompt: Text("Write your notes here...").foregroundStyle(LiviiColor.tertiaryInk),
            axis: .vertical
        )
        .font(.system(size: 16))
        .foregroundStyle(LiviiColor.primaryInk)
        .tint(LiviiColor.warmCream)
        .lineLimit(4...8)
        .padding(LiviiSpacing.md)
        .frame(minHeight: 110, alignment: .topLeading)
        .background(LiviiColor.oledSurface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .accessibilityLabel("Task notes")
    }

    var tagsActionRow: some View {
        HStack(spacing: LiviiSpacing.sm) {
            Button { isShowingTagsSheet = true } label: {
                Image(systemName: "plus")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(LiviiColor.invertedInk)
                    .frame(width: 44, height: 44)
                    .background(LiviiColor.warmCream, in: Circle())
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
                            .foregroundStyle(LiviiColor.primaryInk)
                    }
                    .padding(.horizontal, 14)
                    .frame(height: 38)
                    .background(LiviiColor.oledSurface, in: Capsule())
                    .overlay(Capsule().strokeBorder(LiviiColor.hairlineBorder, lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.top, LiviiSpacing.xs)
    }

    var selectedListTitle: String {
        if let listID = viewModel.selectedListID,
           let matched = taskLists.first(where: { $0.id == listID }) {
            return matched.name
        }
        return "To-do"
    }

    func tagEmoji(for category: String) -> String {
        LiviiTagPreset.defaults.first {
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
            LiviiHaptics.success()
            onSaved(savedTask)
            dismiss()
        } catch {
            LiviiHaptics.error()
            saveErrorMessage = error.localizedDescription
        }
    }
}

#Preview("Edit To-do Task") {
    let config = ModelConfiguration(isStoredInMemoryOnly: true, groupContainer: .none, cloudKitDatabase: .none)
    if let container = try? ModelContainer(for: LiviiTask.self, SubTask.self, TaskList.self, configurations: config) {
        let task = LiviiTask(title: "Organize desk", emoji: "🖥️", badgeColor: .sky, durationMinutes: 15, categoryName: "Home")
        return TaskComposerView(editingTask: task, mode: .todo).modelContainer(container).preferredColorScheme(.dark)
    }
    return EmptyView()
}
