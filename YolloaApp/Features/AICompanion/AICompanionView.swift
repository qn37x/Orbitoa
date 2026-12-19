#if canImport(PhotosUI)
import PhotosUI
#endif
import SwiftData
import SwiftUI

/// Six-state AI Companion experience: Idle Landing, Keyboard Typing, Live Voice, Draft Review, History Drawer, and Thread.
@MainActor
public struct AICompanionView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @Query(sort: \YolloaTask.sortOrder) private var existingTasks: [YolloaTask]
    @Query private var profiles: [UserProfile]
    @Query(sort: \AICompanionThreadRecord.updatedAt, order: .reverse)
    private var historyRecords: [AICompanionThreadRecord]

    @State private var fallbackViewModel = AICompanionViewModel()
    @State private var isDrawerOpen: Bool
    @State private var isShowingPhotoPicker = false
    @State private var isShowingCameraSheet = false
    @FocusState private var isComposerFocused: Bool
    #if canImport(PhotosUI)
    @State private var selectedPhotoItem: PhotosPickerItem?
    #endif

    private let injectedViewModel: AICompanionViewModel?
    private let selectedTab: AppTab?
    private let showFloatingDock: Bool
    private let onSelectTab: ((AppTab) -> Void)?
    private let onDismiss: (() -> Void)?

    public init(
        viewModel: AICompanionViewModel? = nil,
        selectedTab: AppTab? = nil,
        showFloatingDock: Bool = true,
        initiallyOpenDrawer: Bool = false,
        onSelectTab: ((AppTab) -> Void)? = nil,
        onDismiss: (() -> Void)? = nil
    ) {
        self.injectedViewModel = viewModel
        self.selectedTab = selectedTab
        self.showFloatingDock = showFloatingDock
        self._isDrawerOpen = State(initialValue: initiallyOpenDrawer)
        self.onSelectTab = onSelectTab
        self.onDismiss = onDismiss
    }

    public var body: some View {
        let baseContent = GeometryReader { proxy in
            let drawerWidth = proxy.size.width * 0.73
            ZStack(alignment: .leading) {
                AICompanionHistoryDrawerView(
                    sessions: historyRecords,
                    activeSessionID: activeViewModel.activeSessionID,
                    onNewChat: handleStartNewSession,
                    onSelectSession: handleSelectSession,
                    onDeleteSession: handleDeleteSession
                )
                .frame(width: drawerWidth)

                mainCanvas
                    .frame(width: proxy.size.width, height: proxy.size.height)
                    .clipShape(
                        RoundedRectangle(
                            cornerRadius: isDrawerOpen ? YolloaRadius.sheet : 0,
                            style: .continuous
                        )
                    )
                    .shadow(
                        color: Color.black.opacity(isDrawerOpen ? 0.35 : 0),
                        radius: 16,
                        x: -6,
                        y: 0
                    )
                    .offset(x: isDrawerOpen ? drawerWidth : 0)
                    .overlay {
                        if isDrawerOpen {
                            drawerDismissOverlay
                                .offset(x: drawerWidth)
                        }
                    }
            }
            .overlay(alignment: .bottom) {
                if shouldShowFloatingDock {
                    YolloaFloatingTabDock(
                        selectedTab: selectedTab,
                        isAICompanionActive: true,
                        onSelectTab: handleSelectDockTab,
                        onTapAICompanion: {
                            if isDrawerOpen {
                                setDrawerOpen(false)
                            }
                        }
                    )
                    .padding(.horizontal, YolloaSpacing.md)
                    .padding(.bottom, YolloaSpacing.xs)
                }
            }
        }
        .background(YolloaColor.aiDrawerCanvas.ignoresSafeArea())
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

    var isVoiceRecordingActive: Bool {
        activeViewModel.isListeningVoice || activeViewModel.gemmaService.audioRecorder.isRecording
    }

    var shouldShowFloatingDock: Bool {
        showFloatingDock && !isComposerFocused
    }

    var shouldShowQuickPrompts: Bool {
        activeViewModel.messages.isEmpty
            && !isComposerFocused
            && !isVoiceRecordingActive
            && !activeViewModel.hasNonEmptyDraft
    }

    var composerMode: AICompanionComposerMode {
        if isVoiceRecordingActive {
            return .recording
        }
        if activeViewModel.hasNonEmptyDraft {
            return .draftReview
        }
        if isComposerFocused {
            return .typing
        }
        return .collapsed
    }

    var heroCopy: AICompanionHeroCopy {
        if isVoiceRecordingActive {
            return .recording
        }
        if activeViewModel.hasNonEmptyDraft {
            return .draftReview
        }
        return .idle
    }

    var shouldShowModelBanner: Bool {
        let state = activeViewModel.gemmaService.downloadManager.state
        let hasWarning = activeViewModel.gemmaService.ramWarningMessage != nil
        if case .ready = state {
            return hasWarning
        }
        return true
    }

    var mainCanvas: some View {
        ZStack {
            oledCanvasBackground

            VStack(spacing: 0) {
                AICompanionTopBar(onTapMenu: {
                    isComposerFocused = false
                    if isVoiceRecordingActive {
                        activeViewModel.stopVoiceCaptureKeepingDraft()
                    }
                    setDrawerOpen(!isDrawerOpen)
                })
                .padding(.bottom, YolloaSpacing.xs)

                if shouldShowModelBanner {
                    modelStatusBanner
                }

                statusBannerSection

                if activeViewModel.messages.isEmpty {
                    idleHeroSection
                } else {
                    transcriptScrollView
                }

                if shouldShowQuickPrompts {
                    AICompanionQuickPromptsStack(
                        prompts: activeViewModel.quickPrompts,
                        onSelectPrompt: handleQuickPrompt
                    )
                    .padding(.bottom, 18)
                }

                inputBarSection
            }
            .padding(.bottom, shouldShowFloatingDock ? 72 : YolloaSpacing.xs)
        }
    }

    var oledCanvasBackground: some View {
        ZStack {
            YolloaColor.aiCanvas.ignoresSafeArea()

            RadialGradient(
                colors: [
                    YolloaColor.aiGlow,
                    YolloaColor.aiCanvas.opacity(0.0)
                ],
                center: .top,
                startRadius: 20,
                endRadius: 340
            )
            .ignoresSafeArea()
        }
        .contentShape(Rectangle())
        .onTapGesture {
            if isComposerFocused {
                isComposerFocused = false
            }
        }
    }

    var idleHeroSection: some View {
        VStack(spacing: 0) {
            Spacer(minLength: YolloaSpacing.md)
            AICompanionHeroView(copy: heroCopy, isCompact: isComposerFocused)
            Spacer(minLength: YolloaSpacing.md)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    var drawerDismissOverlay: some View {
        Color.clear
            .contentShape(Rectangle())
            .onTapGesture {
                setDrawerOpen(false)
            }
            .gesture(
                DragGesture(minimumDistance: 20)
                    .onEnded { value in
                        if value.translation.width < -36 {
                            setDrawerOpen(false)
                        }
                    }
            )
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
            bannerPill(text: errorText, icon: "mic.slash.fill", tint: YolloaColor.destructive)
        } else if let mediaError = activeViewModel.gemmaService.mediaErrorMessage {
            bannerPill(text: mediaError, icon: "exclamationmark.circle.fill", tint: YolloaColor.destructive)
        } else if let statusText = activeViewModel.statusMessage {
            bannerPill(text: statusText, icon: "checkmark.circle.fill", tint: YolloaColor.success)
        }
    }

    func bannerPill(text: String, icon: String, tint: Color) -> some View {
        HStack(spacing: YolloaSpacing.xs) {
            Image(systemName: icon)
                .font(.system(.caption, weight: .semibold))
                .foregroundStyle(tint)
                .accessibilityHidden(true)

            Text(text)
                .font(YolloaTypography.caption)
                .foregroundStyle(Color.white)
                .lineLimit(2)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, YolloaSpacing.sm)
        .padding(.vertical, YolloaSpacing.xs)
        .background(tint.opacity(0.18), in: RoundedRectangle(cornerRadius: YolloaRadius.sm, style: .continuous))
        .padding(.horizontal, YolloaSpacing.md)
        .padding(.bottom, YolloaSpacing.xs)
    }

    var transcriptScrollView: some View {
        AICompanionTranscriptView(
            messages: activeViewModel.messages,
            isThinking: activeViewModel.isThinking,
            use24Hour: use24Hour,
            onAcceptProposal: { messageID, proposalID in
                activeViewModel.acceptProposal(
                    messageID: messageID,
                    proposalID: proposalID,
                    in: modelContext
                )
            },
            onAcceptAll: { messageID in
                activeViewModel.acceptAllProposals(in: messageID, in: modelContext)
            },
            onApplyReshuffle: { messageID in
                activeViewModel.applyReshuffleAction(
                    messageID: messageID,
                    tasks: existingTasks,
                    in: modelContext
                )
            }
        )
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
            onSend: handleSend,
            isRecordingAudioClip: service.audioRecorder.isRecording,
            audioCountdownSeconds: service.audioRecorder.remainingSeconds,
            audioElapsedSeconds: service.audioRecorder.elapsedSeconds,
            attachedImageData: service.attachedImage?.data,
            attachedAudioDurationSeconds: service.attachedAudioClips.isEmpty
                ? nil : service.attachedAudioDurationSeconds,
            onPickPhoto: { isShowingPhotoPicker = true },
            onCaptureCamera: cameraCaptureAction,
            onClearImage: { service.clearAttachedImage() },
            onClearAudio: { service.clearAttachedAudio() },
            composerMode: composerMode,
            selectedLocale: activeViewModel.selectedSpeechLocale,
            onSelectLocale: { activeViewModel.selectedSpeechLocale = $0 },
            onStopRecording: handleStopRecording,
            onResetDraft: { activeViewModel.resetDraft() },
            onTapCollapsed: { isComposerFocused = true },
            focusBinding: $isComposerFocused
        )
        .padding(.horizontal, isComposerFocused ? YolloaSpacing.sm : YolloaSpacing.md)
        .padding(.bottom, isComposerFocused ? YolloaSpacing.xs : 14)
    }

    func setDrawerOpen(_ open: Bool) {
        if reduceMotion {
            isDrawerOpen = open
        } else {
            withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
                isDrawerOpen = open
            }
        }
    }

    func handleQuickPrompt(_ prompt: AICompanionQuickPrompt) {
        activeViewModel.sendQuickPrompt(prompt, existingTasks: existingTasks)
        _ = activeViewModel.saveCurrentSession(in: modelContext)
    }

    func handleToggleVoice() {
        isComposerFocused = false
        let service = activeViewModel.gemmaService
        if service.isModelReady || service.audioRecorder.isRecording {
            Task { await service.toggleAudioRecording() }
        } else if activeViewModel.isListeningVoice {
            activeViewModel.stopVoiceCaptureKeepingDraft()
        } else {
            activeViewModel.beginVoiceCapture()
        }
    }

    func handleStopRecording() {
        let service = activeViewModel.gemmaService
        if service.audioRecorder.isRecording {
            Task { await service.toggleAudioRecording() }
        }
        activeViewModel.stopVoiceCaptureKeepingDraft()
        if activeViewModel.hasNonEmptyDraft {
            isComposerFocused = true
        }
    }

    func handleSend() {
        if activeViewModel.isListeningVoice {
            activeViewModel.stopVoiceCaptureKeepingDraft()
        }
        isComposerFocused = false
        Task {
            if activeViewModel.gemmaService.audioRecorder.isRecording {
                await activeViewModel.gemmaService.toggleAudioRecording()
            }
            await activeViewModel.submitMultimodalTurn(
                existingTasks: existingTasks,
                in: modelContext
            )
        }
    }

    func handleStartNewSession() {
        activeViewModel.startNewSession(in: modelContext)
        setDrawerOpen(false)
    }

    func handleSelectSession(_ record: AICompanionThreadRecord) {
        activeViewModel.loadSession(record)
        setDrawerOpen(false)
    }

    func handleDeleteSession(_ record: AICompanionThreadRecord) {
        if activeViewModel.activeSessionID == record.id {
            activeViewModel.clearConversation()
        }
        modelContext.delete(record)
        try? modelContext.save()
    }

    func handleSelectDockTab(_ tab: AppTab) {
        setDrawerOpen(false)
        activeViewModel.cancelVoiceCapture()
        activeViewModel.gemmaService.cancelActiveRecording()
        if let onSelectTab {
            onSelectTab(tab)
        } else if let onDismiss {
            onDismiss()
        } else {
            dismiss()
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
