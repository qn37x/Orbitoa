import SwiftUI

/// Editorial Timeline schedule card showing a proposed task, time eyebrow, timeline steps, and compact CTA.
public struct AICompanionProposalCard: View {
    public let proposal: AICompanionProposedTask
    public let use24Hour: Bool
    public let onAccept: () -> Void
    public let onSkip: (() -> Void)?

    public init(
        proposal: AICompanionProposedTask,
        use24Hour: Bool = false,
        onAccept: @escaping () -> Void,
        onSkip: (() -> Void)? = nil
    ) {
        self.proposal = proposal
        self.use24Hour = use24Hour
        self.onAccept = onAccept
        self.onSkip = onSkip
    }

    private var timeRangeText: String {
        TodayReshuffleEngine.formatTimeRange(
            startTime: proposal.suggestedStartTime,
            durationMinutes: proposal.durationMinutes,
            use24Hour: use24Hour
        )
    }

    private var eyebrowText: String {
        "\(timeRangeText) · \(proposal.section.displayTitle.uppercased())"
    }

    private var cardShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: LiviiRadius.routineCard, style: .continuous)
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: LiviiSpacing.sm) {
            eyebrowRow

            Text(proposal.title)
                .font(LiviiTypography.cardTitle)
                .foregroundStyle(LiviiColor.primaryInk)
                .lineLimit(2)

            if !proposal.subtasks.isEmpty {
                subtaskTimelineList
            }

            footerRow
        }
        .padding(LiviiSpacing.md)
        .background(cardShape.fill(LiviiColor.elevatedSurface))
        .overlay(
            cardShape.strokeBorder(LiviiColor.hairlineBorder, lineWidth: 1)
        )
    }

    private var eyebrowRow: some View {
        HStack(spacing: LiviiSpacing.xs) {
            Text(eyebrowText)
                .font(LiviiTypography.microLabel)
                .tracking(0.6)
                .foregroundStyle(LiviiColor.secondaryInk)
                .lineLimit(1)

            Spacer(minLength: LiviiSpacing.xs)

            statusMark
        }
    }

    private var statusMark: some View {
        Image(systemName: proposal.isAccepted ? "checkmark.seal.fill" : "sparkles")
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(proposal.isAccepted ? LiviiColor.success : LiviiColor.warmCream)
            .accessibilityHidden(true)
    }

    private var subtaskTimelineList: some View {
        let steps = Array(proposal.subtasks.prefix(4))
        return VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                let isLast = index == steps.count - 1
                HStack(alignment: .top, spacing: LiviiSpacing.xs) {
                    timelineRail(isLast: isLast)

                    Text(step)
                        .font(LiviiTypography.caption)
                        .foregroundStyle(LiviiColor.primaryInk.opacity(0.88))
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.bottom, isLast ? 0 : 10)
                }
            }
        }
        .padding(.top, 2)
    }

    private func timelineRail(isLast: Bool) -> some View {
        VStack(spacing: 0) {
            Circle()
                .strokeBorder(LiviiColor.warmCream.opacity(0.65), lineWidth: 1.5)
                .frame(width: 9, height: 9)
                .padding(.top, 3)

            if !isLast {
                Rectangle()
                    .fill(LiviiColor.divider)
                    .frame(width: 1.5)
                    .frame(minHeight: 14, maxHeight: .infinity)
            }
        }
        .frame(width: 12)
        .accessibilityHidden(true)
    }

    private var footerRow: some View {
        HStack(spacing: LiviiSpacing.sm) {
            if let onSkip, !proposal.isAccepted {
                Button("Skip", action: onSkip)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(LiviiColor.secondaryInk)
                    .frame(minHeight: 38)
                    .buttonStyle(.plain)
                    .accessibilityLabel("Skip \(proposal.title)")
            }

            Spacer(minLength: 0)

            acceptButton
        }
        .padding(.top, 2)
    }

    private var acceptButton: some View {
        Button(action: onAccept) {
            HStack(spacing: 6) {
                Image(systemName: proposal.isAccepted ? "checkmark" : "plus")
                    .font(.system(size: 12, weight: .bold))
                    .accessibilityHidden(true)

                Text(proposal.isAccepted ? "Added to Today" : "Add to day")
                    .font(.system(size: 14, weight: .bold))
            }
            .foregroundStyle(proposal.isAccepted ? LiviiColor.success : LiviiColor.invertedInk)
            .padding(.horizontal, 16)
            .frame(minHeight: 38)
            .background(
                Capsule().fill(
                    proposal.isAccepted
                        ? LiviiColor.success.opacity(0.16)
                        : LiviiColor.warmCream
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
}

#Preview("AI Companion Proposal Card — Dark") {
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
                    "Wrap up and celebrate checking it off"
                ],
                isAccepted: false
            ),
            onAccept: {},
            onSkip: {}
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
