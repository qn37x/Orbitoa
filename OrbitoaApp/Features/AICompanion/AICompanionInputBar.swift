import Foundation
import SwiftUI

/// Adaptive iOS 26 Liquid Glass composer matching idle, keyboard, live voice, and draft-ready states.
public struct AICompanionInputBar: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var isFieldFocused: Bool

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
    public let selectedLanguage: AICompanionLanguageOption
    public let onSelectLanguage: ((AICompanionLanguageOption) -> Void)?
    public let onFocusChange: ((Bool) -> Void)?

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
        selectedLanguage: AICompanionLanguageOption = .english,
        onSelectLanguage: ((AICompanionLanguageOption) -> Void)? = nil,
        onFocusChange: ((Bool) -> Void)? = nil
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
        self.selectedLanguage = selectedLanguage
        self.onSelectLanguage = onSelectLanguage
        self.onFocusChange = onFocusChange
    }

    public var isSendEnabled: Bool {
        !isThinking && (canSend || isRecordingAudioClip || isListeningVoice)
    }

    private var hasDraftText: Bool {
        !draftText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var hasDraftOrMedia: Bool {
        hasDraftText || hasAttachments
    }

    private var isExpanded: Bool {
        isFieldFocused || hasDraftText || hasAttachments || isRecordingAudioClip || isListeningVoice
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

            composerContainer
        }
        .onChange(of: isFieldFocused) { _, focused in
            onFocusChange?(focused)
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

    var composerContainer: some View {
        VStack(alignment: .leading, spacing: isExpanded ? OrbitoaSpacing.md : 0) {
            HStack(alignment: .center, spacing: OrbitoaSpacing.sm) {
                draftTextField
                    .padding(.leading, isExpanded ? 4 : 8)

                if !isExpanded {
                    primaryActionPill
                }
            }

            if isExpanded {
                expandedFooterRow
            }
        }
        .padding(.horizontal, isExpanded ? 14 : 10)
        .padding(.vertical, isExpanded ? 14 : 9)
        .frame(minHeight: 58)
        .orbitoaGlassSurface(cornerRadius: isExpanded ? 24 : 29)
        .animation(reduceMotion ? nil : .snappy(duration: 0.22), value: isExpanded)
        .animation(reduceMotion ? nil : .snappy(duration: 0.18), value: hasDraftText)
    }

    var expandedFooterRow: some View {
        HStack(alignment: .center, spacing: OrbitoaSpacing.xs) {
            if !hasDraftText && !isVoiceActive {
                languageAndToolsMenu
            }

            Spacer(minLength: OrbitoaSpacing.xs)

            if isVoiceActive && !isThinking {
                stopVoiceCircleButton
            } else if hasDraftText && !isVoiceActive && !isThinking {
                resetDraftButton
            }

            primaryActionPill
        }
    }

    var draftTextField: some View {
        let placeholderText = isListeningVoice ? "Listening…" : "What are your plans for today?"
        return TextField(
            "",
            text: $draftText,
            prompt: Text(placeholderText)
                .foregroundStyle(OrbitoaColor.secondaryInk),
            axis: .vertical
        )
        .font(.system(size: 16, weight: .regular))
        .foregroundStyle(OrbitoaColor.primaryInk)
        .tint(OrbitoaColor.warmCream)
        .lineLimit(1...5)
        .focused($isFieldFocused)
        .submitLabel(.send)
        .onSubmit {
            if isSendEnabled {
                isFieldFocused = false
                onSend()
            }
        }
        .accessibilityLabel("Brain dump message")
        .accessibilityHint("Type tasks, times, or ask Orbitoa AI to organize your day")
    }

    var stopVoiceCircleButton: some View {
        Button(action: onToggleVoice) {
            Image(systemName: "stop.fill")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(OrbitoaColor.primaryInk)
                .frame(width: 40, height: 40)
                .background(OrbitoaColor.oledElevated, in: Circle())
                .overlay(Circle().strokeBorder(OrbitoaColor.hairlineBorder, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Stop voice recording")
    }

    var resetDraftButton: some View {
        Button {
            draftText = ""
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "arrow.counterclockwise")
                    .font(.system(size: 13, weight: .semibold))
                Text("Reset")
                    .font(.system(size: 14, weight: .semibold))
            }
            .foregroundStyle(OrbitoaColor.primaryInk)
            .padding(.horizontal, 14)
            .frame(height: 40)
            .background(OrbitoaColor.oledElevated, in: Capsule())
            .overlay(Capsule().strokeBorder(OrbitoaColor.hairlineBorder, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Reset draft")
    }

    var languageAndToolsMenu: some View {
        Menu {
            Section("Language") {
                ForEach(AICompanionLanguageOption.allCases) { option in
                    Button {
                        onSelectLanguage?(option)
                    } label: {
                        if option == selectedLanguage {
                            Label(option.displayName, systemImage: "checkmark")
                        } else {
                            Text(option.displayName)
                        }
                    }
                }
            }

            if onPickPhoto != nil || onCaptureCamera != nil {
                Section("Attach") {
                    if let onPickPhoto {
                        Button("Photo Library", systemImage: "photo.on.rectangle", action: onPickPhoto)
                    }
                    if let onCaptureCamera {
                        Button("Camera", systemImage: "camera", action: onCaptureCamera)
                    }
                }
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "globe")
                    .font(.system(size: 13, weight: .semibold))
                Text(selectedLanguage.pillLabel)
                    .font(.system(size: 12, weight: .bold))
                    .tracking(0.4)
            }
            .foregroundStyle(OrbitoaColor.primaryInk)
            .padding(.horizontal, 14)
            .frame(height: 36)
            .background(OrbitoaColor.oledElevated, in: Capsule())
            .overlay(Capsule().strokeBorder(OrbitoaColor.hairlineBorder, lineWidth: 1))
        }
        .accessibilityLabel("Language and options, \(selectedLanguage.displayName)")
    }

    @ViewBuilder
    var primaryActionPill: some View {
        if isThinking {
            HStack(spacing: 6) {
                ProgressView()
                    .tint(OrbitoaColor.cosmicLatteInk)
                    .scaleEffect(0.8)
                Text("Thinking")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(OrbitoaColor.cosmicLatteInk)
            }
            .padding(.horizontal, 16)
            .frame(height: 40)
            .background(OrbitoaColor.cosmicLatte.opacity(0.9), in: Capsule())
            .overlay(Capsule().strokeBorder(OrbitoaColor.hairlineBorder, lineWidth: 1))
        } else if isVoiceActive {
            Button {
                isFieldFocused = false
                onSend()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "waveform")
                        .font(.system(size: 14, weight: .bold))
                    Text("Send")
                        .font(.system(size: 15, weight: .semibold))
                }
                .foregroundStyle(OrbitoaColor.cosmicLatteInk)
                .padding(.horizontal, 16)
                .frame(height: 40)
                .background(OrbitoaColor.cosmicLatte, in: Capsule())
                .overlay(Capsule().strokeBorder(OrbitoaColor.hairlineBorder, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .disabled(!isSendEnabled)
            .accessibilityLabel("Send live voice message to Orbitoa AI")
        } else if hasDraftOrMedia {
            Button {
                isFieldFocused = false
                onSend()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 14, weight: .bold))
                    Text("Send")
                        .font(.system(size: 15, weight: .semibold))
                }
                .foregroundStyle(OrbitoaColor.cosmicLatteInk)
                .padding(.horizontal, 16)
                .frame(height: 40)
                .background(OrbitoaColor.cosmicLatte, in: Capsule())
                .overlay(Capsule().strokeBorder(OrbitoaColor.hairlineBorder, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .disabled(!isSendEnabled)
            .accessibilityLabel("Send to Orbitoa AI")
        } else {
            Button(action: onToggleVoice) {
                HStack(spacing: 6) {
                    Image(systemName: "waveform")
                        .font(.system(size: 15, weight: .semibold))
                    Text("Speak")
                        .font(.system(size: 15, weight: .semibold))
                }
                .foregroundStyle(OrbitoaColor.cosmicLatteInk)
                .padding(.horizontal, 16)
                .frame(height: 40)
                .background(OrbitoaColor.cosmicLatte, in: Capsule())
                .overlay(Capsule().strokeBorder(OrbitoaColor.hairlineBorder, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Speak to Orbitoa AI")
            .accessibilityHint("Starts real-time speech transcription")
        }
    }
}

/// Leaf view isolating composer text and live voice state from transcript rendering.
struct AICompanionInputBarLeafView: View {
    let viewModel: AICompanionViewModel
    let onToggleVoice: () -> Void
    let onSend: () -> Void
    let onPickPhoto: () -> Void
    let onCaptureCamera: (() -> Void)?
    let onFocusChange: (Bool) -> Void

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
            selectedLanguage: viewModel.selectedLanguage,
            onSelectLanguage: { viewModel.selectedLanguage = $0 },
            onFocusChange: onFocusChange
        )
    }
}
