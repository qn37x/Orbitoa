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

    @Query(sort: \TiimoTask.sortOrder) private var existingTasks: [TiimoTask]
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
                    .padding(.horizontal, TiimoSpacing.md)
                    .padding(.top, TiimoSpacing.sm)
                    .padding(.bottom, TiimoSpacing.xs)

                modelStatusBanner

                statusBannerSection

                transcriptScrollView

                quickPromptsRow
                    .padding(.top, TiimoSpacing.xs)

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
            TiimoColor.aiCanvas.ignoresSafeArea()

            RadialGradient(
                colors: [
                    TiimoColor.aiGlow.opacity(0.95),
                    TiimoColor.aiCanvas.opacity(0.0)
                ],
                center: .top,
                startRadius: 24,
                endRadius: 420
            )
            .ignoresSafeArea()
        }
    }

    var headerSubtitle: String {
        if activeViewModel.gemmaService.audioRecorder.isRecording {
            return "Recording voice note..."
        }
        return activeViewModel.isListeningVoice ? "Listening to your thoughts..." : "Brain dump to calm plan"
    }

    var headerBar: some View {
        HStack(spacing: TiimoSpacing.sm) {
            TiimoOrbMascotView(mood: activeViewModel.orbMood, size: 46)

            VStack(alignment: .leading, spacing: 2) {
                Text("Tiimo AI")
                    .font(TiimoTypography.editorialHeadline)
                    .foregroundStyle(Color.white)

                Text(headerSubtitle)
                    .font(TiimoTypography.caption)
                    .foregroundStyle(Color.white.opacity(0.72))
            }

            Spacer(minLength: TiimoSpacing.xs)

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
            .accessibilityHint("Starts a fresh Tiimo AI chat")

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
            .accessibilityLabel("Close Tiimo AI")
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
            bannerPill(text: errorText, icon: "mic.slash.fill", tint: TiimoColor.destructive)
        } else if let mediaError = activeViewModel.gemmaService.mediaErrorMessage {
            bannerPill(text: mediaError, icon: "exclamationmark.circle.fill", tint: TiimoColor.destructive)
        } else if let statusText = activeViewModel.statusMessage {
            bannerPill(text: statusText, icon: "checkmark.circle.fill", tint: TiimoColor.success)
        }
    }

    func bannerPill(text: String, icon: String, tint: Color) -> some View {
        HStack(spacing: TiimoSpacing.xs) {
            Image(systemName: icon)
                .font(.system(.caption, weight: .semibold))
                .foregroundStyle(tint)
                .accessibilityHidden(true)

            Text(text)
                .font(TiimoTypography.caption)
                .foregroundStyle(Color.white)
                .lineLimit(2)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, TiimoSpacing.sm)
        .padding(.vertical, TiimoSpacing.xs)
        .background(tint.opacity(0.18), in: RoundedRectangle(cornerRadius: TiimoRadius.sm, style: .continuous))
        .padding(.horizontal, TiimoSpacing.md)
        .padding(.bottom, TiimoSpacing.xs)
    }

    var transcriptScrollView: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: TiimoSpacing.md) {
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
                .padding(.horizontal, TiimoSpacing.md)
                .padding(.vertical, TiimoSpacing.sm)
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
            HStack(spacing: TiimoSpacing.xs) {
                ForEach(activeViewModel.quickPrompts) { prompt in
                    Button {
                        activeViewModel.sendQuickPrompt(prompt, existingTasks: existingTasks)
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: prompt.systemImage)
                                .font(.system(.caption, weight: .semibold))
                                .foregroundStyle(TiimoColor.hex("#D5C8F8"))
                                .accessibilityHidden(true)

                            Text(prompt.title)
                                .font(TiimoTypography.caption)
                                .foregroundStyle(Color.white)
                        }
                        .padding(.horizontal, TiimoSpacing.sm)
                        .frame(minHeight: 44)
                        .background(TiimoColor.aiBubble, in: Capsule())
                        .overlay(
                            Capsule().strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(prompt.title)
                    .accessibilityHint("Sends the quick prompt to Tiimo AI")
                }
            }
            .padding(.horizontal, TiimoSpacing.md)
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
        let service = activeViewModel.gemmaService
        let draftBinding = Binding<String>(
            get: { activeViewModel.draftText },
            set: { activeViewModel.draftText = $0 }
        )

        return AICompanionInputBar(
            draftText: draftBinding,
            isListeningVoice: activeViewModel.isListeningVoice,
            isThinking: activeViewModel.isThinking,
            canSend: activeViewModel.canSendCurrentInput,
            onToggleVoice: handleToggleVoice,
            onSend: {
                Task {
                    await activeViewModel.submitMultimodalTurn(
                        existingTasks: existingTasks,
                        in: modelContext
                    )
                }
            },
            isRecordingAudioClip: service.audioRecorder.isRecording,
            audioCountdownSeconds: service.audioRecorder.remainingSeconds,
            attachedImageData: service.attachedImage?.data,
            attachedAudioDurationSeconds: service.attachedAudioClips.isEmpty
                ? nil : service.attachedAudioDurationSeconds,
            onPickPhoto: { isShowingPhotoPicker = true },
            onCaptureCamera: cameraCaptureAction,
            onClearImage: { service.clearAttachedImage() },
            onClearAudio: { service.clearAttachedAudio() }
        )
        .padding(.horizontal, TiimoSpacing.md)
        .padding(.top, TiimoSpacing.xs)
        .padding(.bottom, TiimoSpacing.md)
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
                    if let data = try? await newItem.loadTransferable(type: Data.self) {
                        await activeViewModel.gemmaService.attachImage(rawData: data)
                    }
                }
            }
        #else
        content
        #endif
    }
}
