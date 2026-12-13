import SwiftUI

/// Yolloa AI "Suggest breakdown" button and interactive subtask checklist card.
struct TaskComposerBreakdownCard: View {
    @Binding var newSubtaskTitle: String
    let draftSubtasks: [TaskDraftSubtask]
    let isSuggesting: Bool
    let onSuggestBreakdown: () -> Void
    let onToggleSubtask: (UUID) -> Void
    let onRemoveSubtask: (UUID) -> Void
    let onAddCustomSubtask: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: YolloaSpacing.sm) {
            HStack(spacing: YolloaSpacing.sm) {
                Text("SUBTASKS")
                    .font(YolloaTypography.sectionPill)
                    .tracking(0.8)
                    .foregroundStyle(YolloaColor.secondaryInk)

                Spacer()

                Button(action: onSuggestBreakdown) {
                    HStack(spacing: YolloaSpacing.xxs) {
                        Text("✨ Suggest breakdown")
                            .font(YolloaTypography.caption)
                            .fontWeight(.semibold)
                    }
                    .foregroundStyle(YolloaColor.invertedInk)
                    .padding(.horizontal, YolloaSpacing.sm)
                    .frame(minHeight: 44)
                    .background(
                        Capsule()
                            .fill(YolloaColor.periwinkleAccent)
                    )
                }
                .buttonStyle(.plain)
                .disabled(isSuggesting)
                .accessibilityLabel("Suggest breakdown")
                .accessibilityHint("Generates bite-sized micro-steps tailored to this task")
            }

            if !draftSubtasks.isEmpty {
                VStack(spacing: YolloaSpacing.xs) {
                    ForEach(draftSubtasks) { item in
                        subtaskRow(for: item)
                    }
                }
            }

            HStack(spacing: YolloaSpacing.xs) {
                TextField("Add a custom step…", text: $newSubtaskTitle)
                    .font(YolloaTypography.cardSubtitle)
                    .submitLabel(.done)
                    .onSubmit(onAddCustomSubtask)
                    .padding(.horizontal, YolloaSpacing.sm)
                    .frame(minHeight: 44)
                    .background(
                        RoundedRectangle(cornerRadius: YolloaRadius.sm, style: .continuous)
                            .fill(YolloaColor.canvas)
                    )

                Button(action: onAddCustomSubtask) {
                    Image(systemName: "plus.circle.fill")
                        .font(.title2)
                        .foregroundStyle(YolloaColor.periwinkleAccent)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(newSubtaskTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .accessibilityLabel("Add custom step")
            }
        }
        .padding(YolloaSpacing.md)
        .yolloaCardStyle()
    }

    private func subtaskRow(for item: TaskDraftSubtask) -> some View {
        HStack(spacing: YolloaSpacing.xs) {
            Button {
                onToggleSubtask(item.id)
            } label: {
                HStack(spacing: YolloaSpacing.xs) {
                    Image(systemName: item.isIncluded ? "checkmark.circle.fill" : "circle")
                        .font(.system(.body, weight: .semibold))
                        .foregroundStyle(
                            item.isIncluded ? YolloaColor.periwinkleAccent : YolloaColor.tertiaryInk
                        )
                        .accessibilityHidden(true)

                    Text(item.title)
                        .font(YolloaTypography.cardSubtitle)
                        .foregroundStyle(
                            item.isIncluded ? YolloaColor.primaryInk : YolloaColor.secondaryInk
                        )
                        .strikethrough(!item.isIncluded)
                        .multilineTextAlignment(.leading)

                    Spacer(minLength: YolloaSpacing.xs)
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
                    .foregroundStyle(YolloaColor.tertiaryInk)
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
        VStack(alignment: .leading, spacing: YolloaSpacing.md) {
            VStack(alignment: .leading, spacing: YolloaSpacing.xs) {
                Text("PRIORITY")
                    .font(YolloaTypography.sectionPill)
                    .tracking(0.8)
                    .foregroundStyle(YolloaColor.secondaryInk)

                HStack(spacing: YolloaSpacing.xs) {
                    ForEach(TaskPriority.allCases) { level in
                        let isSelected = priority == level
                        Button {
                            priority = level
                        } label: {
                            Text(level.displayName)
                                .font(YolloaTypography.caption)
                                .fontWeight(.semibold)
                                .foregroundStyle(isSelected ? YolloaColor.invertedInk : YolloaColor.primaryInk)
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .background(
                                    Capsule()
                                        .fill(isSelected ? YolloaColor.primaryInk : YolloaColor.lavenderSurface)
                                )
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(level.displayName) priority")
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                    }
                }
            }

            if !taskLists.isEmpty {
                VStack(alignment: .leading, spacing: YolloaSpacing.xs) {
                    Text("LIST")
                        .font(YolloaTypography.sectionPill)
                        .tracking(0.8)
                        .foregroundStyle(YolloaColor.secondaryInk)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: YolloaSpacing.xs) {
                            listChip(id: nil, label: "No list", emoji: "✨")
                            ForEach(taskLists) { list in
                                listChip(id: list.id, label: list.name, emoji: list.emoji)
                            }
                        }
                    }
                }
            }

            VStack(alignment: .leading, spacing: YolloaSpacing.xs) {
                Text("CATEGORY")
                    .font(YolloaTypography.sectionPill)
                    .tracking(0.8)
                    .foregroundStyle(YolloaColor.secondaryInk)

                TextField("Optional category (e.g. Home, Focus)", text: $categoryText)
                    .font(YolloaTypography.cardSubtitle)
                    .padding(.horizontal, YolloaSpacing.sm)
                    .frame(minHeight: 44)
                    .background(
                        RoundedRectangle(cornerRadius: YolloaRadius.sm, style: .continuous)
                            .fill(YolloaColor.canvas)
                    )
            }
        }
        .padding(YolloaSpacing.md)
        .yolloaCardStyle()
    }

    private func listChip(id: UUID?, label: String, emoji: String) -> some View {
        let isSelected = selectedListID == id
        return Button {
            selectedListID = id
        } label: {
            HStack(spacing: YolloaSpacing.xxs) {
                Text(emoji)
                Text(label)
                    .font(YolloaTypography.caption)
                    .fontWeight(.semibold)
            }
            .foregroundStyle(isSelected ? YolloaColor.invertedInk : YolloaColor.primaryInk)
            .padding(.horizontal, YolloaSpacing.sm)
            .frame(minHeight: 44)
            .background(
                Capsule()
                    .fill(isSelected ? YolloaColor.periwinkleAccent : YolloaColor.lavenderSurface)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("List \(label)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
