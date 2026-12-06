import SwiftUI

/// Floating cosmic input bar with multiline brain-dump field, voice toggle, and send action.
public struct AICompanionInputBar: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    @Binding public var draftText: String
    public let isListeningVoice: Bool
    public let isThinking: Bool
    public let canSend: Bool
    public let onToggleVoice: () -> Void
    public let onSend: () -> Void

    public init(
        draftText: Binding<String>,
        isListeningVoice: Bool,
        isThinking: Bool,
        canSend: Bool,
        onToggleVoice: @escaping () -> Void,
        onSend: @escaping () -> Void
    ) {
        _draftText = draftText
        self.isListeningVoice = isListeningVoice
        self.isThinking = isThinking
        self.canSend = canSend
        self.onToggleVoice = onToggleVoice
        self.onSend = onSend
    }

    private var barShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: TiimoRadius.sheet, style: .continuous)
    }

    public var body: some View {
        HStack(alignment: .bottom, spacing: TiimoSpacing.xs) {
            voiceButton

            TextField(
                "Brain dump tasks, times, or ask for a reshuffle...",
                text: $draftText,
                axis: .vertical
            )
            .font(TiimoTypography.cardSubtitle)
            .foregroundStyle(Color.white)
            .tint(TiimoColor.hex("#D5C8F8"))
            .lineLimit(1...4)
            .padding(.vertical, 10)
            .submitLabel(.send)
            .onSubmit {
                if canSend {
                    onSend()
                }
            }
            .accessibilityLabel("Brain dump message")
            .accessibilityHint("Type tasks, times, or ask Tiimo AI to reshuffle your day")

            sendButton
        }
        .padding(.horizontal, TiimoSpacing.xs)
        .padding(.vertical, 6)
        .background(inputBackground)
        .overlay(
            barShape.strokeBorder(Color.white.opacity(0.16), lineWidth: 1)
        )
    }

    private var voiceButton: some View {
        Button(action: onToggleVoice) {
            Image(systemName: isListeningVoice ? "stop.circle.fill" : "mic.fill")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(isListeningVoice ? TiimoColor.destructive : TiimoColor.hex("#D5C8F8"))
                .frame(width: 44, height: 44)
                .background(
                    Circle().fill(
                        isListeningVoice
                            ? TiimoColor.destructive.opacity(0.22)
                            : Color.white.opacity(0.08)
                    )
                )
                .scaleEffect(isListeningVoice && !reduceMotion ? 1.06 : 1.0)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isListeningVoice ? "Stop voice capture" : "Start voice brain dump")
        .accessibilityHint("Dictate tasks hands-free into the message field")
    }

    private var sendButton: some View {
        Button(action: onSend) {
            Image(systemName: isThinking ? "hourglass" : "arrow.up")
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(Color.white)
                .frame(width: 44, height: 44)
                .background(
                    Circle().fill(
                        canSend ? TiimoColor.periwinkleAccent : Color.white.opacity(0.14)
                    )
                )
        }
        .buttonStyle(.plain)
        .disabled(!canSend)
        .accessibilityLabel("Send to Tiimo AI")
        .accessibilityHint("Generates calm scheduled task proposals from your message")
    }

    @ViewBuilder
    private var inputBackground: some View {
        if reduceTransparency {
            barShape.fill(TiimoColor.hex("#241E38"))
        } else {
            barShape.fill(.ultraThinMaterial)
                .overlay(barShape.fill(TiimoColor.aiBubble.opacity(0.55)))
        }
    }
}
