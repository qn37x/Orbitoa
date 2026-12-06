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
        RoundedRectangle(cornerRadius: TiimoRadius.card, style: .continuous)
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: TiimoSpacing.sm) {
            headerRow

            if !proposal.subtasks.isEmpty {
                subtaskPreviewList
            }

            acceptButton
        }
        .padding(TiimoSpacing.md)
        .background(cardBackground)
        .overlay(
            cardShape.strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
        )
    }

    private var headerRow: some View {
        HStack(alignment: .center, spacing: TiimoSpacing.sm) {
            TiimoIconBadge(
                icon: proposal.emoji,
                color: proposal.badgeColor,
                size: 40
            )

            VStack(alignment: .leading, spacing: TiimoSpacing.xxs) {
                Text(proposal.title)
                    .font(TiimoTypography.cardTitle)
                    .foregroundStyle(Color.white)
                    .lineLimit(2)

                HStack(spacing: TiimoSpacing.xs) {
                    Text(timeRangeText)
                        .font(TiimoTypography.caption)
                        .foregroundStyle(Color.white.opacity(0.78))

                    Text("•")
                        .font(TiimoTypography.caption)
                        .foregroundStyle(Color.white.opacity(0.45))
                        .accessibilityHidden(true)

                    Text(proposal.section.displayTitle)
                        .font(TiimoTypography.caption)
                        .foregroundStyle(TiimoColor.hex("#D5C8F8"))
                }
            }

            Spacer(minLength: TiimoSpacing.xs)
        }
    }

    private var subtaskPreviewList: some View {
        VStack(alignment: .leading, spacing: TiimoSpacing.xxs) {
            ForEach(Array(proposal.subtasks.prefix(4).enumerated()), id: \.offset) { _, step in
                HStack(alignment: .top, spacing: TiimoSpacing.xs) {
                    Image(systemName: "circle")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(TiimoColor.hex("#D5C8F8"))
                        .padding(.top, 4)
                        .accessibilityHidden(true)

                    Text(step)
                        .font(TiimoTypography.caption)
                        .foregroundStyle(Color.white.opacity(0.84))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(.leading, TiimoSpacing.xxs)
    }

    private var acceptButton: some View {
        Button(action: onAccept) {
            HStack(spacing: TiimoSpacing.xs) {
                Image(systemName: proposal.isAccepted ? "checkmark.circle.fill" : "plus.circle.fill")
                    .font(.system(.subheadline, weight: .semibold))
                    .accessibilityHidden(true)

                Text(proposal.isAccepted ? "Added to Today" : "Add to day")
                    .font(TiimoTypography.ctaLabel)
            }
            .foregroundStyle(proposal.isAccepted ? TiimoColor.success : Color.white)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(
                Capsule()
                    .fill(
                        proposal.isAccepted
                            ? TiimoColor.success.opacity(0.18)
                            : TiimoColor.periwinkleAccent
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
            cardShape.fill(TiimoColor.hex("#252038"))
        } else {
            cardShape.fill(TiimoColor.hex("#252038").opacity(0.92))
        }
    }
}
