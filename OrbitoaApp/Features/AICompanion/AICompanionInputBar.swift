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
    public let isDeepPlanningEnabled: Bool
    public let onToggleDeepPlanning: (() -> Void)?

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
        onClearAudio: (() -> Void)? = nil,
        isDeepPlanningEnabled: Bool = false,
        onToggleDeepPlanning: (() -> Void)? = nil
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
        self.isDeepPlanningEnabled = isDeepPlanningEnabled
        self.onToggleDeepPlanning = onToggleDeepPlanning
    }

    public var isSendEnabled: Bool {
        !isThinking && (canSend || isRecordingAudioClip)
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.xs) {
            if let onToggleDeepPlanning {
                deepPlanTogglePill(action: onToggleDeepPlanning)
            }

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
    func deepPlanTogglePill(action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: isDeepPlanningEnabled ? "brain.head.profile.fill" : "brain.head.profile")
                    .font(.system(size: 12, weight: .semibold))
                Text(isDeepPlanningEnabled ? "Modo Plan activo" : "Modo Plan")
                    .font(OrbitoaTypography.caption.weight(.semibold))
            }
            .foregroundStyle(isDeepPlanningEnabled ? OrbitoaColor.invertedInk : OrbitoaColor.warmCream)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(
                Capsule().fill(isDeepPlanningEnabled ? OrbitoaColor.warmCream : OrbitoaColor.oledElevated)
            )
            .overlay(
                Capsule().strokeBorder(OrbitoaColor.warmCream.opacity(isDeepPlanningEnabled ? 0 : 0.28), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isDeepPlanningEnabled ? "Desactivar Modo Plan" : "Activar Modo Plan")
        .accessibilityHint("Activa el modo thinking local para dividir metas en tareas principales y subtareas")
    }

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

/// Leaf view isolating recording-status subtitle updates from the parent `AICompanionView` body.
struct AICompanionHeaderSubtitleLeafView: View {
    let viewModel: AICompanionViewModel

    var body: some View {
        Text(subtitleText)
            .font(OrbitoaTypography.caption)
            .foregroundStyle(Color.white.opacity(0.72))
    }

    private var subtitleText: String {
        if viewModel.gemmaService.audioRecorder.isRecording {
            return "Recording voice note..."
        }
        return viewModel.isListeningVoice ? "Listening to your thoughts..." : "Brain dump to calm plan"
    }
}

/// Leaf view isolating 1 Hz audio-recording countdown ticks and composer text from transcript rendering.
struct AICompanionInputBarLeafView: View {
    let viewModel: AICompanionViewModel
    let onToggleVoice: () -> Void
    let onSend: () -> Void
    let onPickPhoto: () -> Void
    let onCaptureCamera: (() -> Void)?

    var body: some View {
        let service = viewModel.gemmaService
        let draftBinding = Binding<String>(
            get: { viewModel.draftText },
            set: { viewModel.draftText = $0 }
        )

        AICompanionInputBar(
            draftText: draftBinding,
            isListeningVoice: viewModel.isListeningVoice,
            isThinking: viewModel.isThinking,
            canSend: viewModel.canSendCurrentInput,
            onToggleVoice: onToggleVoice,
            onSend: onSend,
            isRecordingAudioClip: service.audioRecorder.isRecording,
            audioCountdownSeconds: service.audioRecorder.remainingSeconds,
            audioElapsedSeconds: service.audioRecorder.elapsedSeconds,
            attachedImages: service.attachedImages,
            attachedAudioDurationSeconds: service.attachedAudioClips.isEmpty
                ? nil : service.attachedAudioDurationSeconds,
            onPickPhoto: onPickPhoto,
            onCaptureCamera: onCaptureCamera,
            onRemoveImage: { id in service.removeAttachedImage(id: id) },
            onClearAudio: { service.clearAttachedAudio() },
            isDeepPlanningEnabled: viewModel.isDeepPlanningEnabled,
            onToggleDeepPlanning: { viewModel.isDeepPlanningEnabled.toggle() }
        )
    }
}