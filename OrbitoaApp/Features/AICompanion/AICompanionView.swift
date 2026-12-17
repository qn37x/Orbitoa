#if canImport(PhotosUI)
import PhotosUI
#endif
import SwiftData
import SwiftUI

/// Cosmic conversational AI companion turning messy brain dumps into calm scheduled plans.
@MainActor
public struct AICompanionView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @Query(sort: \OrbitoaTask.sortOrder) private var existingTasks: [OrbitoaTask]
    @Query private var profiles: [UserProfile]

    @State private var fallbackViewModel = AICompanionViewModel()
    @State private var isShowingPhotoPicker = false
    @State private var isShowingCameraSheet = false
    #if canImport(PhotosUI)
    @State private var selectedPhotoItem: PhotosPickerItem?
    #endif

    private let injectedViewModel: AICompanionViewModel?
    private let onDismiss: (() -> Void)?

    public init(
        viewModel: AICompanionViewModel? = nil,
        onDismiss: (() -> Void)? = nil
    ) {
        self.injectedViewModel = viewModel
        self.onDismiss = onDismiss
    }

    public var body: some View {
        let baseContent = ZStack {
            cosmicBackground

            VStack(spacing: 0) {
                headerBar
                    .padding(.horizontal, OrbitoaSpacing.md)
                    .padding(.top, OrbitoaSpacing.sm)
                    .padding(.bottom, OrbitoaSpacing.xs)

                modelStatusBanner

                statusBannerSection

                transcriptScrollView

                quickPromptsRow
                    .padding(.top, OrbitoaSpacing.xs)

                inputBarSection
            }
        }
        .preferredColorScheme(.dark)
        .onDisappear {
            activeViewModel.cancelVoiceCapture()
            activeViewModel.gemmaService.cancelActiveRecording()
        }

        return attachMediaSheets(to: baseContent)
    }
}

private extension AICompanionView {
    var activeViewModel: AICompanionViewModel {
        injectedViewModel ?? fallbackViewModel
    }

    var use24Hour: Bool {
        profiles.first?.use24HourClock ?? false
    }

    var cosmicBackground: some View {
        ZStack {
            OrbitoaColor.aiCanvas.ignoresSafeArea()

            RadialGradient(
                colors: [
                    OrbitoaColor.aiGlow.opacity(0.95),
                    OrbitoaColor.aiCanvas.opacity(0.0)
                ],
                center: .top,
                startRadius: 24,
                endRadius: 420
            )
            .ignoresSafeArea()
        }
    }

    var headerBar: some View {
        HStack(spacing: OrbitoaSpacing.sm) {
            OrbitoaOrbMascotView(mood: activeViewModel.orbMood, size: 46)

            VStack(alignment: .leading, spacing: 2) {
                Text("Orbitoa AI")
                    .font(OrbitoaTypography.editorialHeadline)
                    .foregroundStyle(Color.white)

                AICompanionHeaderSubtitleLeafView(viewModel: activeViewModel)
            }

            Spacer(minLength: OrbitoaSpacing.xs)

            Button {
                activeViewModel.clearConversation()
            } label: {
                Image(systemName: "arrow.counterclockwise")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Color.white.opacity(0.85))
                    .frame(width: 44, height: 44)
                    .background(Color.white.opacity(0.1), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Reset conversation")
            .accessibilityHint("Starts a fresh Orbitoa AI chat")

            Button {
                activeViewModel.cancelVoiceCapture()
                activeViewModel.gemmaService.cancelActiveRecording()
                if let onDismiss {
                    onDismiss()
                } else {
                    dismiss()
                }
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Color.white.opacity(0.9))
                    .frame(width: 44, height: 44)
                    .background(Color.white.opacity(0.12), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close Orbitoa AI")
            .accessibilityHint("Dismisses the AI planning companion")
        }
    }

    var modelStatusBanner: some View {
        let downloadManager = activeViewModel.gemmaService.downloadManager
        return GemmaModelStatusBannerView(
            downloadState: downloadManager.state,
            ramWarningMessage: activeViewModel.gemmaService.ramWarningMessage,
            onDownload: { downloadManager.startDownload() },
            onPause: { downloadManager.pauseDownload() },
            onResume: { downloadManager.resumeDownload() },
            onRetry: { downloadManager.retryDownload() }
        )
    }

    @ViewBuilder
    var statusBannerSection: some View {
        if let errorText = activeViewModel.voiceErrorMessage {
            bannerPill(text: errorText, icon: "mic.slash.fill", tint: OrbitoaColor.destructive)
        } else if let mediaError = activeViewModel.gemmaService.mediaErrorMessage {
            bannerPill(text: mediaError, icon: "exclamationmark.circle.fill", tint: OrbitoaColor.destructive)
        } else if let statusText = activeViewModel.statusMessage {
            bannerPill(text: statusText, icon: "checkmark.circle.fill", tint: OrbitoaColor.success)
        }
    }

    func bannerPill(text: String, icon: String, tint: Color) -> some View {
        HStack(spacing: OrbitoaSpacing.xs) {
            Image(systemName: icon)
                .font(.system(.caption, weight: .semibold))
                .foregroundStyle(tint)
                .accessibilityHidden(true)

            Text(text)
                .font(OrbitoaTypography.caption)
                .foregroundStyle(Color.white)
                .lineLimit(2)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, OrbitoaSpacing.sm)
        .padding(.vertical, OrbitoaSpacing.xs)
        .background(tint.opacity(0.18), in: RoundedRectangle(cornerRadius: OrbitoaRadius.sm, style: .continuous))
        .padding(.horizontal, OrbitoaSpacing.md)
        .padding(.bottom, OrbitoaSpacing.xs)
    }

    var transcriptScrollView: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: OrbitoaSpacing.md) {
                    ForEach(activeViewModel.messages) { message in
                        AICompanionMessageRow(
                            message: message,
                            use24Hour: use24Hour,
                            onAcceptProposal: { proposalID in
                                activeViewModel.acceptProposal(
                                    messageID: message.id,
                                    proposalID: proposalID,
                                    in: modelContext
                                )
                            },
                            onAcceptAll: {
                                activeViewModel.acceptAllProposals(
                                    in: message.id,
                                    in: modelContext
                                )
                            },
                            onApplyReshuffle: {
                                activeViewModel.applyReshuffleAction(
                                    messageID: message.id,
                                    tasks: existingTasks,
                                    in: modelContext
                                )
                            }
                        )
                        .id(message.id)
                    }
                }
                .padding(.horizontal, OrbitoaSpacing.md)
                .padding(.vertical, OrbitoaSpacing.sm)
            }
            .onChange(of: activeViewModel.messages.count) {
                guard let lastID = activeViewModel.messages.last?.id else { return }
                if reduceMotion {
                    proxy.scrollTo(lastID, anchor: .bottom)
                } else {
                    withAnimation(.easeOut(duration: 0.25)) {
                        proxy.scrollTo(lastID, anchor: .bottom)
                    }
                }
            }
        }
    }

    var quickPromptsRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: OrbitoaSpacing.xs) {
                ForEach(activeViewModel.quickPrompts) { prompt in
                    Button {
                        activeViewModel.sendQuickPrompt(prompt, existingTasks: existingTasks)
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: prompt.systemImage)
                                .font(.system(.caption, weight: .semibold))
                                .foregroundStyle(OrbitoaColor.hex("#D5C8F8"))
                                .accessibilityHidden(true)

                            Text(prompt.title)
                                .font(OrbitoaTypography.caption)
                                .foregroundStyle(Color.white)
                        }
                        .padding(.horizontal, OrbitoaSpacing.sm)
                        .frame(minHeight: 44)
                        .background(OrbitoaColor.aiBubble, in: Capsule())
                        .overlay(
                            Capsule().strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(prompt.title)
                    .accessibilityHint("Sends the quick prompt to Orbitoa AI")
                }
            }
            .padding(.horizontal, OrbitoaSpacing.md)
        }
    }

    var cameraCaptureAction: (() -> Void)? {
        #if canImport(UIKit)
        return GemmaCameraPickerSheet.isCameraAvailable ? { isShowingCameraSheet = true } : nil
        #else
        return nil
        #endif
    }

    var inputBarSection: some View {
        AICompanionInputBarLeafView(
            viewModel: activeViewModel,
            onToggleVoice: handleToggleVoice,
            onSend: {
                Task {
                    await activeViewModel.submitMultimodalTurn(
                        existingTasks: existingTasks,
                        in: modelContext
                    )
                }
            },
            onPickPhoto: { isShowingPhotoPicker = true },
            onCaptureCamera: cameraCaptureAction
        )
        .padding(.horizontal, OrbitoaSpacing.md)
        .padding(.top, OrbitoaSpacing.xs)
        .padding(.bottom, OrbitoaSpacing.md)
    }

    func handleToggleVoice() {
        let service = activeViewModel.gemmaService
        if service.isModelReady || service.audioRecorder.isRecording {
            Task { await service.toggleAudioRecording() }
        } else if activeViewModel.isListeningVoice {
            activeViewModel.cancelVoiceCapture()
        } else {
            activeViewModel.beginVoiceCapture()
        }
    }

    @ViewBuilder
    func attachMediaSheets<Content: View>(to content: Content) -> some View {
        let withPhotoPicker = applyPhotoPicker(to: content)
        #if canImport(UIKit)
        withPhotoPicker.sheet(isPresented: $isShowingCameraSheet) {
            GemmaCameraPickerSheet(
                onCapture: { data in
                    isShowingCameraSheet = false
                    Task { await activeViewModel.gemmaService.attachImage(rawData: data) }
                },
                onCancel: {
                    isShowingCameraSheet = false
                }
            )
        }
        #else
        withPhotoPicker
        #endif
    }

    @ViewBuilder
    func applyPhotoPicker<Content: View>(to content: Content) -> some View {
        #if canImport(PhotosUI)
        content
            .photosPicker(
                isPresented: $isShowingPhotoPicker,
                selection: $selectedPhotoItem,
                matching: .images
            )
            .onChange(of: selectedPhotoItem) { _, newItem in
                guard let newItem else { return }
                selectedPhotoItem = nil
                Task {
                    do {
                        if let data = try await newItem.loadTransferable(type: Data.self) {
                            await activeViewModel.gemmaService.attachImage(rawData: data)
                        } else {
                            activeViewModel.statusMessage = "Couldn't load the selected photo."
                        }
                    } catch {
                        activeViewModel.statusMessage = "Couldn't load the selected photo: \(error.localizedDescription)"
                    }
                }
            }
        #else
        content
        #endif
    }
}

/// Leaf view isolating recording-status subtitle updates from the parent `AICompanionView` body.
private struct AICompanionHeaderSubtitleLeafView: View {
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
private struct AICompanionInputBarLeafView: View {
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
            attachedImageData: service.attachedImage?.data,
            attachedAudioDurationSeconds: service.attachedAudioClips.isEmpty
                ? nil : service.attachedAudioDurationSeconds,
            onPickPhoto: onPickPhoto,
            onCaptureCamera: onCaptureCamera,
            onClearImage: { service.clearAttachedImage() },
            onClearAudio: { service.clearAttachedAudio() }
        )
    }
}