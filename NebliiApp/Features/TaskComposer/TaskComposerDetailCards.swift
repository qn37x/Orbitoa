import SwiftUI

/// Neblii AI "Suggest breakdown" button and interactive subtask checklist card.
struct TaskComposerBreakdownCard: View {
    @Binding var newSubtaskTitle: String
    let draftSubtasks: [TaskDraftSubtask]
    let isSuggesting: Bool
    let onSuggestBreakdown: () -> Void
    let onToggleSubtask: (UUID) -> Void
    let onRemoveSubtask: (UUID) -> Void
    let onAddCustomSubtask: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: NebliiSpacing.sm) {
            HStack(spacing: NebliiSpacing.sm) {
                Text("SUBTASKS")
                    .font(NebliiTypography.sectionPill)
                    .tracking(0.8)
                    .foregroundStyle(NebliiColor.secondaryInk)

                Spacer()

                Button(action: onSuggestBreakdown) {
                    HStack(spacing: NebliiSpacing.xxs) {
                        if isSuggesting {
                            ProgressView()
                                .controlSize(.mini)
                                .tint(NebliiColor.invertedInk)
                        } else {
                            Text("✨ Suggest breakdown")
                                .font(NebliiTypography.caption)
                                .fontWeight(.semibold)
                        }
                    }
                    .foregroundStyle(NebliiColor.invertedInk)
                    .padding(.horizontal, NebliiSpacing.sm)
                    .frame(minHeight: 44)
                    .background(
                        Capsule()
                            .fill(NebliiColor.periwinkleAccent)
                    )
                }
                .buttonStyle(.plain)
                .disabled(isSuggesting)
                .accessibilityLabel("Suggest breakdown")
                .accessibilityHint("Generates bite-sized micro-steps tailored to this task")
            }

            if !draftSubtasks.isEmpty {
                VStack(spacing: NebliiSpacing.xs) {
                    ForEach(draftSubtasks) { item in
                        subtaskRow(for: item)
                    }
                }
            }

            HStack(spacing: NebliiSpacing.xs) {
                TextField("Add a custom step…", text: $newSubtaskTitle)
                    .font(NebliiTypography.cardSubtitle)
                    .submitLabel(.done)
                    .onSubmit(onAddCustomSubtask)
                    .padding(.horizontal, NebliiSpacing.sm)
                    .frame(minHeight: 44)
                    .background(
                        RoundedRectangle(cornerRadius: NebliiRadius.sm, style: .continuous)
                            .fill(NebliiColor.canvas)
                    )

                Button(action: onAddCustomSubtask) {
                    Image(systemName: "plus.circle.fill")
                        .font(.title2)
                        .foregroundStyle(NebliiColor.periwinkleAccent)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(newSubtaskTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .accessibilityLabel("Add custom step")
            }
        }
        .padding(NebliiSpacing.md)
        .nebliiCardStyle()
    }

    private func subtaskRow(for item: TaskDraftSubtask) -> some View {
        HStack(spacing: NebliiSpacing.xs) {
            Button {
                onToggleSubtask(item.id)
            } label: {
                HStack(spacing: NebliiSpacing.xs) {
                    Image(systemName: item.isIncluded ? "checkmark.circle.fill" : "circle")
                        .font(.system(.body, weight: .semibold))
                        .foregroundStyle(
                            item.isIncluded ? NebliiColor.periwinkleAccent : NebliiColor.tertiaryInk
                        )
                        .accessibilityHidden(true)

                    Text(item.title)
                        .font(NebliiTypography.cardSubtitle)
                        .foregroundStyle(
                            item.isIncluded ? NebliiColor.primaryInk : NebliiColor.secondaryInk
                        )
                        .strikethrough(!item.isIncluded)
                        .multilineTextAlignment(.leading)

                    Spacer(minLength: NebliiSpacing.xs)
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
                    .foregroundStyle(NebliiColor.tertiaryInk)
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
        VStack(alignment: .leading, spacing: NebliiSpacing.md) {
            VStack(alignment: .leading, spacing: NebliiSpacing.xs) {
                Text("PRIORITY")
                    .font(NebliiTypography.sectionPill)
                    .tracking(0.8)
                    .foregroundStyle(NebliiColor.secondaryInk)

                HStack(spacing: NebliiSpacing.xs) {
                    ForEach(TaskPriority.allCases) { level in
                        let isSelected = priority == level
                        Button {
                            priority = level
                        } label: {
                            Text(level.displayName)
                                .font(NebliiTypography.caption)
                                .fontWeight(.semibold)
                                .foregroundStyle(isSelected ? NebliiColor.invertedInk : NebliiColor.primaryInk)
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .background(
                                    Capsule()
                                        .fill(isSelected ? NebliiColor.primaryInk : NebliiColor.lavenderSurface)
                                )
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(level.displayName) priority")
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                    }
                }
            }

            if !taskLists.isEmpty {
                VStack(alignment: .leading, spacing: NebliiSpacing.xs) {
                    Text("LIST")
                        .font(NebliiTypography.sectionPill)
                        .tracking(0.8)
                        .foregroundStyle(NebliiColor.secondaryInk)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: NebliiSpacing.xs) {
                            listChip(id: nil, label: "No list", emoji: "✨")
                            ForEach(taskLists) { list in
                                listChip(id: list.id, label: list.name, emoji: list.emoji)
                            }
                        }
                    }
                }
            }

            VStack(alignment: .leading, spacing: NebliiSpacing.xs) {
                Text("CATEGORY")
                    .font(NebliiTypography.sectionPill)
                    .tracking(0.8)
                    .foregroundStyle(NebliiColor.secondaryInk)

                TextField("Optional category (e.g. Home, Focus)", text: $categoryText)
                    .font(NebliiTypography.cardSubtitle)
                    .padding(.horizontal, NebliiSpacing.sm)
                    .frame(minHeight: 44)
                    .background(
                        RoundedRectangle(cornerRadius: NebliiRadius.sm, style: .continuous)
                            .fill(NebliiColor.canvas)
                    )
            }
        }
        .padding(NebliiSpacing.md)
        .nebliiCardStyle()
    }

    private func listChip(id: UUID?, label: String, emoji: String) -> some View {
        let isSelected = selectedListID == id
        return Button {
            selectedListID = id
        } label: {
            HStack(spacing: NebliiSpacing.xxs) {
                Text(emoji)
                Text(label)
                    .font(NebliiTypography.caption)
                    .fontWeight(.semibold)
            }
            .foregroundStyle(isSelected ? NebliiColor.invertedInk : NebliiColor.primaryInk)
            .padding(.horizontal, NebliiSpacing.sm)
            .frame(minHeight: 44)
            .background(
                Capsule()
                    .fill(isSelected ? NebliiColor.periwinkleAccent : NebliiColor.lavenderSurface)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("List \(label)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
