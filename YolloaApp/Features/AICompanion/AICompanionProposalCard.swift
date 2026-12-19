import SwiftUI

/// Interactive schedule card showing a proposed task, time block, micro-steps, and accept CTA.
public struct AICompanionProposalCard: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    public let proposal: AICompanionProposedTask
    public let use24Hour: Bool
    public let onAccept: () -> Void

    public init(
        proposal: AICompanionProposedTask,
        use24Hour: Bool = false,
        onAccept: @escaping () -> Void
    ) {
        self.proposal = proposal
        self.use24Hour = use24Hour
        self.onAccept = onAccept
    }

    private var timeRangeText: String {
        TodayReshuffleEngine.formatTimeRange(
            startTime: proposal.suggestedStartTime,
            durationMinutes: proposal.durationMinutes,
            use24Hour: use24Hour
        )
    }

    private var cardShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: YolloaRadius.card, style: .continuous)
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: YolloaSpacing.sm) {
            headerRow

            if !proposal.subtasks.isEmpty {
                subtaskPreviewList
            }

            acceptButton
        }
        .padding(YolloaSpacing.md)
        .background(cardBackground)
        .overlay(
            cardShape.strokeBorder(YolloaColor.aiSurfaceBorder, lineWidth: 1)
        )
    }

    private var headerRow: some View {
        HStack(alignment: .center, spacing: YolloaSpacing.sm) {
            YolloaIconBadge(
                icon: proposal.emoji,
                color: proposal.badgeColor,
                size: 40
            )

            VStack(alignment: .leading, spacing: YolloaSpacing.xxs) {
                Text(proposal.title)
                    .font(YolloaTypography.cardTitle)
                    .foregroundStyle(Color.white)
                    .lineLimit(2)

                HStack(spacing: YolloaSpacing.xs) {
                    Text(timeRangeText)
                        .font(YolloaTypography.caption)
                        .foregroundStyle(YolloaColor.aiSecondaryInk)

                    Text("•")
                        .font(YolloaTypography.caption)
                        .foregroundStyle(YolloaColor.aiSecondaryInk.opacity(0.6))
                        .accessibilityHidden(true)

                    Text(proposal.section.displayTitle)
                        .font(YolloaTypography.caption)
                        .foregroundStyle(YolloaColor.cosmicLatte)
                }
            }

            Spacer(minLength: YolloaSpacing.xs)
        }
    }

    private var subtaskPreviewList: some View {
        VStack(alignment: .leading, spacing: YolloaSpacing.xxs) {
            ForEach(Array(proposal.subtasks.prefix(4).enumerated()), id: \.offset) { _, step in
                HStack(alignment: .top, spacing: YolloaSpacing.xs) {
                    Image(systemName: "circle")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(YolloaColor.cosmicLatte)
                        .padding(.top, 4)
                        .accessibilityHidden(true)

                    Text(step)
                        .font(YolloaTypography.caption)
                        .foregroundStyle(Color.white.opacity(0.84))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(.leading, YolloaSpacing.xxs)
    }

    private var acceptButton: some View {
        Button(action: onAccept) {
            HStack(spacing: YolloaSpacing.xs) {
                Image(systemName: proposal.isAccepted ? "checkmark.circle.fill" : "plus.circle.fill")
                    .font(.system(.subheadline, weight: .semibold))
                    .accessibilityHidden(true)

                Text(proposal.isAccepted ? "Added to Today" : "Add to day")
                    .font(YolloaTypography.aiPillAction)
            }
            .foregroundStyle(proposal.isAccepted ? YolloaColor.success : YolloaColor.cosmicLatteInk)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(
                Capsule()
                    .fill(
                        proposal.isAccepted
                            ? YolloaColor.success.opacity(0.18)
                            : YolloaColor.cosmicLatte
                    )
            )
            .overlay(
                Capsule()
                    .strokeBorder(
                        proposal.isAccepted ? Color.clear : YolloaColor.cosmicLatteBorder,
                        lineWidth: 1
                    )
            )
        }
        .buttonStyle(.plain)
        .disabled(proposal.isAccepted)
        .accessibilityLabel(proposal.isAccepted ? "\(proposal.title) added to Today" : "Add \(proposal.title) to day")
        .accessibilityHint(
            proposal.isAccepted
                ? "Already scheduled on your timeline"
                : "Schedules this task and its steps onto Today"
        )
    }

    @ViewBuilder
    private var cardBackground: some View {
        if reduceTransparency {
            cardShape.fill(YolloaColor.aiSurfaceElevated)
        } else {
            cardShape.fill(YolloaColor.aiSurfaceElevated.opacity(0.95))
        }
    }
}

#Preview("Proposal Card") {
    AICompanionProposalCard(
        proposal: AICompanionMockData.sampleProposal,
        onAccept: {}
    )
    .padding()
    .background(YolloaColor.aiCanvas)
    .preferredColorScheme(.dark)
}
