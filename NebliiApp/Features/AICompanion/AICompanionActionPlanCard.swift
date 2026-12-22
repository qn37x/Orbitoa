import SwiftUI

/// Renders a multi-task AI action plan using Neblii's standard individual proposal cards and bulk Today CTA.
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
        VStack(alignment: .leading, spacing: NebliiSpacing.sm) {
            ForEach(proposals) { proposal in
                AICompanionProposalCard(
                    proposal: proposal,
                    use24Hour: use24Hour,
                    onAccept: { onAcceptTask(proposal.id) }
                )
            }

            if proposals.count > 1 {
                bulkAddButton
            }
        }
    }

    private var bulkAddButton: some View {
        let allAdded = unacceptedCount == 0
        return Button(action: onConfirmAll) {
            HStack(spacing: NebliiSpacing.xs) {
                Image(systemName: allAdded ? "checkmark.circle.fill" : "calendar.badge.plus")
                    .font(.system(.subheadline, weight: .semibold))
                    .accessibilityHidden(true)

                Text(allAdded ? "Added all to Today" : "Add all to Today (\(unacceptedCount))")
                    .font(NebliiTypography.ctaLabel)
            }
            .foregroundStyle(allAdded ? NebliiColor.success : NebliiColor.cosmicLatteInk)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(
                Capsule().fill(
                    allAdded
                        ? NebliiColor.success.opacity(0.18)
                        : NebliiColor.cosmicLatte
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
