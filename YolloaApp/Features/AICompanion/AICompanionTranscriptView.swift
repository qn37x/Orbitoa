import SwiftUI

/// Scrollable conversation transcript with Cosmic Latte assistant bubbles and typing indicator.
struct AICompanionTranscriptView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let messages: [AICompanionMessage]
    let isThinking: Bool
    let use24Hour: Bool
    let onAcceptProposal: (UUID, UUID) -> Void
    let onAcceptAll: (UUID) -> Void
    let onApplyReshuffle: (UUID) -> Void

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: YolloaSpacing.md) {
                    ForEach(messages) { message in
                        AICompanionMessageRow(
                            message: message,
                            use24Hour: use24Hour,
                            onAcceptProposal: { proposalID in
                                onAcceptProposal(message.id, proposalID)
                            },
                            onAcceptAll: {
                                onAcceptAll(message.id)
                            },
                            onApplyReshuffle: {
                                onApplyReshuffle(message.id)
                            }
                        )
                        .id(message.id)
                    }

                    if isThinking {
                        thinkingIndicatorRow
                            .id("ai-thinking-indicator")
                    }
                }
                .padding(.horizontal, YolloaSpacing.md)
                .padding(.top, YolloaSpacing.md)
                .padding(.bottom, YolloaSpacing.lg)
            }
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: messages.count) {
                guard let lastID = messages.last?.id else { return }
                if reduceMotion {
                    proxy.scrollTo(lastID, anchor: .bottom)
                } else {
                    withAnimation(.easeOut(duration: 0.25)) {
                        proxy.scrollTo(lastID, anchor: .bottom)
                    }
                }
            }
        }
    }

    private var thinkingIndicatorRow: some View {
        HStack {
            HStack(spacing: 6) {
                ForEach(0..<3, id: \.self) { _ in
                    Circle()
                        .fill(YolloaColor.cosmicLatteInk)
                        .frame(width: 7, height: 7)
                }
            }
            .padding(.horizontal, YolloaSpacing.md)
            .padding(.vertical, 14)
            .background(YolloaColor.cosmicLatte, in: Capsule())
            .overlay(Capsule().strokeBorder(YolloaColor.cosmicLatteBorder, lineWidth: 1))
            .accessibilityLabel("AI Companion is thinking")

            Spacer(minLength: 56)
        }
    }
}
