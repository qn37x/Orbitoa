import SwiftUI

struct TodoTaskSubtasksSection: View {
    let task: NebliiTask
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
        VStack(alignment: .leading, spacing: NebliiSpacing.xs) {
            HStack {
                Text("Checklist")
                    .font(NebliiTypography.cardTitle)
                    .foregroundStyle(NebliiColor.primaryInk)
                Spacer()
                if !task.isDeleted, task.modelContext != nil, !task.subtasks.isEmpty {
                    Text("\(task.completedSubtaskCount)/\(task.subtasks.count)")
                        .font(NebliiTypography.caption)
                        .foregroundStyle(NebliiColor.secondaryInk)
                }
                if let onSuggestSubtasks, canSuggestSubtasks {
                    Button(action: onSuggestSubtasks) {
                        HStack(spacing: 4) {
                            if isSuggestingSubtasks {
                                ProgressView()
                                    .controlSize(.mini)
                                    .tint(NebliiColor.warmCream)
                            } else {
                                Image(systemName: "sparkles")
                                    .font(.caption.weight(.semibold))
                                Text("Suggest")
                                    .font(NebliiTypography.caption.weight(.semibold))
                            }
                        }
                        .foregroundStyle(NebliiColor.warmCream)
                        .padding(.horizontal, NebliiSpacing.sm)
                        .frame(minHeight: 32)
                        .background(NebliiColor.elevatedSurface, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(isSuggestingSubtasks)
                    .accessibilityLabel("Suggest relevant subtasks")
                }
            }

            if let suggestionFeedback {
                Text(suggestionFeedback)
                    .font(NebliiTypography.caption)
                    .foregroundStyle(NebliiColor.tertiaryInk)
            }

            VStack(spacing: NebliiSpacing.xs) {
                ForEach(sortedSubtasks) { subtask in
                    subtaskRow(subtask)
                }

                HStack(spacing: NebliiSpacing.xs) {
                    TextField("Add a step...", text: $newSubtaskTitle)
                        .font(NebliiTypography.cardSubtitle)
                        .padding(.horizontal, NebliiSpacing.md)
                        .frame(minHeight: 44)
                        .nebliiCardStyle(cornerRadius: NebliiRadius.md)
                        .onSubmit(onAddSubtask)
                        .accessibilityLabel("New checklist step")

                    Button(action: onAddSubtask) {
                        Image(systemName: "plus")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(NebliiColor.invertedInk)
                            .frame(width: 44, height: 44)
                            .background(
                                TodoOrganizationEngine.normalizedNonEmpty(newSubtaskTitle) == nil
                                    ? NebliiColor.tertiaryInk
                                    : NebliiColor.periwinkleAccent,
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
        HStack(spacing: NebliiSpacing.xs) {
            Button {
                onToggleSubtask(subtask)
            } label: {
                HStack(spacing: NebliiSpacing.sm) {
                    Image(
                        systemName: subtask.isCompleted ? "checkmark.circle.fill" : "circle"
                    )
                    .font(.body.weight(.semibold))
                    .foregroundStyle(
                        subtask.isCompleted ? NebliiColor.success : NebliiColor.tertiaryInk
                    )

                    Text(subtask.title)
                        .font(NebliiTypography.cardSubtitle)
                        .foregroundStyle(
                            subtask.isCompleted ? NebliiColor.secondaryInk : NebliiColor.primaryInk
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
                    .foregroundStyle(NebliiColor.tertiaryInk)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Remove step \(subtask.title)")
        }
        .padding(.horizontal, NebliiSpacing.sm)
        .nebliiCardStyle(cornerRadius: NebliiRadius.md)
    }
}
