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
        RoundedRectangle(cornerRadius: LiviiRadius.card, style: .continuous)
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: LiviiSpacing.sm) {
            headerRow

            if !proposal.subtasks.isEmpty {
                subtaskPreviewList
            }

            acceptButton
        }
        .padding(LiviiSpacing.md)
        .background(cardBackground)
        .overlay(
            cardShape.strokeBorder(LiviiColor.hairlineBorder, lineWidth: 1)
        )
    }

    private var headerRow: some View {
        HStack(alignment: .center, spacing: LiviiSpacing.sm) {
            LiviiIconBadge(
                icon: proposal.emoji,
                color: proposal.badgeColor,
                size: 40
            )

            VStack(alignment: .leading, spacing: LiviiSpacing.xxs) {
                Text(proposal.title)
                    .font(LiviiTypography.cardTitle)
                    .foregroundStyle(LiviiColor.primaryInk)
                    .lineLimit(2)

                HStack(spacing: LiviiSpacing.xs) {
                    Text(timeRangeText)
                        .font(LiviiTypography.caption)
                        .foregroundStyle(LiviiColor.secondaryInk)

                    Text("•")
                        .font(LiviiTypography.caption)
                        .foregroundStyle(LiviiColor.tertiaryInk)
                        .accessibilityHidden(true)

                    Text(proposal.section.displayTitle)
                        .font(LiviiTypography.sectionPill)
                        .foregroundStyle(LiviiColor.warmCream)
                }
            }

            Spacer(minLength: LiviiSpacing.xs)
        }
    }

    private var subtaskPreviewList: some View {
        VStack(alignment: .leading, spacing: LiviiSpacing.xxs) {
            ForEach(Array(proposal.subtasks.prefix(4).enumerated()), id: \.offset) { _, step in
                HStack(alignment: .top, spacing: LiviiSpacing.xs) {
                    Image(systemName: "circle")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(LiviiColor.warmCream.opacity(0.75))
                        .padding(.top, 4)
                        .accessibilityHidden(true)

                    Text(step)
                        .font(LiviiTypography.caption)
                        .foregroundStyle(LiviiColor.primaryInk.opacity(0.9))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(.leading, LiviiSpacing.xxs)
    }

    private var acceptButton: some View {
        Button(action: onAccept) {
            HStack(spacing: LiviiSpacing.xs) {
                Image(systemName: proposal.isAccepted ? "checkmark.circle.fill" : "plus.circle.fill")
                    .font(.system(.subheadline, weight: .semibold))
                    .accessibilityHidden(true)

                Text(proposal.isAccepted ? "Added to Today" : "Add to day")
                    .font(LiviiTypography.ctaLabel)
            }
            .foregroundStyle(proposal.isAccepted ? LiviiColor.success : LiviiColor.cosmicLatteInk)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(
                Capsule()
                    .fill(
                        proposal.isAccepted
                            ? LiviiColor.success.opacity(0.18)
                            : LiviiColor.cosmicLatte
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
            cardShape.fill(LiviiColor.oledElevated)
        } else {
            cardShape.fill(LiviiColor.oledElevated.opacity(0.94))
        }
    }
}

#Preview("AI Companion Proposal Card") {
    VStack(spacing: LiviiSpacing.md) {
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
    .padding(LiviiSpacing.md)
    .background(LiviiColor.canvas.ignoresSafeArea())
    .preferredColorScheme(.dark)
}
