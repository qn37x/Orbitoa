import SwiftUI

/// Centered celestial hero stage adapting to idle space debris, voice listening, processing, and setup states.
struct AICompanionHeroStageView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let visualState: OrbitoaAIOrbVisualState
    let isThinking: Bool
    let isListeningVoice: Bool
    let hasDraftText: Bool
    let isComposerFocused: Bool
    let onSelectPrompt: (AICompanionQuickPrompt) -> Void

    init(
        visualState: OrbitoaAIOrbVisualState = .idle,
        isThinking: Bool,
        isListeningVoice: Bool,
        hasDraftText: Bool,
        isComposerFocused: Bool,
        onSelectPrompt: @escaping (AICompanionQuickPrompt) -> Void
    ) {
        self.visualState = visualState
        self.isThinking = isThinking
        self.isListeningVoice = isListeningVoice
        self.hasDraftText = hasDraftText
        self.isComposerFocused = isComposerFocused
        self.onSelectPrompt = onSelectPrompt
    }

    private var isCompactLayout: Bool {
        isComposerFocused || isListeningVoice || hasDraftText
    }

    private var headlineText: String {
        switch visualState {
        case .listening:
            return "I’m listening.\nDrop everything on your mind."
        case .thinking:
            return "Bringing your thoughts\ninto a clear orbit."
        case .downloading(let progress):
            let pct = Int((min(1.0, max(0.0, progress)) * 100).rounded())
            return "Preparing your private\nassistant • \(pct)%"
        case .error:
            return "Something went off course.\nTry sending that again."
        case .completed:
            return "All clear.\nYour plan is ready."
        case .idle:
            if hasDraftText {
                return "Empty your head here.\nI’ll organize the rest."
            }
            return "Brain dump the chaos.\nI’ll turn it into a calm plan."
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: OrbitoaSpacing.md)

            VStack(spacing: OrbitoaSpacing.md) {
                OrbitoaAIOrbStateView(
                    state: visualState,
                    size: isCompactLayout ? 116 : 144
                )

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
                .accessibilityHint("Sends this quick prompt to your AI assistant")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
