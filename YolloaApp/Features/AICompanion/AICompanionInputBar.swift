import Foundation
import SwiftUI

/// Four-state AI Companion composer supporting collapsed, keyboard typing, live voice recording, and draft review.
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
    public let composerMode: AICompanionComposerMode?
    public let selectedLocale: AICompanionSpeechLocale
    public let onSelectLocale: ((AICompanionSpeechLocale) -> Void)?
    public let onStopRecording: (() -> Void)?
    public let onResetDraft: (() -> Void)?
    public let onTapCollapsed: (() -> Void)?
    public let focusBinding: FocusState<Bool>.Binding?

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
        onClearAudio: (() -> Void)? = nil,
        composerMode: AICompanionComposerMode? = nil,
        selectedLocale: AICompanionSpeechLocale = .english,
        onSelectLocale: ((AICompanionSpeechLocale) -> Void)? = nil,
        onStopRecording: (() -> Void)? = nil,
        onResetDraft: (() -> Void)? = nil,
        onTapCollapsed: (() -> Void)? = nil,
        focusBinding: FocusState<Bool>.Binding? = nil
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
        self.composerMode = composerMode
        self.selectedLocale = selectedLocale
        self.onSelectLocale = onSelectLocale
        self.onStopRecording = onStopRecording
        self.onResetDraft = onResetDraft
        self.onTapCollapsed = onTapCollapsed
        self.focusBinding = focusBinding
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: YolloaSpacing.xs) {
            if hasAttachments {
                AICompanionInputBarAttachmentsView(
                    attachedImageData: attachedImageData,
                    attachedAudioDurationSeconds: attachedAudioDurationSeconds,
                    onClearImage: onClearImage,
                    onClearAudio: onClearAudio
                )
            }

            switch resolvedMode {
            case .collapsed:
                collapsedBar
            case .typing:
                expandedCard(bottomRow: typingControlsRow)
            case .recording:
                recordingCard
            case .draftReview:
                expandedCard(bottomRow: draftReviewControlsRow)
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

    var hasTrimmedDraft: Bool {
        !draftText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var resolvedMode: AICompanionComposerMode {
        if let composerMode {
            return composerMode
        }
        if isVoiceActive {
            return .recording
        }
        if hasTrimmedDraft {
            return .draftReview
        }
        return .collapsed
    }

    var collapsedBar: some View {
        HStack(spacing: YolloaSpacing.sm) {
            Button {
                onTapCollapsed?()
            } label: {
                Text(hasTrimmedDraft ? draftText : "What are your plans for today?")
                    .font(YolloaTypography.aiComposerInput)
                    .foregroundStyle(hasTrimmedDraft ? Color.white : YolloaColor.aiSecondaryInk)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("What are your plans for today?")
            .accessibilityHint("Opens keyboard to type your message")

            speakPillButton(height: 40)
        }
        .padding(.leading, YolloaSpacing.md)
        .padding(.trailing, YolloaSpacing.xs)
        .frame(height: 58)
        .background(YolloaColor.aiSurfaceElevated, in: Capsule())
        .overlay(Capsule().strokeBorder(YolloaColor.aiSurfaceBorder, lineWidth: 1))
    }

    func expandedCard<Controls: View>(bottomRow: Controls) -> some View {
        let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
        return VStack(alignment: .leading, spacing: YolloaSpacing.md) {
            composerTextField
            bottomRow
        }
        .padding(YolloaSpacing.md)
        .frame(minHeight: 118, alignment: .topLeading)
        .background(cardBackground(for: shape))
        .overlay(shape.strokeBorder(YolloaColor.aiSurfaceBorder, lineWidth: 1))
    }

    var recordingCard: some View {
        let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
        let transcript = draftText.trimmingCharacters(in: .whitespacesAndNewlines)
        let displayText = transcript.isEmpty ? "Listening..." : draftText

        return VStack(alignment: .leading, spacing: YolloaSpacing.lg) {
            Text(displayText)
                .font(YolloaTypography.aiComposerInput)
                .foregroundStyle(transcript.isEmpty ? YolloaColor.aiSecondaryInk : Color.white)
                .frame(maxWidth: .infinity, alignment: .leading)
                .lineLimit(5)

            HStack(spacing: 10) {
                if isRecordingAudioClip {
                    Text(audioElapsedSeconds.map(GemmaAudioRecorder.formattedDuration) ?? "\(audioCountdownSeconds)s")
                        .font(YolloaTypography.caption.monospacedDigit())
                        .foregroundStyle(YolloaColor.aiSecondaryInk)
                }

                Spacer(minLength: 0)

                stopCircleButton
                directSendRecordingButton
            }
        }
        .padding(YolloaSpacing.md)
        .frame(minHeight: 124, alignment: .topLeading)
        .background(cardBackground(for: shape))
        .overlay(shape.strokeBorder(YolloaColor.aiSurfaceBorder, lineWidth: 1))
    }

    @ViewBuilder
    var composerTextField: some View {
        let field = TextField(
            "What are your plans for today?",
            text: $draftText,
            axis: .vertical
        )
        .font(YolloaTypography.aiComposerInput)
        .foregroundStyle(Color.white)
        .tint(YolloaColor.cosmicLatte)
        .lineLimit(1...5)
        .submitLabel(.send)
        .onSubmit {
            if canSend {
                onSend()
            }
        }
        .accessibilityLabel("Brain dump message")
        .accessibilityHint("Type tasks, times, or ask for a plan")

        if let focusBinding {
            field.focused(focusBinding)
        } else {
            field
        }
    }

    var typingControlsRow: some View {
        HStack(spacing: YolloaSpacing.xs) {
            languageSelectorPill

            if onPickPhoto != nil {
                AICompanionMediaPickerButton(onPickPhoto: onPickPhoto, onCaptureCamera: onCaptureCamera)
            }

            Spacer(minLength: 0)

            speakPillButton(height: 38)
        }
    }

    var draftReviewControlsRow: some View {
        HStack(spacing: 10) {
            if onPickPhoto != nil {
                AICompanionMediaPickerButton(onPickPhoto: onPickPhoto, onCaptureCamera: onCaptureCamera)
            }

            Spacer(minLength: 0)

            resetPillButton
            sendPillButton
        }
    }

    var languageSelectorPill: some View {
        Menu {
            ForEach(AICompanionSpeechLocale.allCases) { locale in
                Button {
                    onSelectLocale?(locale)
                } label: {
                    if locale == selectedLocale {
                        Label(locale.displayName, systemImage: "checkmark")
                    } else {
                        Text(locale.displayName)
                    }
                }
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "globe")
                    .font(.system(size: 13, weight: .semibold))
                    .accessibilityHidden(true)

                Text(selectedLocale.pillTitle)
                    .font(YolloaTypography.aiLanguagePill)
                    .tracking(0.4)
            }
            .foregroundStyle(Color.white)
            .padding(.horizontal, YolloaSpacing.sm)
            .frame(height: 36)
            .background(YolloaColor.aiControlSurface, in: Capsule())
        }
        .accessibilityLabel("Speech language \(selectedLocale.displayName)")
        .accessibilityHint("Switches voice recognition language")
    }

    func speakPillButton(height: CGFloat) -> some View {
        Button(action: onToggleVoice) {
            HStack(spacing: 6) {
                Image(systemName: "waveform")
                    .font(.system(size: 14, weight: .semibold))
                    .accessibilityHidden(true)

                Text("Speak")
                    .font(YolloaTypography.aiPillAction)
            }
            .foregroundStyle(YolloaColor.cosmicLatteInk)
            .padding(.horizontal, YolloaSpacing.md)
            .frame(height: height)
            .background(YolloaColor.cosmicLatte, in: Capsule())
            .overlay(Capsule().strokeBorder(YolloaColor.cosmicLatteBorder, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Speak")
        .accessibilityHint("Starts live voice transcription")
    }

    var stopCircleButton: some View {
        Button {
            if let onStopRecording {
                onStopRecording()
            } else {
                onToggleVoice()
            }
        } label: {
            Image(systemName: "stop.fill")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(Color.white)
                .frame(width: 38, height: 38)
                .background(YolloaColor.aiControlSurface, in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Stop recording")
        .accessibilityHint("Stops voice capture and keeps transcript for editing")
    }

    var directSendRecordingButton: some View {
        Button(action: onSend) {
            HStack(spacing: 6) {
                Image(systemName: "waveform")
                    .font(.system(size: 14, weight: .semibold))
                    .symbolEffect(.variableColor, isActive: !reduceMotion)
                    .accessibilityHidden(true)

                Text("Send")
                    .font(YolloaTypography.aiPillAction)
            }
            .foregroundStyle(YolloaColor.cosmicLatteInk)
            .padding(.horizontal, YolloaSpacing.md)
            .frame(height: 38)
            .background(YolloaColor.cosmicLatte, in: Capsule())
            .overlay(Capsule().strokeBorder(YolloaColor.cosmicLatteBorder, lineWidth: 1))
            .opacity(hasTrimmedDraft || isRecordingAudioClip ? 1.0 : 0.45)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Send recording")
        .accessibilityHint("Stops voice capture and sends your message")
    }

    var resetPillButton: some View {
        Button {
            if let onResetDraft {
                onResetDraft()
            } else {
                draftText = ""
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "arrow.counterclockwise")
                    .font(.system(size: 13, weight: .semibold))
                    .accessibilityHidden(true)

                Text("Reset")
                    .font(YolloaTypography.aiPillAction)
            }
            .foregroundStyle(Color.white)
            .padding(.horizontal, 14)
            .frame(height: 38)
            .background(YolloaColor.aiControlSurface, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Reset draft")
        .accessibilityHint("Clears the typed draft")
    }

    var sendPillButton: some View {
        Button(action: onSend) {
            HStack(spacing: 6) {
                if isThinking {
                    ProgressView()
                        .controlSize(.small)
                        .tint(YolloaColor.cosmicLatteInk)
                } else {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 14, weight: .bold))
                        .accessibilityHidden(true)
                }

                Text("Send")
                    .font(YolloaTypography.aiPillAction)
            }
            .foregroundStyle(YolloaColor.cosmicLatteInk)
            .padding(.horizontal, YolloaSpacing.md)
            .frame(height: 38)
            .background(YolloaColor.cosmicLatte, in: Capsule())
            .overlay(Capsule().strokeBorder(YolloaColor.cosmicLatteBorder, lineWidth: 1))
            .opacity(canSend ? 1.0 : 0.45)
        }
        .buttonStyle(.plain)
        .disabled(!canSend)
        .accessibilityLabel("Send message")
        .accessibilityHint("Submits your message to the AI Companion")
    }

    @ViewBuilder
    func cardBackground(for shape: RoundedRectangle) -> some View {
        if reduceTransparency {
            shape.fill(YolloaColor.aiSurfaceElevated)
        } else {
            shape.fill(YolloaColor.aiSurfaceElevated.opacity(0.96))
        }
    }
}

#Preview("Composer Modes") {
    VStack(spacing: 16) {
        AICompanionInputBar(
            draftText: .constant(""),
            isListeningVoice: false,
            isThinking: false,
            canSend: false,
            onToggleVoice: {},
            onSend: {},
            composerMode: .collapsed
        )
        AICompanionInputBar(
            draftText: .constant(""),
            isListeningVoice: false,
            isThinking: false,
            canSend: false,
            onToggleVoice: {},
            onSend: {},
            composerMode: .typing
        )
        AICompanionInputBar(
            draftText: .constant("I want to"),
            isListeningVoice: true,
            isThinking: false,
            canSend: true,
            onToggleVoice: {},
            onSend: {},
            composerMode: .recording
        )
        AICompanionInputBar(
            draftText: .constant("I want to"),
            isListeningVoice: false,
            isThinking: false,
            canSend: true,
            onToggleVoice: {},
            onSend: {},
            composerMode: .draftReview
        )
    }
    .padding()
    .background(YolloaColor.aiCanvas)
    .preferredColorScheme(.dark)
}
