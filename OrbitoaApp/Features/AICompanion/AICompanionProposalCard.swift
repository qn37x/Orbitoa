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
        RoundedRectangle(cornerRadius: OrbitoaRadius.card, style: .continuous)
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.sm) {
            headerRow

            if !proposal.subtasks.isEmpty {
                subtaskPreviewList
            }

            acceptButton
        }
        .padding(OrbitoaSpacing.md)
        .background(cardBackground)
        .overlay(
            cardShape.strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
        )
    }

    private var headerRow: some View {
        HStack(alignment: .center, spacing: OrbitoaSpacing.sm) {
            OrbitoaIconBadge(
                icon: proposal.emoji,
                color: proposal.badgeColor,
                size: 40
            )

            VStack(alignment: .leading, spacing: OrbitoaSpacing.xxs) {
                Text(proposal.title)
                    .font(OrbitoaTypography.cardTitle)
                    .foregroundStyle(Color.white)
                    .lineLimit(2)

                HStack(spacing: OrbitoaSpacing.xs) {
                    Text(timeRangeText)
                        .font(OrbitoaTypography.caption)
                        .foregroundStyle(Color.white.opacity(0.78))

                    Text("•")
                        .font(OrbitoaTypography.caption)
                        .foregroundStyle(Color.white.opacity(0.45))
                        .accessibilityHidden(true)

                    Text(proposal.section.displayTitle)
                        .font(OrbitoaTypography.caption)
                        .foregroundStyle(OrbitoaColor.hex("#D5C8F8"))
                }
            }

            Spacer(minLength: OrbitoaSpacing.xs)
        }
    }

    private var subtaskPreviewList: some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.xxs) {
            ForEach(Array(proposal.subtasks.prefix(4).enumerated()), id: \.offset) { _, step in
                HStack(alignment: .top, spacing: OrbitoaSpacing.xs) {
                    Image(systemName: "circle")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(OrbitoaColor.hex("#D5C8F8"))
                        .padding(.top, 4)
                        .accessibilityHidden(true)

                    Text(step)
                        .font(OrbitoaTypography.caption)
                        .foregroundStyle(Color.white.opacity(0.84))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(.leading, OrbitoaSpacing.xxs)
    }

    private var acceptButton: some View {
        Button(action: onAccept) {
            HStack(spacing: OrbitoaSpacing.xs) {
                Image(systemName: proposal.isAccepted ? "checkmark.circle.fill" : "plus.circle.fill")
                    .font(.system(.subheadline, weight: .semibold))
                    .accessibilityHidden(true)

                Text(proposal.isAccepted ? "Added to Today" : "Add to day")
                    .font(OrbitoaTypography.ctaLabel)
            }
            .foregroundStyle(proposal.isAccepted ? OrbitoaColor.success : Color.white)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(
                Capsule()
                    .fill(
                        proposal.isAccepted
                            ? OrbitoaColor.success.opacity(0.18)
                            : OrbitoaColor.periwinkleAccent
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
            cardShape.fill(OrbitoaColor.hex("#252038"))
        } else {
            cardShape.fill(OrbitoaColor.hex("#252038").opacity(0.92))
        }
    }
}
