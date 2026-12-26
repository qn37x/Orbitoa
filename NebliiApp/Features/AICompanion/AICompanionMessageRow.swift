import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Renders a single assistant or user chat bubble, attached plan confirmation card, or reshuffle CTA.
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

    // swiftlint:disable:next function_parameter_count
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
            spacing: NebliiSpacing.sm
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
            HStack(spacing: NebliiSpacing.xs) {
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
                .overlay(shape.strokeBorder(NebliiColor.hairlineBorder, lineWidth: 1))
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
            NebliiColor.oledElevated
            Image(systemName: "photo.fill")
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(NebliiColor.warmCream)
        }
        .frame(width: 72, height: 72)
        .clipShape(shape)
        .overlay(shape.strokeBorder(NebliiColor.hairlineBorder, lineWidth: 1))
        .accessibilityLabel("Sent photo \(index)")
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
        let fillColor: Color = isUser ? NebliiColor.oledSurface : NebliiColor.oledElevated
        let borderColor: Color = isUser
            ? NebliiColor.hairlineBorder
            : NebliiColor.hairlineBorder

        let cleaned = NebliiActionPlanTextExtractor.sanitizeDisplayMarkdown(message.text)
        let formattedText = Self.formattedBubbleText(cleaned)

        return formattedText
            .font(.system(size: 17, weight: .regular))
            .lineSpacing(3)
            .foregroundStyle(NebliiColor.primaryInk)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 16)
            .padding(.vertical, 13)
            .background(shape.fill(fillColor))
            .overlay(shape.strokeBorder(borderColor, lineWidth: 1))
            .accessibilityLabel("\(isUser ? "You" : "Neblii AI"): \(cleaned)")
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
        VStack(alignment: .leading, spacing: NebliiSpacing.sm) {
            ForEach(message.proposals) { proposal in
                AICompanionProposalCard(
                    proposal: proposal,
                    use24Hour: use24Hour,
                    onAccept: { onAcceptProposal(proposal.id) }
                )
            }

            if message.proposals.count > 1 && unacceptedCount > 0 {
                Button(action: onAcceptAll) {
                    HStack(spacing: NebliiSpacing.xs) {
                        Image(systemName: "calendar.badge.plus")
                            .font(.system(.subheadline, weight: .semibold))
                            .accessibilityHidden(true)

                        Text("Add all to Today (\(unacceptedCount))")
                            .font(NebliiTypography.ctaLabel)
                    }
                    .foregroundStyle(NebliiColor.cosmicLatteInk)
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .background(NebliiColor.cosmicLatte, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Add all \(unacceptedCount) proposed tasks to Today")
                .accessibilityHint("Inserts every unscheduled proposal onto your Today timeline")
            }
        }
    }

    private func reshuffleActionCard(for action: AICompanionSuggestedAction) -> some View {
        let shape = RoundedRectangle(cornerRadius: NebliiRadius.card, style: .continuous)
        let noun = action.slotCount == 1 ? "task" : "tasks"

        return VStack(alignment: .leading, spacing: NebliiSpacing.sm) {
            HStack(spacing: NebliiSpacing.sm) {
                NebliiIconBadge(
                    icon: "arrow.triangle.2.circlepath",
                    isSystemImage: true,
                    color: .cream,
                    size: 40
                )

                VStack(alignment: .leading, spacing: NebliiSpacing.xxs) {
                    Text("Repack \(action.slotCount) remaining \(noun)")
                        .font(NebliiTypography.cardTitle)
                        .foregroundStyle(NebliiColor.primaryInk)

                    Text(reshuffleDetailText(for: action))
                        .font(NebliiTypography.caption)
                        .foregroundStyle(NebliiColor.secondaryInk)
                }
            }

            Button(action: onApplyReshuffle) {
                HStack(spacing: NebliiSpacing.xs) {
                    Image(systemName: action.isApplied ? "checkmark.circle.fill" : "wand.and.stars")
                        .font(.system(.subheadline, weight: .semibold))
                        .accessibilityHidden(true)

                    Text(action.isApplied ? "Day reshuffled" : "Reshuffle Today")
                        .font(NebliiTypography.ctaLabel)
                }
                .foregroundStyle(action.isApplied ? NebliiColor.success : NebliiColor.cosmicLatteInk)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(
                    Capsule().fill(
                        action.isApplied
                            ? NebliiColor.success.opacity(0.18)
                            : NebliiColor.cosmicLatte
                    )
                )
            }
            .buttonStyle(.plain)
            .disabled(action.isApplied)
            .accessibilityLabel(action.isApplied ? "Day reshuffled" : "Reshuffle Today")
            .accessibilityHint("Applies the repacked timeline slots to your tasks")
        }
        .padding(NebliiSpacing.md)
        .background(shape.fill(NebliiColor.oledSurface))
        .overlay(shape.strokeBorder(NebliiColor.hairlineBorder, lineWidth: 1))
    }

    private func reshuffleDetailText(for action: AICompanionSuggestedAction) -> String {
        if action.movedToNextDayCount > 0 {
            let nextNoun = action.movedToNextDayCount == 1 ? "task" : "tasks"
            return "5-minute breathers • \(action.movedToNextDayCount) \(nextNoun) roll to tomorrow morning"
        }
        return "5-minute breathers • fits comfortably within today"
    }
}
