import SwiftUI

/// Centered Orbitoa asterisk hero, Outfit headline adapting to idle/voice/draft state, and stacked quick prompts.
struct AICompanionHeroStageView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let isThinking: Bool
    let isListeningVoice: Bool
    let hasDraftText: Bool
    let isComposerFocused: Bool
    let onSelectPrompt: (AICompanionQuickPrompt) -> Void

    private var isCompactLayout: Bool {
        isComposerFocused || isListeningVoice || hasDraftText
    }

    private var headlineText: String {
        if isListeningVoice {
            return "Drop your thoughts.\nI’ll turn them into a plan."
        }
        if hasDraftText {
            return "Empty your head\nhere. I’ll make the plan."
        }
        return "Brain dump it all. I’ll\nsort and structure it."
    }

    private var isPulsing: Bool {
        (isThinking || isListeningVoice) && !reduceMotion
    }

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: OrbitoaSpacing.md)

            VStack(spacing: OrbitoaSpacing.lg) {
                Image("OrbitoaAIAsterisk")
                    .resizable()
                    .scaledToFit()
                    .frame(
                        width: isCompactLayout ? 128 : 152,
                        height: isCompactLayout ? 128 : 152
                    )
                    .shadow(color: OrbitoaColor.cosmicLatte.opacity(0.24), radius: 26, x: 0, y: 0)
                    .scaleEffect(isPulsing ? 1.05 : 1.0)
                    .animation(
                        isPulsing
                            ? .easeInOut(duration: 1.1).repeatForever(autoreverses: true)
                            : .easeOut(duration: 0.25),
                        value: isPulsing
                    )
                    .accessibilityHidden(true)

                Text(headlineText)
                    .font(OrbitoaTypography.outfit(size: 28, weight: .medium, relativeTo: .title2))
                    .multilineTextAlignment(.center)
                    .lineSpacing(4)
                    .foregroundStyle(OrbitoaColor.primaryInk)
                    .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: headlineText)
            }
            .padding(.horizontal, OrbitoaSpacing.lg)

            Spacer(minLength: OrbitoaSpacing.md)

            if !isCompactLayout {
                stackedHeroPrompts
                    .padding(.horizontal, OrbitoaSpacing.md)
                    .padding(.bottom, OrbitoaSpacing.md)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var stackedHeroPrompts: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(AICompanionQuickPrompt.heroPrompts) { prompt in
                Button {
                    onSelectPrompt(prompt)
                } label: {
                    HStack(spacing: 8) {
                        if let emoji = prompt.emoji {
                            Text(emoji)
                                .font(.system(size: 16))
                                .accessibilityHidden(true)
                        }
                        Text(prompt.title)
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(OrbitoaColor.primaryInk.opacity(0.82))
                    }
                    .padding(.horizontal, 16)
                    .frame(height: 44)
                    .orbitoaGlassCapsule(isInteractive: true)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(prompt.title)
                .accessibilityHint("Sends the quick prompt to Orbitoa AI")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
