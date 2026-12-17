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
        VStack(alignment: .leading, spacing: YolloaSpacing.xs) {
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
            .background(inputBackground)
            .overlay(
                barShape.strokeBorder(
                    isRecordingAudioClip ? YolloaColor.destructive.opacity(0.45) : Color.white.opacity(0.16),
                    lineWidth: 1
                )
            )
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

    var barShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: YolloaRadius.sheet, style: .continuous)
    }

    var draftTextField: some View {
        TextField(
            "Brain dump tasks, times, or ask for a reshuffle...",
            text: $draftText,
            axis: .vertical
        )
        .font(YolloaTypography.cardSubtitle)
        .foregroundStyle(Color.white)
        .tint(YolloaColor.hex("#D5C8F8"))
        .lineLimit(1...4)
        .padding(.vertical, 10)
        .submitLabel(.send)
        .onSubmit {
            if isSendEnabled {
                onSend()
            }
        }
        .accessibilityLabel("Brain dump message")
        .accessibilityHint("Type tasks, times, or ask Yolloa AI to reshuffle your day")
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
            .foregroundStyle(isVoiceActive ? YolloaColor.destructive : YolloaColor.hex("#D5C8F8"))
            .padding(.horizontal, isRecordingAudioClip ? YolloaSpacing.sm : 0)
            .frame(minWidth: 44, minHeight: 44)
            .background(
                Capsule().fill(
                    isVoiceActive
                        ? YolloaColor.destructive.opacity(0.22)
                        : Color.white.opacity(0.08)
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
            .foregroundStyle(YolloaColor.hex("#D5C8F8"))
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
                        isSendEnabled ? YolloaColor.periwinkleAccent : Color.white.opacity(0.14)
                    )
                )
        }
        .buttonStyle(.plain)
        .disabled(!isSendEnabled)
        .accessibilityLabel(isRecordingAudioClip ? "Stop recording and send to Yolloa AI" : "Send to Yolloa AI")
        .accessibilityHint("Generates calm scheduled task proposals from your message")
    }

    @ViewBuilder
    var inputBackground: some View {
        if reduceTransparency {
            barShape.fill(YolloaColor.hex("#241E38"))
        } else {
            barShape.fill(.ultraThinMaterial)
                .overlay(barShape.fill(YolloaColor.aiBubble.opacity(0.55)))
        }
    }
}
