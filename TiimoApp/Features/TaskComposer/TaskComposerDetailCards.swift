import SwiftUI

/// Tiimo AI "Suggest breakdown" button and interactive subtask checklist card.
struct TaskComposerBreakdownCard: View {
    @Binding var newSubtaskTitle: String
    let draftSubtasks: [TaskDraftSubtask]
    let isSuggesting: Bool
    let onSuggestBreakdown: () -> Void
    let onToggleSubtask: (UUID) -> Void
    let onRemoveSubtask: (UUID) -> Void
    let onAddCustomSubtask: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: TiimoSpacing.sm) {
            HStack(spacing: TiimoSpacing.sm) {
                Text("SUBTASKS")
                    .font(TiimoTypography.sectionPill)
                    .tracking(0.8)
                    .foregroundStyle(TiimoColor.secondaryInk)

                Spacer()

                Button(action: onSuggestBreakdown) {
                    HStack(spacing: TiimoSpacing.xxs) {
                        Text("✨ Suggest breakdown")
                            .font(TiimoTypography.caption)
                            .fontWeight(.semibold)
                    }
                    .foregroundStyle(TiimoColor.invertedInk)
                    .padding(.horizontal, TiimoSpacing.sm)
                    .frame(minHeight: 44)
                    .background(
                        Capsule()
                            .fill(TiimoColor.periwinkleAccent)
                    )
                }
                .buttonStyle(.plain)
                .disabled(isSuggesting)
                .accessibilityLabel("Suggest breakdown")
                .accessibilityHint("Generates bite-sized micro-steps tailored to this task")
            }

            if !draftSubtasks.isEmpty {
                VStack(spacing: TiimoSpacing.xs) {
                    ForEach(draftSubtasks) { item in
                        subtaskRow(for: item)
                    }
                }
            }

            HStack(spacing: TiimoSpacing.xs) {
                TextField("Add a custom step…", text: $newSubtaskTitle)
                    .font(TiimoTypography.cardSubtitle)
                    .submitLabel(.done)
                    .onSubmit(onAddCustomSubtask)
                    .padding(.horizontal, TiimoSpacing.sm)
                    .frame(minHeight: 44)
                    .background(
                        RoundedRectangle(cornerRadius: TiimoRadius.sm, style: .continuous)
                            .fill(TiimoColor.canvas)
                    )

                Button(action: onAddCustomSubtask) {
                    Image(systemName: "plus.circle.fill")
                        .font(.title2)
                        .foregroundStyle(TiimoColor.periwinkleAccent)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(newSubtaskTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .accessibilityLabel("Add custom step")
            }
        }
        .padding(TiimoSpacing.md)
        .tiimoCardStyle()
    }

    private func subtaskRow(for item: TaskDraftSubtask) -> some View {
        HStack(spacing: TiimoSpacing.xs) {
            Button {
                onToggleSubtask(item.id)
            } label: {
                HStack(spacing: TiimoSpacing.xs) {
                    Image(systemName: item.isIncluded ? "checkmark.circle.fill" : "circle")
                        .font(.system(.body, weight: .semibold))
                        .foregroundStyle(
                            item.isIncluded ? TiimoColor.periwinkleAccent : TiimoColor.tertiaryInk
                        )
                        .accessibilityHidden(true)

                    Text(item.title)
                        .font(TiimoTypography.cardSubtitle)
                        .foregroundStyle(
                            item.isIncluded ? TiimoColor.primaryInk : TiimoColor.secondaryInk
                        )
                        .strikethrough(!item.isIncluded)
                        .multilineTextAlignment(.leading)

                    Spacer(minLength: TiimoSpacing.xs)
                }
                .frame(minHeight: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(item.title)
            .accessibilityValue(item.isIncluded ? "Included" : "Excluded")

            Button {
                onRemoveSubtask(item.id)
            } label: {
                Image(systemName: "xmark")
                    .font(.system(.caption, weight: .bold))
                    .foregroundStyle(TiimoColor.tertiaryInk)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Remove step \(item.title)")
        }
    }
}

/// Priority, list, and category metadata selector card.
struct TaskComposerDetailsCard: View {
    @Binding var priority: TaskPriority
    @Binding var selectedListID: UUID?
    @Binding var categoryText: String
    let taskLists: [TaskList]

    var body: some View {
        VStack(alignment: .leading, spacing: TiimoSpacing.md) {
            VStack(alignment: .leading, spacing: TiimoSpacing.xs) {
                Text("PRIORITY")
                    .font(TiimoTypography.sectionPill)
                    .tracking(0.8)
                    .foregroundStyle(TiimoColor.secondaryInk)

                HStack(spacing: TiimoSpacing.xs) {
                    ForEach(TaskPriority.allCases) { level in
                        let isSelected = priority == level
                        Button {
                            priority = level
                        } label: {
                            Text(level.displayName)
                                .font(TiimoTypography.caption)
                                .fontWeight(.semibold)
                                .foregroundStyle(isSelected ? TiimoColor.invertedInk : TiimoColor.primaryInk)
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .background(
                                    Capsule()
                                        .fill(isSelected ? TiimoColor.primaryInk : TiimoColor.lavenderSurface)
                                )
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(level.displayName) priority")
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                    }
                }
            }

            if !taskLists.isEmpty {
                VStack(alignment: .leading, spacing: TiimoSpacing.xs) {
                    Text("LIST")
                        .font(TiimoTypography.sectionPill)
                        .tracking(0.8)
                        .foregroundStyle(TiimoColor.secondaryInk)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: TiimoSpacing.xs) {
                            listChip(id: nil, label: "No list", emoji: "✨")
                            ForEach(taskLists) { list in
                                listChip(id: list.id, label: list.name, emoji: list.emoji)
                            }
                        }
                    }
                }
            }

            VStack(alignment: .leading, spacing: TiimoSpacing.xs) {
                Text("CATEGORY")
                    .font(TiimoTypography.sectionPill)
                    .tracking(0.8)
                    .foregroundStyle(TiimoColor.secondaryInk)

                TextField("Optional category (e.g. Home, Focus)", text: $categoryText)
                    .font(TiimoTypography.cardSubtitle)
                    .padding(.horizontal, TiimoSpacing.sm)
                    .frame(minHeight: 44)
                    .background(
                        RoundedRectangle(cornerRadius: TiimoRadius.sm, style: .continuous)
                            .fill(TiimoColor.canvas)
                    )
            }
        }
        .padding(TiimoSpacing.md)
        .tiimoCardStyle()
    }

    private func listChip(id: UUID?, label: String, emoji: String) -> some View {
        let isSelected = selectedListID == id
        return Button {
            selectedListID = id
        } label: {
            HStack(spacing: TiimoSpacing.xxs) {
                Text(emoji)
                Text(label)
                    .font(TiimoTypography.caption)
                    .fontWeight(.semibold)
            }
            .foregroundStyle(isSelected ? TiimoColor.invertedInk : TiimoColor.primaryInk)
            .padding(.horizontal, TiimoSpacing.sm)
            .frame(minHeight: 44)
            .background(
                Capsule()
                    .fill(isSelected ? TiimoColor.periwinkleAccent : TiimoColor.lavenderSurface)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("List \(label)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}