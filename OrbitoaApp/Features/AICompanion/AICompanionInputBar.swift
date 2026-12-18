import Foundation
import SwiftUI

/// Adaptive iOS 26 Liquid Glass composer matching idle pill and keyboard-expanded card states.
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
    public let isDeepPlanningEnabled: Bool
    public let onToggleDeepPlanning: (() -> Void)?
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
        isDeepPlanningEnabled: Bool = false,
        onToggleDeepPlanning: (() -> Void)? = nil,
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
        self.isDeepPlanningEnabled = isDeepPlanningEnabled
        self.onToggleDeepPlanning = onToggleDeepPlanning
        self.selectedLanguage = selectedLanguage
        self.onSelectLanguage = onSelectLanguage
        self.onFocusChange = onFocusChange
    }

    public var isSendEnabled: Bool {
        !isThinking && (canSend || isRecordingAudioClip)
    }

    private var hasDraftOrMedia: Bool {
        !draftText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || hasAttachments
    }

    private var isExpanded: Bool {
        isFieldFocused || hasAttachments || isRecordingAudioClip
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

            if isExpanded {
                expandedComposerCard
            } else {
                collapsedComposerPill
            }
        }
        .onChange(of: isFieldFocused) { _, focused in
            onFocusChange?(focused)
        }
        .animation(reduceMotion ? nil : .snappy(duration: 0.24), value: isExpanded)
    }
}

private extension AICompanionInputBar {
    var hasAttachments: Bool {
        !attachedImages.isEmpty || attachedAudioDurationSeconds != nil || isRecordingAudioClip
    }

    var isVoiceActive: Bool {
        isListeningVoice || isRecordingAudioClip
    }

    var collapsedComposerPill: some View {
        HStack(alignment: .center, spacing: OrbitoaSpacing.sm) {
            draftTextField(lineLimit: 1...2)
                .padding(.leading, 8)

            primaryActionPill
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        .frame(minHeight: 58)
        .orbitoaGlassCapsule(isInteractive: true)
    }

    var expandedComposerCard: some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.md) {
            draftTextField(lineLimit: 1...5)
                .padding(.horizontal, 4)

            HStack(alignment: .center, spacing: OrbitoaSpacing.xs) {
                languageAndToolsMenu

                if isDeepPlanningEnabled {
                    activePlanIndicator
                }

                Spacer(minLength: OrbitoaSpacing.xs)

                primaryActionPill
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 14)
        .orbitoaGlassSurface(cornerRadius: 24)
    }

    func draftTextField(lineLimit: ClosedRange<Int>) -> some View {
        TextField(
            "",
            text: $draftText,
            prompt: Text("What are your plans for today?")
                .foregroundStyle(Color.white.opacity(0.55)),
            axis: .vertical
        )
        .font(.system(size: 16, weight: .regular))
        .foregroundStyle(Color.white)
        .tint(OrbitoaColor.warmCream)
        .lineLimit(lineLimit)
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

            if let onToggleDeepPlanning {
                Section("Planning") {
                    Button {
                        onToggleDeepPlanning()
                    } label: {
                        Label(
                            isDeepPlanningEnabled ? "Disable Deep Plan" : "Enable Deep Plan (Thinking)",
                            systemImage: isDeepPlanningEnabled ? "brain.head.profile.fill" : "brain.head.profile"
                        )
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
            .foregroundStyle(Color.white.opacity(0.9))
            .padding(.horizontal, 12)
            .frame(height: 36)
            .background(Color.white.opacity(0.1), in: Capsule())
            .overlay(Capsule().strokeBorder(Color.white.opacity(0.12), lineWidth: 1))
        }
        .accessibilityLabel("Language and options, \(selectedLanguage.displayName)")
    }

    var activePlanIndicator: some View {
        Button {
            onToggleDeepPlanning?()
        } label: {
            HStack(spacing: 4) {
                Image(systemName: "sparkles")
                    .font(.system(size: 11, weight: .bold))
                Text("PLAN")
                    .font(.system(size: 11, weight: .bold))
            }
            .foregroundStyle(OrbitoaColor.warmCream)
            .padding(.horizontal, 10)
            .frame(height: 36)
            .background(OrbitoaColor.warmCream.opacity(0.16), in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Deep Plan active")
    }

    @ViewBuilder
    var primaryActionPill: some View {
        if isThinking {
            HStack(spacing: 6) {
                ProgressView()
                    .tint(OrbitoaColor.invertedInk)
                    .scaleEffect(0.8)
                Text("Thinking")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(OrbitoaColor.invertedInk)
            }
            .padding(.horizontal, 16)
            .frame(height: 40)
            .background(OrbitoaColor.warmCream.opacity(0.85), in: Capsule())
        } else if isVoiceActive {
            Button(action: onToggleVoice) {
                HStack(spacing: 6) {
                    Image(systemName: "stop.circle.fill")
                        .font(.system(size: 15, weight: .semibold))
                    Text(
                        isRecordingAudioClip
                            ? (audioElapsedSeconds.map(GemmaAudioRecorder.formattedDuration) ?? "\(audioCountdownSeconds)s")
                            : "Stop"
                    )
                    .font(.system(size: 15, weight: .semibold).monospacedDigit())
                }
                .foregroundStyle(Color.white)
                .padding(.horizontal, 16)
                .frame(height: 40)
                .background(OrbitoaColor.destructive, in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Stop recording")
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
                .foregroundStyle(OrbitoaColor.invertedInk)
                .padding(.horizontal, 16)
                .frame(height: 40)
                .background(OrbitoaColor.warmCream, in: Capsule())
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
                .foregroundStyle(OrbitoaColor.invertedInk)
                .padding(.horizontal, 16)
                .frame(height: 40)
                .background(OrbitoaColor.warmCream, in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Speak to Orbitoa AI")
            .accessibilityHint("Starts recording a voice note")
        }
    }
}

/// Leaf view isolating 1 Hz audio-recording countdown ticks and composer text from transcript rendering.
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
            isDeepPlanningEnabled: viewModel.isDeepPlanningEnabled,
            onToggleDeepPlanning: { viewModel.isDeepPlanningEnabled.toggle() },
            selectedLanguage: viewModel.selectedLanguage,
            onSelectLanguage: { viewModel.selectedLanguage = $0 },
            onFocusChange: onFocusChange
        )
    }
}