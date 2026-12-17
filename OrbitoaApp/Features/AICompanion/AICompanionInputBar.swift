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
    public let attachedImages: [AttachedImageItem]
    public let attachedAudioDurationSeconds: Int?
    public let onPickPhoto: (() -> Void)?
    public let onCaptureCamera: (() -> Void)?
    public let onRemoveImage: ((UUID) -> Void)?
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
        attachedImages: [AttachedImageItem] = [],
        attachedAudioDurationSeconds: Int? = nil,
        onPickPhoto: (() -> Void)? = nil,
        onCaptureCamera: (() -> Void)? = nil,
        onRemoveImage: ((UUID) -> Void)? = nil,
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
        self.attachedImages = attachedImages
        self.attachedAudioDurationSeconds = attachedAudioDurationSeconds
        self.onPickPhoto = onPickPhoto
        self.onCaptureCamera = onCaptureCamera
        self.onRemoveImage = onRemoveImage
        self.onClearAudio = onClearAudio
    }

    public var isSendEnabled: Bool {
        !isThinking && (canSend || isRecordingAudioClip)
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.xs) {
            if hasAttachments {
                AICompanionAttachmentStripView(
                    attachedImages: attachedImages,
                    isRecordingAudioClip: isRecordingAudioClip,
                    audioCountdownSeconds: audioCountdownSeconds,
                    audioElapsedSeconds: audioElapsedSeconds,
                    attachedAudioDurationSeconds: attachedAudioDurationSeconds,
                    onRemoveImage: onRemoveImage,
                    onClearAudio: onClearAudio
                )
            }

            OrbitoaGlassEffectContainer(spacing: OrbitoaSpacing.xs) {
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
                .orbitoaGlassSurface(cornerRadius: OrbitoaRadius.sheet)
            }
        }
    }
}

private extension AICompanionInputBar {
    var hasAttachments: Bool {
        !attachedImages.isEmpty || attachedAudioDurationSeconds != nil || isRecordingAudioClip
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
        .font(OrbitoaTypography.cardSubtitle)
        .foregroundStyle(Color.white)
        .tint(OrbitoaColor.warmCream)
        .lineLimit(1...4)
        .padding(.vertical, 10)
        .submitLabel(.send)
        .onSubmit {
            if isSendEnabled {
                onSend()
            }
        }
        .accessibilityLabel("Brain dump message")
        .accessibilityHint("Type tasks, times, or ask Orbitoa AI to reshuffle your day")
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
            .foregroundStyle(isVoiceActive ? OrbitoaColor.destructive : OrbitoaColor.warmCream)
            .padding(.horizontal, isRecordingAudioClip ? OrbitoaSpacing.sm : 0)
            .frame(minWidth: 44, minHeight: 44)
            .background(
                Capsule().fill(
                    isVoiceActive
                        ? OrbitoaColor.destructive.opacity(0.22)
                        : OrbitoaColor.oledElevated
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
            .accessibilityLabel("Attach photos")
            .accessibilityHint("Choose up to \(GemmaCompanionService.maxAttachedImages) photos or capture with camera")
        } else if let onPickPhoto {
            Button(action: onPickPhoto) {
                mediaPickerIcon
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Attach photos")
            .accessibilityHint("Choose up to \(GemmaCompanionService.maxAttachedImages) photos from your library")
        }
    }

    var mediaPickerIcon: some View {
        Image(systemName: "photo.badge.plus")
            .font(.system(size: 17, weight: .semibold))
            .foregroundStyle(OrbitoaColor.warmCream)
            .frame(width: 44, height: 44)
            .background(Circle().fill(OrbitoaColor.oledElevated))
    }

    var sendButton: some View {
        Button(action: onSend) {
            Image(systemName: isThinking ? "hourglass" : "arrow.up")
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(isSendEnabled ? OrbitoaColor.invertedInk : Color.white.opacity(0.5))
                .frame(width: 44, height: 44)
                .background(
                    Circle().fill(
                        isSendEnabled ? OrbitoaColor.warmCream : OrbitoaColor.oledElevated
                    )
                )
        }
        .buttonStyle(.plain)
        .disabled(!isSendEnabled)
        .accessibilityLabel(isRecordingAudioClip ? "Stop recording and send to Orbitoa AI" : "Send to Orbitoa AI")
        .accessibilityHint("Generates calm scheduled task proposals from your message")
    }
}