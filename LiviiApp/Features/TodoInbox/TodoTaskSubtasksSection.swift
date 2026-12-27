import SwiftUI

struct TodoTaskSubtasksSection: View {
    let task: LiviiTask
    @Binding var newSubtaskTitle: String
    var canSuggestSubtasks: Bool = true
    var isSuggestingSubtasks: Bool = false
    var suggestionFeedback: String?
    var onSuggestSubtasks: (() -> Void)?
    let onAddSubtask: () -> Void
    let onToggleSubtask: (SubTask) -> Void
    let onDeleteSubtask: (SubTask) -> Void

    private var sortedSubtasks: [SubTask] {
        guard !task.isDeleted, task.modelContext != nil else {
            return []
        }
        return task.subtasks.sorted { $0.sortOrder < $1.sortOrder }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: LiviiSpacing.xs) {
            HStack {
                Text("Checklist")
                    .font(LiviiTypography.cardTitle)
                    .foregroundStyle(LiviiColor.primaryInk)
                Spacer()
                if !task.isDeleted, task.modelContext != nil, !task.subtasks.isEmpty {
                    Text("\(task.completedSubtaskCount)/\(task.subtasks.count)")
                        .font(LiviiTypography.caption)
                        .foregroundStyle(LiviiColor.secondaryInk)
                }
                if let onSuggestSubtasks, canSuggestSubtasks {
                    Button(action: onSuggestSubtasks) {
                        HStack(spacing: 4) {
                            if isSuggestingSubtasks {
                                ProgressView()
                                    .controlSize(.mini)
                                    .tint(LiviiColor.warmCream)
                            } else {
                                Image(systemName: "sparkles")
                                    .font(.caption.weight(.semibold))
                                Text("Suggest")
                                    .font(LiviiTypography.caption.weight(.semibold))
                            }
                        }
                        .foregroundStyle(LiviiColor.warmCream)
                        .padding(.horizontal, LiviiSpacing.sm)
                        .frame(minHeight: 32)
                        .background(LiviiColor.elevatedSurface, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(isSuggestingSubtasks)
                    .accessibilityLabel("Suggest relevant subtasks")
                }
            }

            if let suggestionFeedback {
                Text(suggestionFeedback)
                    .font(LiviiTypography.caption)
                    .foregroundStyle(LiviiColor.tertiaryInk)
            }

            VStack(spacing: LiviiSpacing.xs) {
                ForEach(sortedSubtasks) { subtask in
                    subtaskRow(subtask)
                }

                HStack(spacing: LiviiSpacing.xs) {
                    TextField("Add a step...", text: $newSubtaskTitle)
                        .font(LiviiTypography.cardSubtitle)
                        .padding(.horizontal, LiviiSpacing.md)
                        .frame(minHeight: 44)
                        .liviiCardStyle(cornerRadius: LiviiRadius.md)
                        .onSubmit(onAddSubtask)
                        .accessibilityLabel("New checklist step")

                    Button(action: onAddSubtask) {
                        Image(systemName: "plus")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(LiviiColor.invertedInk)
                            .frame(width: 44, height: 44)
                            .background(
                                TodoOrganizationEngine.normalizedNonEmpty(newSubtaskTitle) == nil
                                    ? LiviiColor.tertiaryInk
                                    : LiviiColor.periwinkleAccent,
                                in: Circle()
                            )
                    }
                    .buttonStyle(.plain)
                    .disabled(TodoOrganizationEngine.normalizedNonEmpty(newSubtaskTitle) == nil)
                    .accessibilityLabel("Add step")
                }
            }
        }
    }

    private func subtaskRow(_ subtask: SubTask) -> some View {
        HStack(spacing: LiviiSpacing.xs) {
            Button {
                onToggleSubtask(subtask)
            } label: {
                HStack(spacing: LiviiSpacing.sm) {
                    Image(
                        systemName: subtask.isCompleted ? "checkmark.circle.fill" : "circle"
                    )
                    .font(.body.weight(.semibold))
                    .foregroundStyle(
                        subtask.isCompleted ? LiviiColor.success : LiviiColor.tertiaryInk
                    )

                    Text(subtask.title)
                        .font(LiviiTypography.cardSubtitle)
                        .foregroundStyle(
                            subtask.isCompleted ? LiviiColor.secondaryInk : LiviiColor.primaryInk
                        )
                        .strikethrough(subtask.isCompleted)
                        .multilineTextAlignment(.leading)

                    Spacer()
                }
                .frame(minHeight: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(subtask.title)
            .accessibilityValue(subtask.isCompleted ? "Completed" : "Incomplete")

            Button(role: .destructive) {
                onDeleteSubtask(subtask)
            } label: {
                Image(systemName: "minus.circle")
                    .foregroundStyle(LiviiColor.tertiaryInk)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Remove step \(subtask.title)")
        }
        .padding(.horizontal, LiviiSpacing.sm)
        .liviiCardStyle(cornerRadius: LiviiRadius.md)
    }
}
