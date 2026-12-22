import SwiftUI

/// Centered celestial hero stage adapting to idle space debris, voice listening, empathy check-in, and speaking states.
struct AICompanionHeroStageView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isHoldingEmpatheticOrb = false

    let visualState: OrbitoaAIOrbVisualState
    let isThinking: Bool
    let isListeningVoice: Bool
    let hasDraftText: Bool
    let isComposerFocused: Bool
    let userDisplayName: String?
    let onSelectPrompt: (AICompanionQuickPrompt) -> Void
    let onStartEmpatheticVoice: (() -> Void)?
    let onStopEmpatheticVoice: (() -> Void)?

    init(
        visualState: OrbitoaAIOrbVisualState = .idle,
        isThinking: Bool,
        isListeningVoice: Bool,
        hasDraftText: Bool,
        isComposerFocused: Bool,
        userDisplayName: String? = nil,
        onSelectPrompt: @escaping (AICompanionQuickPrompt) -> Void,
        onStartEmpatheticVoice: (() -> Void)? = nil,
        onStopEmpatheticVoice: (() -> Void)? = nil
    ) {
        self.visualState = visualState
        self.isThinking = isThinking
        self.isListeningVoice = isListeningVoice
        self.hasDraftText = hasDraftText
        self.isComposerFocused = isComposerFocused
        self.userDisplayName = userDisplayName
        self.onSelectPrompt = onSelectPrompt
        self.onStartEmpatheticVoice = onStartEmpatheticVoice
        self.onStopEmpatheticVoice = onStopEmpatheticVoice
    }

    private var isCompactLayout: Bool {
        isComposerFocused || isListeningVoice || hasDraftText || visualState == .listeningEmpathy
    }

    private var headlineText: String {
        switch visualState {
        case .listening:
            return "I’m listening.\nDrop everything on your mind."
        case .listeningEmpathy:
            return "I’m right here with you.\nTake your time."
        case .thinking:
            return "Bringing your thoughts\ninto a clear orbit."
        case .speaking:
            return "Speaking with you.\nRelease the weight."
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
            if let greetingName = resolvedGreetingName {
                return "Hi \(greetingName).\nWhat’s on your mind?"
            }
            return "Brain dump the chaos.\nI’ll turn it into a calm plan."
        }
    }

    private var resolvedGreetingName: String? {
        let trimmed = (userDisplayName ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              trimmed.caseInsensitiveCompare("Orbitoa Friend") != .orderedSame,
              trimmed.caseInsensitiveCompare("Orbitoa") != .orderedSame else {
            return nil
        }
        return trimmed
    }

    private var orbAccessibilityLabel: String {
        visualState == .listeningEmpathy ? "Stop emotional voice check-in" : "Start emotional voice check-in"
    }

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: OrbitoaSpacing.md)

            VStack(spacing: OrbitoaSpacing.md) {
                OrbitoaAIOrbStateView(
                    state: visualState,
                    size: isCompactLayout ? 116 : 144
                )
                .contentShape(Circle())
                .onLongPressGesture(
                    minimumDuration: 0.35,
                    maximumDistance: 36,
                    perform: {
                        guard !isHoldingEmpatheticOrb else { return }
                        isHoldingEmpatheticOrb = true
                        onStartEmpatheticVoice?()
                    },
                    onPressingChanged: { isPressing in
                        if !isPressing && isHoldingEmpatheticOrb {
                            isHoldingEmpatheticOrb = false
                            onStopEmpatheticVoice?()
                        }
                    }
                )
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(orbAccessibilityLabel)
                .accessibilityHint("Hold the orb to talk freely with Orbitoa, or double-tap with VoiceOver to toggle.")
                .accessibilityAddTraits(.isButton)
                .accessibilityAction {
                    if visualState == .listeningEmpathy {
                        onStopEmpatheticVoice?()
                    } else {
                        onStartEmpatheticVoice?()
                    }
                }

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

#Preview("Hero Stage") {
    AICompanionHeroStageView(
        visualState: .listeningEmpathy,
        isThinking: false,
        isListeningVoice: false,
        hasDraftText: false,
        isComposerFocused: false,
        onSelectPrompt: { _ in },
        onStartEmpatheticVoice: {},
        onStopEmpatheticVoice: {}
    )
    .background(OrbitoaColor.oledSurface)
    .preferredColorScheme(.dark)
}
