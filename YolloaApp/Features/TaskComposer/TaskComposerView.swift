import SwiftData
import SwiftUI

/// Visual task creation and editing sheet with voice capture and AI breakdown suggestions.
public struct TaskComposerView: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \TaskList.sortOrder) private var taskLists: [TaskList]

    @State private var viewModel: TaskComposerViewModel
    @State private var newSubtaskTitle = ""
    @State private var saveErrorMessage: String?

    private let editingTask: YolloaTask?
    private let onSaved: (YolloaTask) -> Void

    public init(
        editingTask: YolloaTask? = nil,
        defaultSection: TimeOfDaySection = .anytime,
        defaultDate: Date? = nil,
        onSaved: @escaping (YolloaTask) -> Void = { _ in }
    ) {
        self.editingTask = editingTask
        self.onSaved = onSaved
        _viewModel = State(
            initialValue: TaskComposerViewModel(
                editingTask: editingTask,
                defaultSection: defaultSection,
                defaultDate: defaultDate
            )
        )
    }

    public init(
        viewModel: TaskComposerViewModel,
        editingTask: YolloaTask? = nil,
        onSaved: @escaping (YolloaTask) -> Void = { _ in }
    ) {
        self.editingTask = editingTask
        self.onSaved = onSaved
        _viewModel = State(initialValue: viewModel)
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: YolloaSpacing.md) {
                    headerInputCard

                    TaskComposerVoiceCaptureCard(voiceState: viewModel.voiceState) {
                        viewModel.beginVoiceCapture()
                    }

                    TaskComposerStylePickerCard(
                        selectedEmoji: $viewModel.emoji,
                        selectedColor: $viewModel.badgeColor,
                        onAutoMatchStyle: {
                            viewModel.applyInferredVisualStyle()
                        }
                    )

                    TaskComposerBreakdownCard(
                        newSubtaskTitle: $newSubtaskTitle,
                        draftSubtasks: viewModel.draftSubtasks,
                        isSuggesting: viewModel.isSuggestingBreakdown,
                        onSuggestBreakdown: {
                            viewModel.generateBreakdownSuggestions()
                        },
                        onToggleSubtask: { id in
                            viewModel.toggleDraftSubtask(id)
                        },
                        onRemoveSubtask: { id in
                            viewModel.removeDraftSubtask(id)
                        },
                        onAddCustomSubtask: {
                            viewModel.addCustomSubtask(newSubtaskTitle)
                            newSubtaskTitle = ""
                        }
                    )

                    TaskComposerScheduleCard(
                        durationMinutes: $viewModel.durationMinutes,
                        section: $viewModel.section,
                        includeStartTime: $viewModel.includeStartTime,
                        scheduledDate: $viewModel.scheduledDateValue,
                        startTime: $viewModel.startTime
                    )

                    TaskComposerDetailsCard(
                        priority: $viewModel.priority,
                        selectedListID: $viewModel.selectedListID,
                        categoryText: $viewModel.categoryText,
                        taskLists: taskLists
                    )

                    if let saveErrorMessage {
                        Label(saveErrorMessage, systemImage: "exclamationmark.triangle.fill")
                            .font(YolloaTypography.caption)
                            .foregroundStyle(YolloaColor.destructive)
                            .padding(.horizontal, YolloaSpacing.xs)
                    }
                }
                .padding(.horizontal, YolloaSpacing.md)
                .padding(.top, YolloaSpacing.sm)
                .padding(.bottom, YolloaSpacing.xl)
            }
            .background(YolloaColor.canvas.ignoresSafeArea())
            .navigationTitle(editingTask == nil ? "New Task" : "Edit Task")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        viewModel.cancelVoiceCapture()
                        dismiss()
                    }
                    .frame(minWidth: 44, minHeight: 44)
                    .accessibilityLabel("Cancel and close task composer")
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                bottomSaveBar
            }
            .onDisappear {
                viewModel.cancelVoiceCapture()
            }
        }
    }

    private var headerInputCard: some View {
        VStack(alignment: .leading, spacing: YolloaSpacing.sm) {
            HStack(spacing: YolloaSpacing.md) {
                YolloaIconBadge(
                    icon: viewModel.emoji,
                    color: viewModel.badgeColor,
                    size: 56
                )

                TextField("What would you like to do?", text: $viewModel.title)
                    .font(YolloaTypography.editorialHeadline)
                    .foregroundStyle(YolloaColor.primaryInk)
                    .submitLabel(.done)
                    .accessibilityLabel("Task title")
            }

            Divider()
                .overlay(YolloaColor.divider)

            TextField(
                "Add calm notes or context (optional)…",
                text: $viewModel.notes,
                axis: .vertical
            )
            .font(YolloaTypography.cardSubtitle)
            .foregroundStyle(YolloaColor.secondaryInk)
            .lineLimit(2...5)
            .accessibilityLabel("Task notes")
        }
        .padding(YolloaSpacing.md)
        .yolloaCardStyle()
    }

    private var bottomSaveBar: some View {
        VStack(spacing: 0) {
            Divider()
                .overlay(YolloaColor.divider)

            YolloaPrimaryButton(
                title: editingTask == nil ? "Create task" : "Save changes",
                trailingSystemImage: "checkmark",
                isEnabled: viewModel.canSave
            ) {
                saveAndDismiss()
            }
            .padding(.horizontal, YolloaSpacing.md)
            .padding(.vertical, YolloaSpacing.sm)
        }
        .background(
            reduceTransparency
                ? AnyShapeStyle(YolloaColor.elevatedSurface)
                : AnyShapeStyle(.ultraThinMaterial)
        )
    }

    private func saveAndDismiss() {
        saveErrorMessage = nil
        do {
            let savedTask = try viewModel.saveTask(editing: editingTask, in: modelContext)
            onSaved(savedTask)
            dismiss()
        } catch {
            saveErrorMessage = error.localizedDescription
        }
    }
}
