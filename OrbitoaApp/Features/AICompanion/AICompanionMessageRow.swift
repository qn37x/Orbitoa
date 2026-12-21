import SwiftUI

/// Renders a single assistant or user chat bubble, attached plan confirmation card, or reshuffle CTA.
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
        HStack(alignment: .bottom, spacing: 0) {
            if message.role == .user {
                Spacer(minLength: 56)
                messageTextBubble
            } else {
                messageTextBubble
                Spacer(minLength: 56)
            }
        }
    }

    private var messageTextBubble: some View {
        let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)
        let isUser = message.role == .user
        let fillColor: Color = isUser ? OrbitoaColor.oledSurface : OrbitoaColor.oledElevated
        let borderColor: Color = isUser
            ? OrbitoaColor.hairlineBorder
            : OrbitoaColor.hairlineBorder

        return formattedMessageText
            .font(.system(size: 17, weight: .regular))
            .lineSpacing(3)
            .foregroundStyle(OrbitoaColor.primaryInk)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 16)
            .padding(.vertical, 13)
            .background(shape.fill(fillColor))
            .overlay(shape.strokeBorder(borderColor, lineWidth: 1))
            .accessibilityLabel("\(isUser ? "You" : "Orbitoa AI"): \(message.text)")
    }

    private var formattedMessageText: Text {
        let cleaned = GemmaActionPlanTextExtractor.sanitizeDisplayMarkdown(message.text)
        let options = AttributedString.MarkdownParsingOptions(
            interpretedSyntax: .inlineOnlyPreservingWhitespace
        )
        if let attributed = try? AttributedString(markdown: cleaned, options: options) {
            return Text(attributed)
        }
        return Text(cleaned)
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
                    .foregroundStyle(OrbitoaColor.cosmicLatteInk)
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .background(OrbitoaColor.cosmicLatte, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Add all \(unacceptedCount) proposed tasks to Today")
                .accessibilityHint("Inserts every unscheduled proposal onto your Today timeline")
            }
        }
    }

    private func reshuffleActionCard(for action: AICompanionSuggestedAction) -> some View {
        let shape = RoundedRectangle(cornerRadius: OrbitoaRadius.card, style: .continuous)
        let noun = action.slotCount == 1 ? "task" : "tasks"

        return VStack(alignment: .leading, spacing: OrbitoaSpacing.sm) {
            HStack(spacing: OrbitoaSpacing.sm) {
                OrbitoaIconBadge(
                    icon: "arrow.triangle.2.circlepath",
                    isSystemImage: true,
                    color: .cream,
                    size: 40
                )

                VStack(alignment: .leading, spacing: OrbitoaSpacing.xxs) {
                    Text("Repack \(action.slotCount) remaining \(noun)")
                        .font(OrbitoaTypography.cardTitle)
                        .foregroundStyle(OrbitoaColor.primaryInk)

                    Text(reshuffleDetailText(for: action))
                        .font(OrbitoaTypography.caption)
                        .foregroundStyle(OrbitoaColor.secondaryInk)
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
                .foregroundStyle(action.isApplied ? OrbitoaColor.success : OrbitoaColor.cosmicLatteInk)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(
                    Capsule().fill(
                        action.isApplied
                            ? OrbitoaColor.success.opacity(0.18)
                            : OrbitoaColor.cosmicLatte
                    )
                )
            }
            .buttonStyle(.plain)
            .disabled(action.isApplied)
            .accessibilityLabel(action.isApplied ? "Day reshuffled" : "Reshuffle Today")
            .accessibilityHint("Applies the repacked timeline slots to your tasks")
        }
        .padding(OrbitoaSpacing.md)
        .background(shape.fill(OrbitoaColor.oledSurface))
        .overlay(shape.strokeBorder(OrbitoaColor.hairlineBorder, lineWidth: 1))
    }

    private func reshuffleDetailText(for action: AICompanionSuggestedAction) -> String {
        if action.movedToNextDayCount > 0 {
            let nextNoun = action.movedToNextDayCount == 1 ? "task" : "tasks"
            return "5-minute breathers • \(action.movedToNextDayCount) \(nextNoun) roll to tomorrow morning"
        }
        return "5-minute breathers • fits comfortably within today"
    }
}
