import SwiftUI

/// Renders a multi-task AI action plan using Editorial Timeline (Variant A) cards and a compact bulk CTA.
public struct AICompanionActionPlanCard: View {
    public let planTitle: String
    public let proposals: [AICompanionProposedTask]
    public let use24Hour: Bool
    public let onConfirmAll: () -> Void
    public let onAcceptTask: (UUID) -> Void
    public let onDismissPlan: () -> Void

    public init(
        planTitle: String,
        proposals: [AICompanionProposedTask],
        use24Hour: Bool = false,
        onConfirmAll: @escaping () -> Void,
        onAcceptTask: @escaping (UUID) -> Void,
        onDismissPlan: @escaping () -> Void = {}
    ) {
        self.planTitle = planTitle
        self.proposals = proposals
        self.use24Hour = use24Hour
        self.onConfirmAll = onConfirmAll
        self.onAcceptTask = onAcceptTask
        self.onDismissPlan = onDismissPlan
    }

    private var unacceptedCount: Int {
        proposals.filter { !$0.isAccepted }.count
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: LiviiSpacing.sm) {
            if !planTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                planHeaderRow
            }

            ForEach(proposals) { proposal in
                AICompanionProposalCard(
                    proposal: proposal,
                    use24Hour: use24Hour,
                    onAccept: { onAcceptTask(proposal.id) }
                )
            }

            if proposals.count > 1 {
                bulkAddFooter
            }
        }
    }

    private var planHeaderRow: some View {
        let count = proposals.count
        let noun = count == 1 ? "TASK" : "TASKS"
        return HStack(alignment: .firstTextBaseline, spacing: LiviiSpacing.xs) {
            VStack(alignment: .leading, spacing: 2) {
                Text("PLAN · \(count) \(noun)")
                    .font(LiviiTypography.microLabel)
                    .tracking(0.6)
                    .foregroundStyle(LiviiColor.secondaryInk)

                Text(planTitle)
                    .font(LiviiTypography.cardTitle)
                    .foregroundStyle(LiviiColor.primaryInk)
                    .lineLimit(2)
            }

            Spacer(minLength: LiviiSpacing.xs)

            if unacceptedCount > 0 {
                Button("Dismiss", action: onDismissPlan)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(LiviiColor.secondaryInk)
                    .buttonStyle(.plain)
                    .accessibilityLabel("Dismiss \(planTitle)")
            }
        }
        .padding(.horizontal, 2)
    }

    private var bulkAddFooter: some View {
        let allAdded = unacceptedCount == 0
        return Button(action: onConfirmAll) {
            HStack(spacing: 6) {
                Image(systemName: allAdded ? "checkmark" : "calendar.badge.plus")
                    .font(.system(size: 13, weight: .bold))
                    .accessibilityHidden(true)

                Text(allAdded ? "Added all to Today" : "Add all to Today (\(unacceptedCount))")
                    .font(.system(size: 14, weight: .bold))
            }
            .foregroundStyle(allAdded ? LiviiColor.success : LiviiColor.invertedInk)
            .frame(maxWidth: .infinity, minHeight: 42)
            .background(
                Capsule().fill(
                    allAdded
                        ? LiviiColor.success.opacity(0.16)
                        : LiviiColor.warmCream
                )
            )
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .disabled(allAdded)
        .accessibilityLabel(
            allAdded
                ? "All tasks from \(planTitle) added to Today"
                : "Add all \(unacceptedCount) tasks to Today"
        )
        .accessibilityHint(
            allAdded
                ? "Already added to your plan"
                : "Adds every task and its steps to Today"
        )
    }
}
