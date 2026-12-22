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

    private var cardShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: OrbitoaRadius.card, style: .continuous)
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.sm) {
            headerSection
            taskHierarchySection
            actionRow
        }
        .padding(OrbitoaSpacing.md)
        .background(cardBackground)
        .overlay(
            cardShape.strokeBorder(OrbitoaColor.warmCream.opacity(0.22), lineWidth: 1)
        )
    }

    private var headerSection: some View {
        HStack(alignment: .center, spacing: OrbitoaSpacing.sm) {
            Image(systemName: "sparkles.rectangle.stack.fill")
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(OrbitoaColor.warmCream)
                .frame(width: 38, height: 38)
                .background(OrbitoaColor.oledElevated, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(planTitle)
                    .font(OrbitoaTypography.cardTitle)
                    .foregroundStyle(OrbitoaColor.primaryInk)
                    .lineLimit(2)

                Text("\(proposals.count) tareas principales • \(totalSubtaskCount) subtareas")
                    .font(OrbitoaTypography.caption)
                    .foregroundStyle(OrbitoaColor.secondaryInk)
            }

            Spacer(minLength: 0)
        }
    }

    private var taskHierarchySection: some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.xs) {
            ForEach(proposals) { task in
                planTaskRow(task)
            }
        }
    }

    private func planTaskRow(_ task: AICompanionProposedTask) -> some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.xxs) {
            HStack(alignment: .center, spacing: OrbitoaSpacing.xs) {
                Text(task.emoji)
                    .font(.body)
                    .accessibilityHidden(true)

                Text(task.title)
                    .font(OrbitoaTypography.cardSubtitle.weight(.semibold))
                    .foregroundStyle(OrbitoaColor.primaryInk)
                    .lineLimit(2)

                Spacer(minLength: OrbitoaSpacing.xxs)

                Text("\(task.durationMinutes)m")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(OrbitoaColor.secondaryInk)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(OrbitoaColor.oledSurface, in: Capsule())
                    .fixedSize(horizontal: true, vertical: false)

                priorityChip(for: task.priority)

                Button {
                    onAcceptTask(task.id)
                } label: {
                    Image(systemName: task.isAccepted ? "checkmark.circle.fill" : "plus.circle")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(task.isAccepted ? OrbitoaColor.success : OrbitoaColor.warmCream)
                        .frame(width: 32, height: 32)
                }
                .buttonStyle(.plain)
                .disabled(task.isAccepted)
                .accessibilityLabel(task.isAccepted ? "\(task.title) agregada" : "Agregar \(task.title)")
            }

            if !task.subtasks.isEmpty {
                VStack(alignment: .leading, spacing: 3) {
                    ForEach(Array(task.subtasks.enumerated()), id: \.offset) { _, step in
                        HStack(alignment: .top, spacing: 6) {
                            Image(systemName: "circle")
                                .font(.system(size: 8, weight: .semibold))
                                .foregroundStyle(OrbitoaColor.secondaryInk)
                                .padding(.top, 5)
                                .accessibilityHidden(true)

                            Text(step)
                                .font(OrbitoaTypography.caption)
                                .foregroundStyle(OrbitoaColor.secondaryInk)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .padding(.leading, 26)
            }
        }
        .padding(OrbitoaSpacing.sm)
        .background(
            OrbitoaColor.oledElevated,
            in: RoundedRectangle(cornerRadius: OrbitoaRadius.sm, style: .continuous)
        )
    }

    private func priorityChip(for priority: TaskPriority) -> some View {
        let tint: Color = switch priority {
        case .high: OrbitoaColor.destructive
        case .medium: OrbitoaColor.warmCream
        case .low: OrbitoaColor.secondaryInk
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
        HStack(spacing: OrbitoaSpacing.xs) {
            if unacceptedCount > 0 {
                Button(action: onDismissPlan) {
                    Text("Descartar")
                        .font(OrbitoaTypography.caption.weight(.semibold))
                        .foregroundStyle(OrbitoaColor.secondaryInk)
                        .frame(minHeight: 44)
                        .padding(.horizontal, OrbitoaSpacing.md)
                        .background(OrbitoaColor.oledElevated, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Descartar plan propuesto")
            }

            Button(action: onConfirmAll) {
                HStack(spacing: OrbitoaSpacing.xs) {
                    Image(systemName: unacceptedCount == 0 ? "checkmark.circle.fill" : "checkmark.seal.fill")
                        .font(.system(.subheadline, weight: .semibold))
                        .accessibilityHidden(true)

                    Text(unacceptedCount == 0 ? "Plan agregado" : "Confirmar plan (\(unacceptedCount))")
                        .font(OrbitoaTypography.ctaLabel)
                }
                .foregroundStyle(unacceptedCount == 0 ? OrbitoaColor.success : OrbitoaColor.invertedInk)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(
                    Capsule().fill(
                        unacceptedCount == 0
                            ? OrbitoaColor.success.opacity(0.18)
                            : OrbitoaColor.warmCream
                    )
                )
            }
            .buttonStyle(.plain)
            .disabled(unacceptedCount == 0)
            .accessibilityLabel(unacceptedCount == 0 ? "Plan agregado a To-Do" : "Confirmar y agregar plan")
        }
    }

    @ViewBuilder
    private var cardBackground: some View {
        if reduceTransparency {
            cardShape.fill(OrbitoaColor.oledSurface)
        } else {
            cardShape.fill(OrbitoaColor.oledSurface.opacity(0.96))
        }
    }
}
