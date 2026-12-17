import Foundation
import SwiftUI

/// Floating cosmic input bar with multiline brain-dump field, multimodal capture, and send action.
public struct AICompanionInputBar: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    @Binding public var draftText: String
    public let isListeningVoice: Bool
    public let isThinking: Bool
    public let canSend: Bool
    public let onToggleVoice: () -> Void
    public let onSend: () -> Void
    public let isRecordingAudioClip: Bool
    public let audioCountdownSeconds: Int
    public let audioElapsedSeconds: Int?
    public let attachedImageData: Data?
    public let attachedAudioDurationSeconds: Int?
    public let onPickPhoto: (() -> Void)?
    public let onCaptureCamera: (() -> Void)?
    public let onClearImage: (() -> Void)?
    public let onClearAudio: (() -> Void)?

    public init(
        draftText: Binding<String>,
        isListeningVoice: Bool,
        isThinking: Bool,
        canSend: Bool,
        onToggleVoice: @escaping () -> Void,
        onSend: @escaping () -> Void,
        isRecordingAudioClip: Bool = false,
        audioCountdownSeconds: Int = GemmaAudioFormatSpec.maxClipDurationSeconds,
        audioElapsedSeconds: Int? = nil,
        attachedImageData: Data? = nil,
        attachedAudioDurationSeconds: Int? = nil,
        onPickPhoto: (() -> Void)? = nil,
        onCaptureCamera: (() -> Void)? = nil,
        onClearImage: (() -> Void)? = nil,
        onClearAudio: (() -> Void)? = nil
    ) {
        _draftText = draftText
        self.isListeningVoice = isListeningVoice
        self.isThinking = isThinking
        self.canSend = canSend
        self.onToggleVoice = onToggleVoice
        self.onSend = onSend
        self.isRecordingAudioClip = isRecordingAudioClip
        self.audioCountdownSeconds = audioCountdownSeconds
        self.audioElapsedSeconds = audioElapsedSeconds
        self.attachedImageData = attachedImageData
        self.attachedAudioDurationSeconds = attachedAudioDurationSeconds
        self.onPickPhoto = onPickPhoto
        self.onCaptureCamera = onCaptureCamera
        self.onClearImage = onClearImage
        self.onClearAudio = onClearAudio
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.xs) {
            if hasAttachments {
                attachmentChipsRow
            }

            HStack(alignment: .bottom, spacing: OrbitoaSpacing.xs) {
                voiceButton

                if onPickPhoto != nil {
                    mediaPickerButton
                }

                draftTextField

                sendButton
            }
            .padding(.horizontal, OrbitoaSpacing.xs)
            .padding(.vertical, 6)
            .background(inputBackground)
            .overlay(
                barShape.strokeBorder(Color.white.opacity(0.16), lineWidth: 1)
            )
        }
    }
}

private extension AICompanionInputBar {
    var hasAttachments: Bool {
        attachedImageData != nil || attachedAudioDurationSeconds != nil
    }

    var isVoiceActive: Bool {
        isListeningVoice || isRecordingAudioClip
    }

    var barShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: OrbitoaRadius.sheet, style: .continuous)
    }

    var draftTextField: some View {
        TextField(
            "Brain dump tasks, times, or ask for a reshuffle...",
            text: $draftText,
            axis: .vertical
        )
        .font(OrbitoaTypography.cardSubtitle)
        .foregroundStyle(Color.white)
        .tint(OrbitoaColor.hex("#D5C8F8"))
        .lineLimit(1...4)
        .padding(.vertical, 10)
        .submitLabel(.send)
        .onSubmit {
            if canSend {
                onSend()
            }
        }
        .accessibilityLabel("Brain dump message")
        .accessibilityHint("Type tasks, times, or ask Orbitoa AI to reshuffle your day")
    }

    var attachmentChipsRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: OrbitoaSpacing.xs) {
                if attachedImageData != nil {
                    attachmentChip(
                        icon: "photo.fill",
                        label: "Photo attached",
                        removeLabel: "Remove attached photo",
                        onClear: onClearImage
                    )
                }
                if let duration = attachedAudioDurationSeconds {
                    attachmentChip(
                        icon: "waveform",
                        label: "Voice note • \(duration)s",
                        removeLabel: "Remove attached audio clip",
                        onClear: onClearAudio
                    )
                }
            }
        }
    }

    func attachmentChip(
        icon: String,
        label: String,
        removeLabel: String,
        onClear: (() -> Void)?
    ) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(.caption, weight: .semibold))
                .foregroundStyle(OrbitoaColor.hex("#D5C8F8"))
                .accessibilityHidden(true)

            Text(label)
                .font(OrbitoaTypography.caption)
                .foregroundStyle(Color.white)

            if let onClear {
                Button(action: onClear) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(.caption, weight: .semibold))
                        .foregroundStyle(Color.white.opacity(0.75))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(removeLabel)
            }
        }
        .padding(.horizontal, OrbitoaSpacing.sm)
        .frame(minHeight: 36)
        .background(OrbitoaColor.aiBubble, in: Capsule())
        .overlay(Capsule().strokeBorder(Color.white.opacity(0.14), lineWidth: 1))
    }

    var voiceButton: some View {
        Button(action: onToggleVoice) {
            HStack(spacing: 4) {
                Image(systemName: isVoiceActive ? "stop.circle.fill" : "mic.fill")
                    .font(.system(size: 18, weight: .semibold))
                if isRecordingAudioClip {
                    Text(audioElapsedSeconds.map(GemmaAudioRecorder.formattedDuration) ?? "\(audioCountdownSeconds)s")
                        .font(OrbitoaTypography.caption.monospacedDigit())
                }
            }
            .foregroundStyle(isVoiceActive ? OrbitoaColor.destructive : OrbitoaColor.hex("#D5C8F8"))
            .padding(.horizontal, isRecordingAudioClip ? OrbitoaSpacing.sm : 0)
            .frame(minWidth: 44, minHeight: 44)
            .background(
                Capsule().fill(
                    isVoiceActive
                        ? OrbitoaColor.destructive.opacity(0.22)
                        : Color.white.opacity(0.08)
                )
            )
            .scaleEffect(isVoiceActive && !reduceMotion ? 1.04 : 1.0)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(voiceAccessibilityLabel)
        .accessibilityHint("Dictate tasks or record a voice note for Orbitoa")
    }

    var voiceAccessibilityLabel: String {
        if isRecordingAudioClip {
            if let elapsed = audioElapsedSeconds {
                return "Stop voice note recording, \(GemmaAudioRecorder.formattedDuration(elapsed)) elapsed"
            }
            return "Stop voice note recording, \(audioCountdownSeconds) seconds remaining"
        }
        return isListeningVoice ? "Stop voice capture" : "Start voice brain dump"
    }

    @ViewBuilder
    var mediaPickerButton: some View {
        if let onPickPhoto, let onCaptureCamera {
            Menu {
                Button("Photo Library", systemImage: "photo.on.rectangle") {
                    onPickPhoto()
                }
                Button("Camera", systemImage: "camera") {
                    onCaptureCamera()
                }
            } label: {
                mediaPickerIcon
            }
            .accessibilityLabel("Attach photo")
            .accessibilityHint("Choose a photo from library or capture with camera")
        } else if let onPickPhoto {
            Button(action: onPickPhoto) {
                mediaPickerIcon
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Attach photo")
            .accessibilityHint("Choose a photo from your library")
        }
    }

    var mediaPickerIcon: some View {
        Image(systemName: "photo.badge.plus")
            .font(.system(size: 17, weight: .semibold))
            .foregroundStyle(OrbitoaColor.hex("#D5C8F8"))
            .frame(width: 44, height: 44)
            .background(Circle().fill(Color.white.opacity(0.08)))
    }

    var sendButton: some View {
        Button(action: onSend) {
            Image(systemName: isThinking ? "hourglass" : "arrow.up")
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(Color.white)
                .frame(width: 44, height: 44)
                .background(
                    Circle().fill(
                        canSend ? OrbitoaColor.periwinkleAccent : Color.white.opacity(0.14)
                    )
                )
        }
        .buttonStyle(.plain)
        .disabled(!canSend)
        .accessibilityLabel("Send to Orbitoa AI")
        .accessibilityHint("Generates calm scheduled task proposals from your message")
    }

    @ViewBuilder
    var inputBackground: some View {
        if reduceTransparency {
            barShape.fill(OrbitoaColor.hex("#241E38"))
        } else {
            barShape.fill(.ultraThinMaterial)
                .overlay(barShape.fill(OrbitoaColor.aiBubble.opacity(0.55)))
        }
    }
}
