import SwiftUI

/// Interactive confirmation preview card for a multi-task strategic plan before persisting to SwiftData.
public struct AICompanionActionPlanCard: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    public let planTitle: String
    public let proposals: [AICompanionProposedTask]
    public let onConfirmAll: () -> Void
    public let onAcceptTask: (UUID) -> Void
    public let onDismissPlan: () -> Void

    public init(
        planTitle: String,
        proposals: [AICompanionProposedTask],
        onConfirmAll: @escaping () -> Void,
        onAcceptTask: @escaping (UUID) -> Void,
        onDismissPlan: @escaping () -> Void
    ) {
        self.planTitle = planTitle
        self.proposals = proposals
        self.onConfirmAll = onConfirmAll
        self.onAcceptTask = onAcceptTask
        self.onDismissPlan = onDismissPlan
    }

    private var unacceptedCount: Int {
        proposals.filter { !$0.isAccepted }.count
    }

    private var totalSubtaskCount: Int {
        proposals.reduce(0) { $0 + $1.subtasks.count }
    }

    private var planSummaryLabel: String {
        let taskWord = proposals.count == 1 ? "main task" : "main tasks"
        let subWord = totalSubtaskCount == 1 ? "subtask" : "subtasks"
        return "\(proposals.count) \(taskWord) • \(totalSubtaskCount) \(subWord)"
    }

    private var cardShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: NebliiRadius.card, style: .continuous)
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: NebliiSpacing.sm) {
            headerSection
            taskHierarchySection
            actionRow
        }
        .padding(NebliiSpacing.md)
        .background(cardBackground)
        .overlay(
            cardShape.strokeBorder(NebliiColor.warmCream.opacity(0.22), lineWidth: 1)
        )
    }

    private var headerSection: some View {
        HStack(alignment: .center, spacing: NebliiSpacing.sm) {
            Image(systemName: "sparkles.rectangle.stack.fill")
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(NebliiColor.warmCream)
                .frame(width: 38, height: 38)
                .background(NebliiColor.oledElevated, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(planTitle)
                    .font(NebliiTypography.cardTitle)
                    .foregroundStyle(NebliiColor.primaryInk)
                    .lineLimit(2)

                Text(planSummaryLabel)
                    .font(NebliiTypography.caption)
                    .foregroundStyle(NebliiColor.secondaryInk)
            }

            Spacer(minLength: 0)
        }
    }

    private var taskHierarchySection: some View {
        VStack(alignment: .leading, spacing: NebliiSpacing.xs) {
            ForEach(proposals) { task in
                planTaskRow(task)
            }
        }
    }

    private func planTaskRow(_ task: AICompanionProposedTask) -> some View {
        VStack(alignment: .leading, spacing: NebliiSpacing.xxs) {
            HStack(alignment: .center, spacing: NebliiSpacing.xs) {
                Text(task.emoji)
                    .font(.body)
                    .accessibilityHidden(true)

                Text(task.title)
                    .font(NebliiTypography.cardSubtitle.weight(.semibold))
                    .foregroundStyle(NebliiColor.primaryInk)
                    .lineLimit(2)

                Spacer(minLength: NebliiSpacing.xxs)

                Text("\(task.durationMinutes)m")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(NebliiColor.secondaryInk)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(NebliiColor.oledSurface, in: Capsule())
                    .fixedSize(horizontal: true, vertical: false)

                priorityChip(for: task.priority)

                Button {
                    onAcceptTask(task.id)
                } label: {
                    Image(systemName: task.isAccepted ? "checkmark.circle.fill" : "plus.circle")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(task.isAccepted ? NebliiColor.success : NebliiColor.warmCream)
                        .frame(width: 32, height: 32)
                }
                .buttonStyle(.plain)
                .disabled(task.isAccepted)
                .accessibilityLabel(task.isAccepted ? "\(task.title) added" : "Add \(task.title)")
            }

            if !task.subtasks.isEmpty {
                VStack(alignment: .leading, spacing: 3) {
                    ForEach(Array(task.subtasks.enumerated()), id: \.offset) { _, step in
                        HStack(alignment: .top, spacing: 6) {
                            Image(systemName: "circle")
                                .font(.system(size: 8, weight: .semibold))
                                .foregroundStyle(NebliiColor.secondaryInk)
                                .padding(.top, 5)
                                .accessibilityHidden(true)

                            Text(step)
                                .font(NebliiTypography.caption)
                                .foregroundStyle(NebliiColor.secondaryInk)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .padding(.leading, 26)
            }
        }
        .padding(NebliiSpacing.sm)
        .background(
            NebliiColor.oledElevated,
            in: RoundedRectangle(cornerRadius: NebliiRadius.sm, style: .continuous)
        )
    }

    private func priorityChip(for priority: TaskPriority) -> some View {
        let tint: Color = switch priority {
        case .high: NebliiColor.destructive
        case .medium: NebliiColor.warmCream
        case .low: NebliiColor.secondaryInk
        }
        return Text(priority.displayName.uppercased())
            .font(.system(size: 10, weight: .bold))
            .foregroundStyle(tint)
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(tint.opacity(0.16), in: Capsule())
            .fixedSize(horizontal: true, vertical: false)
    }

    private var actionRow: some View {
        HStack(spacing: NebliiSpacing.xs) {
            if unacceptedCount > 0 {
                Button(action: onDismissPlan) {
                    Text("Dismiss")
                        .font(NebliiTypography.caption.weight(.semibold))
                        .foregroundStyle(NebliiColor.secondaryInk)
                        .frame(minHeight: 44)
                        .padding(.horizontal, NebliiSpacing.md)
                        .background(NebliiColor.oledElevated, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Dismiss proposed plan")
            }

            Button(action: onConfirmAll) {
                HStack(spacing: NebliiSpacing.xs) {
                    Image(systemName: unacceptedCount == 0 ? "checkmark.circle.fill" : "checkmark.seal.fill")
                        .font(.system(.subheadline, weight: .semibold))
                        .accessibilityHidden(true)

                    Text(unacceptedCount == 0 ? "Plan added" : "Confirm plan (\(unacceptedCount))")
                        .font(NebliiTypography.ctaLabel)
                }
                .foregroundStyle(unacceptedCount == 0 ? NebliiColor.success : NebliiColor.invertedInk)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(
                    Capsule().fill(
                        unacceptedCount == 0
                            ? NebliiColor.success.opacity(0.18)
                            : NebliiColor.warmCream
                    )
                )
            }
            .buttonStyle(.plain)
            .disabled(unacceptedCount == 0)
            .accessibilityLabel(unacceptedCount == 0 ? "Plan added to To-Do" : "Confirm and add plan")
        }
    }

    @ViewBuilder
    private var cardBackground: some View {
        if reduceTransparency {
            cardShape.fill(NebliiColor.oledSurface)
        } else {
            cardShape.fill(NebliiColor.oledSurface.opacity(0.96))
        }
    }
}
