import SwiftUI

/// Centered glowing asterisk hero, editorial serif headline, and stacked Liquid Glass quick-prompt pills.
struct AICompanionHeroStageView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let isThinking: Bool
    let isComposerFocused: Bool
    let onSelectPrompt: (AICompanionQuickPrompt) -> Void

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: OrbitoaSpacing.md)

            VStack(spacing: OrbitoaSpacing.lg) {
                Image("OrbitoaAIAsterisk")
                    .resizable()
                    .scaledToFit()
                    .frame(
                        width: isComposerFocused ? 144 : 168,
                        height: isComposerFocused ? 144 : 168
                    )
                    .shadow(color: OrbitoaColor.warmCream.opacity(0.28), radius: 26, x: 0, y: 0)
                    .scaleEffect(isThinking && !reduceMotion ? 1.05 : 1.0)
                    .animation(
                        isThinking && !reduceMotion
                            ? .easeInOut(duration: 1.1).repeatForever(autoreverses: true)
                            : .easeOut(duration: 0.25),
                        value: isThinking
                    )
                    .accessibilityHidden(true)

                Text("Brain dump it all. I’ll\nsort and structure it.")
                    .font(.system(size: 26, weight: .medium, design: .serif))
                    .multilineTextAlignment(.center)
                    .lineSpacing(4)
                    .foregroundStyle(Color.white)
            }
            .padding(.horizontal, OrbitoaSpacing.lg)

            Spacer(minLength: OrbitoaSpacing.md)

            if !isComposerFocused {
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
                            .foregroundStyle(Color.white.opacity(0.78))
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
