import SwiftUI

/// Renders a single assistant or user chat bubble, attached proposal cards, or reshuffle CTA.
public struct AICompanionMessageRow: View {
    public let message: AICompanionMessage
    public let use24Hour: Bool
    public let onAcceptProposal: (UUID) -> Void
    public let onAcceptAll: () -> Void
    public let onApplyReshuffle: () -> Void
    public let onDismissPlan: () -> Void

    public init(
        message: AICompanionMessage,
        use24Hour: Bool = false,
        onAcceptProposal: @escaping (UUID) -> Void = { _ in },
        onAcceptAll: @escaping () -> Void = {},
        onApplyReshuffle: @escaping () -> Void = {},
        onDismissPlan: @escaping () -> Void = {}
    ) {
        self.message = message
        self.use24Hour = use24Hour
        self.onAcceptProposal = onAcceptProposal
        self.onAcceptAll = onAcceptAll
        self.onApplyReshuffle = onApplyReshuffle
        self.onDismissPlan = onDismissPlan
    }

    private var unacceptedCount: Int {
        message.proposals.filter { !$0.isAccepted }.count
    }

    public var body: some View {
        VStack(
            alignment: message.role == .user ? .trailing : .leading,
            spacing: OrbitoaSpacing.sm
        ) {
            bubbleRow

            if let planTitle = message.planTitle, !message.proposals.isEmpty {
                AICompanionActionPlanCard(
                    planTitle: planTitle,
                    proposals: message.proposals,
                    onConfirmAll: onAcceptAll,
                    onAcceptTask: onAcceptProposal,
                    onDismissPlan: onDismissPlan
                )
                .padding(.leading, 36)
            } else if !message.proposals.isEmpty {
                proposalsSection
            }

            if let action = message.suggestedAction {
                reshuffleActionCard(for: action)
            }
        }
        .frame(maxWidth: .infinity, alignment: message.role == .user ? .trailing : .leading)
    }

    private var bubbleRow: some View {
        HStack(alignment: .bottom, spacing: OrbitoaSpacing.xs) {
            if message.role == .user {
                Spacer(minLength: 44)
                messageTextBubble
            } else {
                OrbitoaOrbMascotView(mood: .idle, size: 28)
                    .padding(.bottom, 2)
                messageTextBubble
                Spacer(minLength: 28)
            }
        }
    }

    private var messageTextBubble: some View {
        let shape = RoundedRectangle(cornerRadius: OrbitoaRadius.card, style: .continuous)
        return Text(message.text)
            .font(OrbitoaTypography.cardSubtitle)
            .foregroundStyle(Color.white)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, OrbitoaSpacing.md)
            .padding(.vertical, OrbitoaSpacing.sm)
            .background(
                shape.fill(message.role == .user ? OrbitoaColor.aiUserBubble : OrbitoaColor.aiBubble)
            )
            .accessibilityLabel("\(message.role == .user ? "You" : "Orbitoa AI"): \(message.text)")
    }

    private var proposalsSection: some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.sm) {
            ForEach(message.proposals) { proposal in
                AICompanionProposalCard(
                    proposal: proposal,
                    use24Hour: use24Hour,
                    onAccept: { onAcceptProposal(proposal.id) }
                )
            }

            if message.proposals.count > 1 && unacceptedCount > 0 {
                Button(action: onAcceptAll) {
                    HStack(spacing: OrbitoaSpacing.xs) {
                        Image(systemName: "calendar.badge.plus")
                            .font(.system(.subheadline, weight: .semibold))
                            .accessibilityHidden(true)

                        Text("Add all to Today (\(unacceptedCount))")
                            .font(OrbitoaTypography.ctaLabel)
                    }
                    .foregroundStyle(Color.white)
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .background(OrbitoaColor.aiUserBubble, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Add all \(unacceptedCount) proposed tasks to Today")
                .accessibilityHint("Inserts every unscheduled proposal onto your Today timeline")
            }
        }
        .padding(.leading, 36)
    }

    private func reshuffleActionCard(for action: AICompanionSuggestedAction) -> some View {
        let shape = RoundedRectangle(cornerRadius: OrbitoaRadius.card, style: .continuous)
        let noun = action.slotCount == 1 ? "task" : "tasks"

        return VStack(alignment: .leading, spacing: OrbitoaSpacing.sm) {
            HStack(spacing: OrbitoaSpacing.sm) {
                OrbitoaIconBadge(
                    icon: "arrow.triangle.2.circlepath",
                    isSystemImage: true,
                    color: .lavender,
                    size: 40
                )

                VStack(alignment: .leading, spacing: OrbitoaSpacing.xxs) {
                    Text("Repack \(action.slotCount) remaining \(noun)")
                        .font(OrbitoaTypography.cardTitle)
                        .foregroundStyle(Color.white)

                    Text(reshuffleDetailText(for: action))
                        .font(OrbitoaTypography.caption)
                        .foregroundStyle(Color.white.opacity(0.78))
                }
            }

            Button(action: onApplyReshuffle) {
                HStack(spacing: OrbitoaSpacing.xs) {
                    Image(systemName: action.isApplied ? "checkmark.circle.fill" : "wand.and.stars")
                        .font(.system(.subheadline, weight: .semibold))
                        .accessibilityHidden(true)

                    Text(action.isApplied ? "Day reshuffled" : "Reshuffle Today")
                        .font(OrbitoaTypography.ctaLabel)
                }
                .foregroundStyle(action.isApplied ? OrbitoaColor.success : Color.white)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(
                    Capsule().fill(
                        action.isApplied
                            ? OrbitoaColor.success.opacity(0.18)
                            : OrbitoaColor.periwinkleAccent
                    )
                )
            }
            .buttonStyle(.plain)
            .disabled(action.isApplied)
            .accessibilityLabel(action.isApplied ? "Day reshuffled" : "Reshuffle Today")
            .accessibilityHint("Applies the repacked timeline slots to your tasks")
        }
        .padding(OrbitoaSpacing.md)
        .background(shape.fill(OrbitoaColor.hex("#252038")))
        .overlay(shape.strokeBorder(Color.white.opacity(0.12), lineWidth: 1))
        .padding(.leading, 36)
    }

    private func reshuffleDetailText(for action: AICompanionSuggestedAction) -> String {
        if action.movedToNextDayCount > 0 {
            let nextNoun = action.movedToNextDayCount == 1 ? "task" : "tasks"
            return "5-minute breathers • \(action.movedToNextDayCount) \(nextNoun) roll to tomorrow morning"
        }
        return "5-minute breathers • fits comfortably within today"
    }
}
