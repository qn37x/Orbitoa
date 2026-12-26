import Foundation
import SwiftUI

/// Adaptive iOS 26 Liquid Glass composer matching idle, keyboard, live native STT voice, and draft-ready states.
public struct AICompanionInputBar: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var isFieldFocused: Bool

    @Binding public var draftText: String
    public let isListeningVoice: Bool
    public let isThinking: Bool
    public let canSend: Bool
    public let onToggleVoice: () -> Void
    public let onSend: () -> Void
    public let attachedImages: [AttachedImageItem]
    public let onPickPhoto: (() -> Void)?
    public let onCaptureCamera: (() -> Void)?
    public let onRemoveImage: ((UUID) -> Void)?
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
        attachedImages: [AttachedImageItem] = [],
        onPickPhoto: (() -> Void)? = nil,
        onCaptureCamera: (() -> Void)? = nil,
        onRemoveImage: ((UUID) -> Void)? = nil,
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
        self.attachedImages = attachedImages
        self.onPickPhoto = onPickPhoto
        self.onCaptureCamera = onCaptureCamera
        self.onRemoveImage = onRemoveImage
        self.selectedLanguage = selectedLanguage
        self.onSelectLanguage = onSelectLanguage
        self.onFocusChange = onFocusChange
    }

    public var isSendEnabled: Bool {
        !isThinking && (canSend || isListeningVoice)
    }

    private var hasDraftText: Bool {
        !draftText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var hasDraftOrMedia: Bool {
        hasDraftText || hasAttachments
    }

    private var isExpanded: Bool {
        isFieldFocused || hasDraftText || hasAttachments || isListeningVoice
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: NebliiSpacing.xs) {
            if hasAttachments {
                AICompanionAttachmentStripView(
                    attachedImages: attachedImages,
                    onRemoveImage: onRemoveImage
                )
            }

            composerContainer
        }
        .fixedSize(horizontal: false, vertical: true)
        .onChange(of: isFieldFocused) { _, focused in
            onFocusChange?(focused)
        }
    }
}

private extension AICompanionInputBar {
    var hasAttachments: Bool {
        !attachedImages.isEmpty
    }

    var composerContainer: some View {
        VStack(alignment: .leading, spacing: isExpanded ? NebliiSpacing.md : 0) {
            HStack(alignment: .center, spacing: NebliiSpacing.sm) {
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
        .frame(maxWidth: .infinity, minHeight: 58, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
        .background(
            reduceTransparency ? NebliiColor.elevatedSurface : .clear,
            in: RoundedRectangle(cornerRadius: 24, style: .continuous)
        )
        .glassEffect(
            reduceTransparency ? .identity : .regular,
            in: RoundedRectangle(cornerRadius: 24, style: .continuous)
        )
        .animation(reduceMotion ? nil : .snappy(duration: 0.18), value: hasDraftText)
    }

    var expandedFooterRow: some View {
        HStack(alignment: .center, spacing: NebliiSpacing.xs) {
            if !hasDraftText && !isListeningVoice {
                languageAndToolsMenu
            }

            Spacer(minLength: NebliiSpacing.xs)

            if isListeningVoice && !isThinking {
                stopVoiceCircleButton
            } else if hasDraftText && !isListeningVoice && !isThinking {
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
                .foregroundStyle(NebliiColor.secondaryInk),
            axis: .vertical
        )
        .font(.system(size: 16, weight: .regular))
        .foregroundStyle(NebliiColor.primaryInk)
        .tint(NebliiColor.warmCream)
        .lineLimit(1...5)
        .frame(maxWidth: .infinity, minHeight: 24, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
        .focused($isFieldFocused)
        .submitLabel(.send)
        .onSubmit {
            if isSendEnabled {
                isFieldFocused = false
                onSend()
            }
        }
        .accessibilityLabel("Brain dump message")
        .accessibilityHint("Type tasks, times, or ask Neblii to organize your day")
    }

    var stopVoiceCircleButton: some View {
        Button(action: onToggleVoice) {
            Image(systemName: "stop.fill")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(NebliiColor.primaryInk)
                .frame(width: 40, height: 40)
                .background(NebliiColor.oledElevated, in: Circle())
                .overlay(Circle().strokeBorder(NebliiColor.hairlineBorder, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Stop voice capture")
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
            .foregroundStyle(NebliiColor.primaryInk)
            .padding(.horizontal, 14)
            .frame(height: 40)
            .background(NebliiColor.oledElevated, in: Capsule())
            .overlay(Capsule().strokeBorder(NebliiColor.hairlineBorder, lineWidth: 1))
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
            .foregroundStyle(NebliiColor.primaryInk)
            .padding(.horizontal, 14)
            .frame(height: 36)
            .background(NebliiColor.oledElevated, in: Capsule())
            .overlay(Capsule().strokeBorder(NebliiColor.hairlineBorder, lineWidth: 1))
        }
        .accessibilityLabel("Language and options, \(selectedLanguage.displayName)")
    }

    @ViewBuilder
    var primaryActionPill: some View {
        if isThinking {
            HStack(spacing: 6) {
                ProgressView()
                    .tint(NebliiColor.cosmicLatteInk)
                    .scaleEffect(0.8)
                Text("Thinking")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(NebliiColor.cosmicLatteInk)
            }
            .padding(.horizontal, 16)
            .frame(height: 40)
            .background(NebliiColor.cosmicLatte.opacity(0.9), in: Capsule())
            .overlay(Capsule().strokeBorder(NebliiColor.hairlineBorder, lineWidth: 1))
        } else if isListeningVoice {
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
                .foregroundStyle(NebliiColor.cosmicLatteInk)
                .padding(.horizontal, 16)
                .frame(height: 40)
                .background(NebliiColor.cosmicLatte, in: Capsule())
                .overlay(Capsule().strokeBorder(NebliiColor.hairlineBorder, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .disabled(!isSendEnabled)
            .accessibilityLabel("Send live voice message to Neblii")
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
                .foregroundStyle(NebliiColor.cosmicLatteInk)
                .padding(.horizontal, 16)
                .frame(height: 40)
                .background(NebliiColor.cosmicLatte, in: Capsule())
                .overlay(Capsule().strokeBorder(NebliiColor.hairlineBorder, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .disabled(!isSendEnabled)
            .accessibilityLabel("Send to Neblii")
        } else {
            Button(action: onToggleVoice) {
                HStack(spacing: 6) {
                    Image(systemName: "waveform")
                        .font(.system(size: 15, weight: .semibold))
                    Text("Speak")
                        .font(.system(size: 15, weight: .semibold))
                }
                .foregroundStyle(NebliiColor.cosmicLatteInk)
                .padding(.horizontal, 16)
                .frame(height: 40)
                .background(NebliiColor.cosmicLatte, in: Capsule())
                .overlay(Capsule().strokeBorder(NebliiColor.hairlineBorder, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Speak to Neblii")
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
        let service = viewModel.companionService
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
            attachedImages: service.attachedImages,
            onPickPhoto: onPickPhoto,
            onCaptureCamera: onCaptureCamera,
            onRemoveImage: { id in service.removeAttachedImage(id: id) },
            selectedLanguage: viewModel.selectedLanguage,
            onSelectLanguage: { viewModel.selectedLanguage = $0 },
            onFocusChange: onFocusChange
        )
    }
}
