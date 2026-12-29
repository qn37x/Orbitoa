import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Renders a Grok-Bot-styled user or assistant chat row with Cosmic Latte squircle avatar and action cards.
public struct AICompanionMessageRow: View {
    public let message: AICompanionMessage
    public let use24Hour: Bool
    public let canUndoWorkspacePlan: Bool
    public let onAcceptProposal: (UUID) -> Void
    public let onAcceptAll: () -> Void
    public let onApplyReshuffle: () -> Void
    public let onDismissPlan: () -> Void
    public let onToggleWorkspaceChange: (UUID) -> Void
    public let onApplyWorkspacePlan: () -> Void
    public let onUndoWorkspacePlan: (() -> Void)?
    public let onDismissWorkspacePlan: () -> Void

    public init(
        message: AICompanionMessage,
        use24Hour: Bool = false,
        canUndoWorkspacePlan: Bool = false,
        onAcceptProposal: @escaping (UUID) -> Void = { _ in },
        onAcceptAll: @escaping () -> Void = {},
        onApplyReshuffle: @escaping () -> Void = {},
        onDismissPlan: @escaping () -> Void = {},
        onToggleWorkspaceChange: @escaping (UUID) -> Void = { _ in },
        onApplyWorkspacePlan: @escaping () -> Void = {},
        onUndoWorkspacePlan: (() -> Void)? = nil,
        onDismissWorkspacePlan: @escaping () -> Void = {}
    ) {
        self.message = message
        self.use24Hour = use24Hour
        self.canUndoWorkspacePlan = canUndoWorkspacePlan
        self.onAcceptProposal = onAcceptProposal
        self.onAcceptAll = onAcceptAll
        self.onApplyReshuffle = onApplyReshuffle
        self.onDismissPlan = onDismissPlan
        self.onToggleWorkspaceChange = onToggleWorkspaceChange
        self.onApplyWorkspacePlan = onApplyWorkspacePlan
        self.onUndoWorkspacePlan = onUndoWorkspacePlan
        self.onDismissWorkspacePlan = onDismissWorkspacePlan
    }

    private var unacceptedCount: Int {
        message.proposals.filter { !$0.isAccepted }.count
    }

    public var body: some View {
        VStack(
            alignment: message.role == .user ? .trailing : .leading,
            spacing: LiviiSpacing.sm
        ) {
            if !message.attachedImageThumbnails.isEmpty {
                sentImagesStrip
            }

            bubbleRow

            if let planTitle = message.planTitle, !message.proposals.isEmpty {
                AICompanionActionPlanCard(
                    planTitle: planTitle,
                    proposals: message.proposals,
                    use24Hour: use24Hour,
                    onConfirmAll: onAcceptAll,
                    onAcceptTask: onAcceptProposal,
                    onDismissPlan: onDismissPlan
                )
            } else if !message.proposals.isEmpty {
                proposalsSection
            }

            if let workspacePlan = message.workspacePlan, !workspacePlan.operations.isEmpty {
                AICompanionChangePlanCard(
                    plan: workspacePlan,
                    canUndo: canUndoWorkspacePlan,
                    onToggleOperation: onToggleWorkspaceChange,
                    onApply: onApplyWorkspacePlan,
                    onUndo: onUndoWorkspacePlan,
                    onDismiss: onDismissWorkspacePlan
                )
            }

            if let action = message.suggestedAction {
                reshuffleActionCard(for: action)
            }
        }
        .frame(maxWidth: .infinity, alignment: message.role == .user ? .trailing : .leading)
    }

    private var sentImagesStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: LiviiSpacing.xs) {
                ForEach(Array(message.attachedImageThumbnails.enumerated()), id: \.offset) { index, data in
                    sentThumbnailTile(data: data, index: index + 1)
                }
            }
            .frame(maxWidth: .infinity, alignment: message.role == .user ? .trailing : .leading)
        }
    }

    @ViewBuilder
    private func sentThumbnailTile(data: Data, index: Int) -> some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        #if canImport(UIKit)
        if let uiImage = UIImage(data: data) {
            Image(uiImage: uiImage)
                .resizable()
                .scaledToFill()
                .frame(width: 72, height: 72)
                .clipShape(shape)
                .overlay(shape.strokeBorder(LiviiColor.hairlineBorder, lineWidth: 1))
                .accessibilityLabel("Sent photo \(index)")
        } else {
            sentPhotoPlaceholder(shape: shape, index: index)
        }
        #else
        sentPhotoPlaceholder(shape: shape, index: index)
        #endif
    }

    private func sentPhotoPlaceholder(shape: RoundedRectangle, index: Int) -> some View {
        ZStack {
            LiviiColor.oledElevated
            Image(systemName: "photo.fill")
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(LiviiColor.warmCream)
        }
        .frame(width: 72, height: 72)
        .clipShape(shape)
        .overlay(shape.strokeBorder(LiviiColor.hairlineBorder, lineWidth: 1))
        .accessibilityLabel("Sent photo \(index)")
    }

    private var bubbleRow: some View {
        HStack(alignment: .top, spacing: LiviiSpacing.xs) {
            if message.role == .user {
                Spacer(minLength: 52)
                messageTextBubble
            } else {
                LiviiOrbMascotView(mood: .idle, size: 28)
                    .padding(.top, 4)
                messageTextBubble
                Spacer(minLength: 36)
            }
        }
    }

    private var messageTextBubble: some View {
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        let isUser = message.role == .user
        let fillColor: Color = isUser ? LiviiColor.userBubbleFill : LiviiColor.elevatedSurface
        let inkColor: Color = isUser ? LiviiColor.userBubbleInk : LiviiColor.primaryInk
        let borderColor: Color = isUser ? Color.clear : LiviiColor.hairlineBorder

        let cleaned = LiviiActionPlanTextExtractor.sanitizeDisplayMarkdown(message.text)
        let formattedText = Self.formattedBubbleText(cleaned)

        return formattedText
            .font(.system(size: 16, weight: .regular))
            .lineSpacing(3)
            .foregroundStyle(inkColor)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 15)
            .padding(.vertical, 12)
            .background(shape.fill(fillColor))
            .overlay(shape.strokeBorder(borderColor, lineWidth: 1))
            .accessibilityLabel("\(isUser ? "You" : "Livii AI"): \(cleaned)")
    }

    private static func formattedBubbleText(_ text: String) -> Text {
        let options = AttributedString.MarkdownParsingOptions(
            interpretedSyntax: .inlineOnlyPreservingWhitespace
        )
        if let attributed = try? AttributedString(markdown: text, options: options) {
            return Text(attributed)
        }
        return Text(text)
    }

    private var proposalsSection: some View {
        VStack(alignment: .leading, spacing: LiviiSpacing.sm) {
            ForEach(message.proposals) { proposal in
                AICompanionProposalCard(
                    proposal: proposal,
                    use24Hour: use24Hour,
                    onAccept: { onAcceptProposal(proposal.id) }
                )
            }

            if message.proposals.count > 1 && unacceptedCount > 0 {
                Button(action: onAcceptAll) {
                    HStack(spacing: LiviiSpacing.xs) {
                        Image(systemName: "calendar.badge.plus")
                            .font(.system(.subheadline, weight: .semibold))
                            .accessibilityHidden(true)

                        Text("Add all to Today (\(unacceptedCount))")
                            .font(LiviiTypography.ctaLabel)
                    }
                    .foregroundStyle(LiviiColor.cosmicLatteInk)
                    .frame(maxWidth: .infinity, minHeight: 46)
                    .background(LiviiColor.cosmicLatte, in: Capsule())
                    .overlay(Capsule().strokeBorder(LiviiColor.hairlineBorder, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Add all \(unacceptedCount) proposed tasks to Today")
                .accessibilityHint("Inserts every unscheduled proposal onto your Today timeline")
            }
        }
    }

    private func reshuffleActionCard(for action: AICompanionSuggestedAction) -> some View {
        let shape = RoundedRectangle(cornerRadius: LiviiRadius.card, style: .continuous)
        let noun = action.slotCount == 1 ? "task" : "tasks"

        return VStack(alignment: .leading, spacing: LiviiSpacing.sm) {
            HStack(spacing: LiviiSpacing.sm) {
                LiviiIconBadge(
                    icon: "arrow.triangle.2.circlepath",
                    isSystemImage: true,
                    color: .cream,
                    size: 40
                )

                VStack(alignment: .leading, spacing: LiviiSpacing.xxs) {
                    Text("Repack \(action.slotCount) remaining \(noun)")
                        .font(LiviiTypography.cardTitle)
                        .foregroundStyle(LiviiColor.primaryInk)

                    Text(reshuffleDetailText(for: action))
                        .font(LiviiTypography.caption)
                        .foregroundStyle(LiviiColor.secondaryInk)
                }
            }

            Button(action: onApplyReshuffle) {
                HStack(spacing: LiviiSpacing.xs) {
                    Image(systemName: action.isApplied ? "checkmark.circle.fill" : "wand.and.stars")
                        .font(.system(.subheadline, weight: .semibold))
                        .accessibilityHidden(true)

                    Text(action.isApplied ? "Day reshuffled" : "Reshuffle Today")
                        .font(LiviiTypography.ctaLabel)
                }
                .foregroundStyle(action.isApplied ? LiviiColor.success : LiviiColor.cosmicLatteInk)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(
                    Capsule().fill(
                        action.isApplied
                            ? LiviiColor.success.opacity(0.16)
                            : LiviiColor.cosmicLatte
                    )
                )
            }
            .buttonStyle(.plain)
            .disabled(action.isApplied)
            .accessibilityLabel(action.isApplied ? "Day reshuffled" : "Reshuffle Today")
            .accessibilityHint("Applies the repacked timeline slots to your tasks")
        }
        .padding(LiviiSpacing.md)
        .background(shape.fill(LiviiColor.elevatedSurface))
        .overlay(shape.strokeBorder(LiviiColor.hairlineBorder, lineWidth: 1))
    }

    private func reshuffleDetailText(for action: AICompanionSuggestedAction) -> String {
        if action.movedToNextDayCount > 0 {
            let nextNoun = action.movedToNextDayCount == 1 ? "task" : "tasks"
            return "5-minute breathers • \(action.movedToNextDayCount) \(nextNoun) roll to tomorrow morning"
        }
        return "5-minute breathers • fits comfortably within today"
    }
}
