import SwiftUI

/// Orbitoa AI "Suggest breakdown" button and interactive subtask checklist card.
struct TaskComposerBreakdownCard: View {
    @Binding var newSubtaskTitle: String
    let draftSubtasks: [TaskDraftSubtask]
    let isSuggesting: Bool
    let onSuggestBreakdown: () -> Void
    let onToggleSubtask: (UUID) -> Void
    let onRemoveSubtask: (UUID) -> Void
    let onAddCustomSubtask: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.sm) {
            HStack(spacing: OrbitoaSpacing.sm) {
                Text("SUBTASKS")
                    .font(OrbitoaTypography.sectionPill)
                    .tracking(0.8)
                    .foregroundStyle(OrbitoaColor.secondaryInk)

                Spacer()

                Button(action: onSuggestBreakdown) {
                    HStack(spacing: OrbitoaSpacing.xxs) {
                        Text("✨ Suggest breakdown")
                            .font(OrbitoaTypography.caption)
                            .fontWeight(.semibold)
                    }
                    .foregroundStyle(OrbitoaColor.invertedInk)
                    .padding(.horizontal, OrbitoaSpacing.sm)
                    .frame(minHeight: 44)
                    .background(
                        Capsule()
                            .fill(OrbitoaColor.periwinkleAccent)
                    )
                }
                .buttonStyle(.plain)
                .disabled(isSuggesting)
                .accessibilityLabel("Suggest breakdown")
                .accessibilityHint("Generates bite-sized micro-steps tailored to this task")
            }

            if !draftSubtasks.isEmpty {
                VStack(spacing: OrbitoaSpacing.xs) {
                    ForEach(draftSubtasks) { item in
                        subtaskRow(for: item)
                    }
                }
            }

            HStack(spacing: OrbitoaSpacing.xs) {
                TextField("Add a custom step…", text: $newSubtaskTitle)
                    .font(OrbitoaTypography.cardSubtitle)
                    .submitLabel(.done)
                    .onSubmit(onAddCustomSubtask)
                    .padding(.horizontal, OrbitoaSpacing.sm)
                    .frame(minHeight: 44)
                    .background(
                        RoundedRectangle(cornerRadius: OrbitoaRadius.sm, style: .continuous)
                            .fill(OrbitoaColor.canvas)
                    )

                Button(action: onAddCustomSubtask) {
                    Image(systemName: "plus.circle.fill")
                        .font(.title2)
                        .foregroundStyle(OrbitoaColor.periwinkleAccent)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(newSubtaskTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .accessibilityLabel("Add custom step")
            }
        }
        .padding(OrbitoaSpacing.md)
        .orbitoaCardStyle()
    }

    private func subtaskRow(for item: TaskDraftSubtask) -> some View {
        HStack(spacing: OrbitoaSpacing.xs) {
            Button {
                onToggleSubtask(item.id)
            } label: {
                HStack(spacing: OrbitoaSpacing.xs) {
                    Image(systemName: item.isIncluded ? "checkmark.circle.fill" : "circle")
                        .font(.system(.body, weight: .semibold))
                        .foregroundStyle(
                            item.isIncluded ? OrbitoaColor.periwinkleAccent : OrbitoaColor.tertiaryInk
                        )
                        .accessibilityHidden(true)

                    Text(item.title)
                        .font(OrbitoaTypography.cardSubtitle)
                        .foregroundStyle(
                            item.isIncluded ? OrbitoaColor.primaryInk : OrbitoaColor.secondaryInk
                        )
                        .strikethrough(!item.isIncluded)
                        .multilineTextAlignment(.leading)

                    Spacer(minLength: OrbitoaSpacing.xs)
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
                    .foregroundStyle(OrbitoaColor.tertiaryInk)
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
        VStack(alignment: .leading, spacing: OrbitoaSpacing.md) {
            VStack(alignment: .leading, spacing: OrbitoaSpacing.xs) {
                Text("PRIORITY")
                    .font(OrbitoaTypography.sectionPill)
                    .tracking(0.8)
                    .foregroundStyle(OrbitoaColor.secondaryInk)

                HStack(spacing: OrbitoaSpacing.xs) {
                    ForEach(TaskPriority.allCases) { level in
                        let isSelected = priority == level
                        Button {
                            priority = level
                        } label: {
                            Text(level.displayName)
                                .font(OrbitoaTypography.caption)
                                .fontWeight(.semibold)
                                .foregroundStyle(isSelected ? OrbitoaColor.invertedInk : OrbitoaColor.primaryInk)
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .background(
                                    Capsule()
                                        .fill(isSelected ? OrbitoaColor.primaryInk : OrbitoaColor.lavenderSurface)
                                )
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(level.displayName) priority")
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                    }
                }
            }

            if !taskLists.isEmpty {
                VStack(alignment: .leading, spacing: OrbitoaSpacing.xs) {
                    Text("LIST")
                        .font(OrbitoaTypography.sectionPill)
                        .tracking(0.8)
                        .foregroundStyle(OrbitoaColor.secondaryInk)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: OrbitoaSpacing.xs) {
                            listChip(id: nil, label: "No list", emoji: "✨")
                            ForEach(taskLists) { list in
                                listChip(id: list.id, label: list.name, emoji: list.emoji)
                            }
                        }
                    }
                }
            }

            VStack(alignment: .leading, spacing: OrbitoaSpacing.xs) {
                Text("CATEGORY")
                    .font(OrbitoaTypography.sectionPill)
                    .tracking(0.8)
                    .foregroundStyle(OrbitoaColor.secondaryInk)

                TextField("Optional category (e.g. Home, Focus)", text: $categoryText)
                    .font(OrbitoaTypography.cardSubtitle)
                    .padding(.horizontal, OrbitoaSpacing.sm)
                    .frame(minHeight: 44)
                    .background(
                        RoundedRectangle(cornerRadius: OrbitoaRadius.sm, style: .continuous)
                            .fill(OrbitoaColor.canvas)
                    )
            }
        }
        .padding(OrbitoaSpacing.md)
        .orbitoaCardStyle()
    }

    private func listChip(id: UUID?, label: String, emoji: String) -> some View {
        let isSelected = selectedListID == id
        return Button {
            selectedListID = id
        } label: {
            HStack(spacing: OrbitoaSpacing.xxs) {
                Text(emoji)
                Text(label)
                    .font(OrbitoaTypography.caption)
                    .fontWeight(.semibold)
            }
            .foregroundStyle(isSelected ? OrbitoaColor.invertedInk : OrbitoaColor.primaryInk)
            .padding(.horizontal, OrbitoaSpacing.sm)
            .frame(minHeight: 44)
            .background(
                Capsule()
                    .fill(isSelected ? OrbitoaColor.periwinkleAccent : OrbitoaColor.lavenderSurface)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("List \(label)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
