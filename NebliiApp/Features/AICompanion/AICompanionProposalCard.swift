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
        RoundedRectangle(cornerRadius: NebliiRadius.card, style: .continuous)
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: NebliiSpacing.sm) {
            headerRow

            if !proposal.subtasks.isEmpty {
                subtaskPreviewList
            }

            acceptButton
        }
        .padding(NebliiSpacing.md)
        .background(cardBackground)
        .overlay(
            cardShape.strokeBorder(NebliiColor.hairlineBorder, lineWidth: 1)
        )
    }

    private var headerRow: some View {
        HStack(alignment: .center, spacing: NebliiSpacing.sm) {
            NebliiIconBadge(
                icon: proposal.emoji,
                color: proposal.badgeColor,
                size: 40
            )

            VStack(alignment: .leading, spacing: NebliiSpacing.xxs) {
                Text(proposal.title)
                    .font(NebliiTypography.cardTitle)
                    .foregroundStyle(NebliiColor.primaryInk)
                    .lineLimit(2)

                HStack(spacing: NebliiSpacing.xs) {
                    Text(timeRangeText)
                        .font(NebliiTypography.caption)
                        .foregroundStyle(NebliiColor.secondaryInk)

                    Text("•")
                        .font(NebliiTypography.caption)
                        .foregroundStyle(NebliiColor.tertiaryInk)
                        .accessibilityHidden(true)

                    Text(proposal.section.displayTitle)
                        .font(NebliiTypography.sectionPill)
                        .foregroundStyle(NebliiColor.cosmicLatte)
                }
            }

            Spacer(minLength: NebliiSpacing.xs)
        }
    }

    private var subtaskPreviewList: some View {
        VStack(alignment: .leading, spacing: NebliiSpacing.xxs) {
            ForEach(Array(proposal.subtasks.prefix(4).enumerated()), id: \.offset) { _, step in
                HStack(alignment: .top, spacing: NebliiSpacing.xs) {
                    Image(systemName: "circle")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(NebliiColor.cosmicLatte.opacity(0.75))
                        .padding(.top, 4)
                        .accessibilityHidden(true)

                    Text(step)
                        .font(NebliiTypography.caption)
                        .foregroundStyle(NebliiColor.primaryInk.opacity(0.9))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(.leading, NebliiSpacing.xxs)
    }

    private var acceptButton: some View {
        Button(action: onAccept) {
            HStack(spacing: NebliiSpacing.xs) {
                Image(systemName: proposal.isAccepted ? "checkmark.circle.fill" : "plus.circle.fill")
                    .font(.system(.subheadline, weight: .semibold))
                    .accessibilityHidden(true)

                Text(proposal.isAccepted ? "Added to Today" : "Add to day")
                    .font(NebliiTypography.ctaLabel)
            }
            .foregroundStyle(proposal.isAccepted ? NebliiColor.success : NebliiColor.cosmicLatteInk)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(
                Capsule()
                    .fill(
                        proposal.isAccepted
                            ? NebliiColor.success.opacity(0.18)
                            : NebliiColor.cosmicLatte
                    )
            )
            .contentShape(Capsule())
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
            cardShape.fill(NebliiColor.oledElevated)
        } else {
            cardShape.fill(NebliiColor.oledElevated.opacity(0.94))
        }
    }
}

#Preview("AI Companion Proposal Card") {
    VStack(spacing: NebliiSpacing.md) {
        AICompanionProposalCard(
            proposal: AICompanionProposedTask(
                title: "Help me prioritize my to-dos by impact and urgency",
                emoji: "✅",
                badgeColor: .cream,
                section: .morning,
                durationMinutes: 30,
                suggestedStartTime: Calendar.current.date(bySettingHour: 8, minute: 0, second: 0, of: Date()),
                subtasks: [
                    "Set up your space and gather what you need",
                    "Take the easiest 5-minute first step",
                    "Keep a steady pace without aiming for perfection",
                    "Wrap up and celebrate checking it off"
                ],
                isAccepted: false
            ),
            onAccept: {}
        )

        AICompanionProposalCard(
            proposal: AICompanionProposedTask(
                title: "And suggest what to tackle first",
                emoji: "✅",
                badgeColor: .cream,
                section: .morning,
                durationMinutes: 30,
                suggestedStartTime: Calendar.current.date(bySettingHour: 8, minute: 35, second: 0, of: Date()),
                subtasks: ["Review top 3 priorities"],
                isAccepted: true
            ),
            onAccept: {}
        )
    }
    .padding(NebliiSpacing.md)
    .background(NebliiColor.canvas.ignoresSafeArea())
    .preferredColorScheme(.dark)
}
