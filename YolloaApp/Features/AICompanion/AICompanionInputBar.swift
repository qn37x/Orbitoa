import Foundation
import SwiftUI

/// Floating Liquid Glass input bar with multiline brain-dump field, multimodal capture, and send action.
public struct AICompanionInputBar: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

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
        VStack(alignment: .leading, spacing: YolloaSpacing.xs) {
            if hasAttachments {
                attachmentChipsRow
            }

            YolloaGlassEffectContainer(spacing: YolloaSpacing.xs) {
                HStack(alignment: .bottom, spacing: YolloaSpacing.xs) {
                    voiceButton

                    if onPickPhoto != nil {
                        mediaPickerButton
                    }

                    draftTextField

                    sendButton
                }
                .padding(.horizontal, YolloaSpacing.xs)
                .padding(.vertical, 6)
                .yolloaGlassSurface(cornerRadius: YolloaRadius.sheet)
            }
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

    var draftTextField: some View {
        TextField(
            "What are your plans for today?",
            text: $draftText,
            axis: .vertical
        )
        .font(YolloaTypography.cardSubtitle)
        .foregroundStyle(Color.white)
        .tint(YolloaColor.warmCream)
        .lineLimit(1...4)
        .padding(.vertical, 10)
        .submitLabel(.send)
        .onSubmit {
            if canSend {
                onSend()
            }
        }
        .accessibilityLabel("Brain dump message")
        .accessibilityHint("Type tasks, times, or ask Yolloa AI to reshuffle your day")
    }

    var attachmentChipsRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            YolloaGlassEffectContainer(spacing: YolloaSpacing.xs) {
                HStack(spacing: YolloaSpacing.xs) {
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
                .foregroundStyle(YolloaColor.warmCream)
                .accessibilityHidden(true)

            Text(label)
                .font(YolloaTypography.caption)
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
        .padding(.horizontal, YolloaSpacing.sm)
        .frame(minHeight: 36)
        .yolloaGlassCapsule()
    }

    var voiceButton: some View {
        Button(action: onToggleVoice) {
            HStack(spacing: 4) {
                Image(systemName: isVoiceActive ? "stop.circle.fill" : "mic.fill")
                    .font(.system(size: 18, weight: .semibold))
                if isRecordingAudioClip {
                    Text(audioElapsedSeconds.map(GemmaAudioRecorder.formattedDuration) ?? "\(audioCountdownSeconds)s")
                        .font(YolloaTypography.caption.monospacedDigit())
                }
            }
            .foregroundStyle(isVoiceActive ? YolloaColor.destructive : YolloaColor.warmCream)
            .padding(.horizontal, isRecordingAudioClip ? YolloaSpacing.sm : 0)
            .frame(minWidth: 44, minHeight: 44)
            .background(
                Capsule().fill(
                    isVoiceActive
                        ? YolloaColor.destructive.opacity(0.22)
                        : YolloaColor.oledElevated
                )
            )
            .scaleEffect(isVoiceActive && !reduceMotion ? 1.04 : 1.0)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(voiceAccessibilityLabel)
        .accessibilityHint("Dictate tasks or record a voice note for Yolloa")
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
            .foregroundStyle(YolloaColor.warmCream)
            .frame(width: 44, height: 44)
            .background(Circle().fill(YolloaColor.oledElevated))
    }

    var sendButton: some View {
        Button(action: onSend) {
            Image(systemName: isThinking ? "hourglass" : "arrow.up")
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(canSend ? YolloaColor.invertedInk : Color.white.opacity(0.5))
                .frame(width: 44, height: 44)
                .background(
                    Circle().fill(
                        canSend ? YolloaColor.warmCream : YolloaColor.oledElevated
                    )
                )
        }
        .buttonStyle(.plain)
        .disabled(!canSend)
        .accessibilityLabel("Send to Yolloa AI")
        .accessibilityHint("Generates calm scheduled task proposals from your message")
    }
}
