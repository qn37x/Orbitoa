#if canImport(PhotosUI)
import PhotosUI
#endif
import SwiftData
import SwiftUI

/// Warm-noir OLED conversational AI companion matching reference screens with native iOS 26 Liquid Glass.
@MainActor
public struct AICompanionView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @Query(sort: \NebliiTask.sortOrder) private var existingTasks: [NebliiTask]
    @Query private var profiles: [UserProfile]

    @State private var fallbackViewModel = AICompanionViewModel()
    @State private var isShowingPhotoPicker = false
    @State private var isShowingCameraSheet = false
    @State private var isShowingHistoryDrawer = false
    @AppStorage("neblii.hasSeenModelSetupModal") private var hasSeenModelSetupModal = false
    @AppStorage("neblii.ai.selectedLanguage") private var storedLanguage: AICompanionLanguageOption = .english
    @State private var hasRestoredLanguage = false
    @State private var isShowingModelSetupModal = false
    @State private var isComposerFocused = false
    #if canImport(PhotosUI)
    @State private var selectedPhotoItems: [PhotosPickerItem] = []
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
        let baseContent = GeometryReader { proxy in
            let drawerWidth = min(proxy.size.width * 0.76, 316)

            ZStack(alignment: .leading) {
                AICompanionHistoryDrawerView(
                    sessions: activeViewModel.chatSessions,
                    activeSessionID: activeViewModel.activeSessionID,
                    onNewChat: { _ = activeViewModel.startNewChat(); setHistoryDrawer(open: false) },
                    onSelectSession: { session in activeViewModel.selectSession(session); setHistoryDrawer(open: false) },
                    onDeleteSession: { session in activeViewModel.deleteSession(session) },
                    onClose: { setHistoryDrawer(open: false) }
                )
                .frame(width: drawerWidth)
                .allowsHitTesting(isShowingHistoryDrawer)
                .accessibilityHidden(!isShowingHistoryDrawer)

                drawerStage(width: proxy.size.width, height: proxy.size.height, drawerWidth: drawerWidth)
            }
            .background(NebliiColor.oledSurface.ignoresSafeArea())
        }
        .onAppear { handleAppear() }
        .onChange(of: activeViewModel.selectedLanguage) { _, newValue in storedLanguage = newValue }
        .onDisappear {
            activeViewModel.cancelVoiceCapture()
            activeViewModel.cancelEmpatheticVoiceCapture()
            activeViewModel.voiceResponder.stopSpeaking()
        }

        return attachMediaSheets(to: baseContent)
    }
}

private extension AICompanionView {
    var activeViewModel: AICompanionViewModel {
        injectedViewModel ?? fallbackViewModel
    }

    func handleAppear() {
        if !hasRestoredLanguage {
            activeViewModel.selectedLanguage = storedLanguage
            hasRestoredLanguage = true
        }
        activeViewModel.attachModelContextIfNeeded(modelContext)
        guard !hasSeenModelSetupModal,
              case .notDownloaded = activeViewModel.companionService.downloadManager.state else { return }
        hasSeenModelSetupModal = true
        isShowingModelSetupModal = true
    }

    var currentHeroVisualState: NebliiAIOrbVisualState {
        .resolve(
            hasError: activeViewModel.voiceErrorMessage != nil,
            isListening: activeViewModel.isListeningVoice,
            isListeningEmpathy: activeViewModel.isListeningEmpathy,
            isThinking: activeViewModel.isThinking,
            isSpeaking: activeViewModel.isSpeakingReply,
            downloadState: activeViewModel.companionService.downloadManager.state,
            hasStatus: activeViewModel.statusMessage != nil
        )
    }

    var use24Hour: Bool {
        profiles.first?.use24HourClock ?? false
    }

    func setHistoryDrawer(open: Bool) {
        if reduceMotion { isShowingHistoryDrawer = open } else {
            withAnimation(.snappy(duration: 0.28)) { isShowingHistoryDrawer = open }
        }
    }

    @ViewBuilder
    func drawerStage(width: CGFloat, height: CGFloat, drawerWidth: CGFloat) -> some View {
        let stage = mainChatStage
            .frame(width: width, height: height)

        Group {
            if isShowingHistoryDrawer {
                let drawerShape = RoundedRectangle(cornerRadius: 28, style: .continuous)
                stage
                    .clipShape(drawerShape)
                    .overlay(drawerShape.strokeBorder(NebliiColor.hairlineBorder, lineWidth: 1))
            } else {
                stage
            }
        }
        .offset(x: isShowingHistoryDrawer ? drawerWidth : 0)
        .overlay {
            if isShowingHistoryDrawer {
                Color.black.opacity(0.08)
                    .contentShape(Rectangle())
                    .offset(x: drawerWidth)
                    .onTapGesture { setHistoryDrawer(open: false) }
            }
        }
    }

    var mainChatStage: some View {
        ZStack(alignment: .top) {
            warmNoirBackground
                .allowsHitTesting(false)

            Group {
                if activeViewModel.hasUserConversation {
                    transcriptScrollView
                } else {
                    let hasDraft = !activeViewModel.draftText
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                        .isEmpty
                    AICompanionHeroStageView(
                        visualState: currentHeroVisualState, isThinking: activeViewModel.isThinking,
                        isListeningVoice: activeViewModel.isListeningVoice, hasDraftText: hasDraft,
                        isComposerFocused: isComposerFocused,
                        userDisplayName: profiles.first?.displayName,
                        onSelectPrompt: { prompt in activeViewModel.sendQuickPrompt(prompt, existingTasks: existingTasks) },
                        onStartEmpatheticVoice: { activeViewModel.beginEmpatheticVoiceCapture() },
                        onStopEmpatheticVoice: {
                            Task {
                                await activeViewModel.finishEmpatheticVoiceCapture(
                                    existingTasks: existingTasks, in: modelContext
                                )
                            }
                        }
                    )
                    .padding(.top, 56)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                VStack(spacing: 0) {
                    statusBannerSection
                    inputBarSection
                }
                .background(Color.clear)
            }
            .zIndex(0)

            if activeViewModel.hasUserConversation {
                topScrollScrim
                    .zIndex(1)
            }

            VStack(spacing: 0) {
                topBar
                    .padding(.horizontal, NebliiSpacing.md)
                    .padding(.top, NebliiSpacing.xs)

                modelStatusBanner
            }
            .zIndex(2)
        }
    }

    var topScrollScrim: some View {
        LinearGradient(
            colors: [NebliiColor.canvas.opacity(0.72), NebliiColor.canvas.opacity(0.28), .clear],
            startPoint: .top, endPoint: .bottom
        ).frame(height: 84).ignoresSafeArea(edges: .top).allowsHitTesting(false)
    }

    var warmNoirBackground: some View {
        ZStack {
            NebliiColor.canvas.ignoresSafeArea()
            RadialGradient(
                colors: [NebliiColor.cosmicLatte.opacity(0.14), NebliiColor.cosmicLatte.opacity(0.03), .clear],
                center: .top, startRadius: 20, endRadius: 440
            ).ignoresSafeArea()
        }
    }

    var topBar: some View {
        HStack {
            Button {
                setHistoryDrawer(open: !isShowingHistoryDrawer)
            } label: {
                VStack(alignment: .leading, spacing: 5) {
                    Capsule()
                        .fill(NebliiColor.primaryInk)
                        .frame(width: 16, height: 2)
                    Capsule()
                        .fill(NebliiColor.primaryInk)
                        .frame(width: 10, height: 2)
                }
                .frame(width: 44, height: 44)
                .contentShape(Circle())
                .background(reduceTransparency ? NebliiColor.oledElevated : .clear, in: Circle())
                .glassEffect(reduceTransparency ? .identity : .regular.interactive(), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Chat history")
            .accessibilityHint("Opens past Neblii AI conversations")

            Spacer()

            if let onDismiss {
                Button {
                    activeViewModel.cancelVoiceCapture()
                    activeViewModel.cancelEmpatheticVoiceCapture()
                    activeViewModel.voiceResponder.stopSpeaking()
                            onDismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(NebliiColor.primaryInk)
                        .frame(width: 44, height: 44)
                        .contentShape(Circle())
                        .background(reduceTransparency ? NebliiColor.oledElevated : .clear, in: Circle())
                        .glassEffect(reduceTransparency ? .identity : .regular.interactive(), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close Neblii AI")
            }
        }
    }

    var modelStatusBanner: some View {
        let downloadManager = activeViewModel.companionService.downloadManager
        return NebliiModelStatusBannerView(
            downloadState: downloadManager.state,
            ramWarningMessage: activeViewModel.companionService.ramWarningMessage,
            modeLabel: activeViewModel.companionService.userFacingModeLabel,
            approximateSizeLabel: activeViewModel.companionService.approximateDownloadSizeLabel,
            onDownload: { isShowingModelSetupModal = true },
            onPause: { downloadManager.pauseDownload() },
            onResume: { downloadManager.resumeDownload() },
            onRetry: { downloadManager.retryDownload() }
        )
    }

    @ViewBuilder
    var statusBannerSection: some View {
        if let errorText = activeViewModel.voiceErrorMessage {
            let isVoiceIssue = errorText.localizedCaseInsensitiveContains("mic")
                || errorText.localizedCaseInsensitiveContains("voice")
                || errorText.localizedCaseInsensitiveContains("speech")
            let errorIcon = isVoiceIssue ? "mic.slash.fill" : "exclamationmark.circle.fill"
            bannerPill(text: errorText, icon: errorIcon, tint: NebliiColor.destructive)
                .nebliiAutoDismiss(id: "voice-\(errorText)", after: .seconds(4.5)) {
                    activeViewModel.voiceErrorMessage = nil
                }
        } else if let mediaError = activeViewModel.companionService.mediaErrorMessage {
            bannerPill(text: mediaError, icon: "exclamationmark.circle.fill", tint: NebliiColor.destructive)
                .nebliiAutoDismiss(id: "media-\(mediaError)", after: .seconds(4.5)) {
                    activeViewModel.companionService.clearMediaError()
                }
        } else if let statusText = activeViewModel.statusMessage {
            bannerPill(text: statusText, icon: "checkmark.circle.fill", tint: NebliiColor.success)
                .nebliiAutoDismiss(id: "status-\(statusText)", after: .seconds(3.5)) {
                    activeViewModel.statusMessage = nil
                }
        }
    }

    func bannerPill(text: String, icon: String, tint: Color) -> some View {
        HStack(spacing: NebliiSpacing.sm) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 30, height: 30)
                .background(
                    Circle().fill(reduceTransparency ? NebliiColor.oledElevated : tint.opacity(0.16))
                )
                .accessibilityHidden(true)

            Text(text)
                .font(NebliiTypography.cardSubtitle)
                .foregroundStyle(NebliiColor.primaryInk)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, NebliiSpacing.sm)
        .padding(.vertical, NebliiSpacing.xs)
        .background(
            reduceTransparency ? NebliiColor.elevatedSurface : .clear,
            in: RoundedRectangle(cornerRadius: NebliiRadius.card, style: .continuous)
        )
        .glassEffect(
            reduceTransparency ? .identity : .regular,
            in: RoundedRectangle(cornerRadius: NebliiRadius.card, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: NebliiRadius.card, style: .continuous)
                .strokeBorder(NebliiColor.hairlineBorder, lineWidth: 1)
        )
        .padding(.horizontal, NebliiSpacing.md)
        .padding(.top, NebliiSpacing.xs)
    }

    var transcriptScrollView: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: NebliiSpacing.md) {
                    ForEach(activeViewModel.conversationMessages) { message in
                        AICompanionMessageRow(
                            message: message,
                            use24Hour: use24Hour,
                            canUndoWorkspacePlan: activeViewModel.canUndoWorkspacePlan(for: message.id),
                            onAcceptProposal: { proposalID in
                                activeViewModel.acceptProposal(messageID: message.id, proposalID: proposalID, in: modelContext)
                            },
                            onAcceptAll: { activeViewModel.acceptAllProposals(in: message.id, in: modelContext) },
                            onApplyReshuffle: {
                                activeViewModel.applyReshuffleAction(
                                    messageID: message.id, tasks: existingTasks, in: modelContext
                                )
                            },
                            onDismissPlan: { activeViewModel.dismissProposedPlan(in: message.id) },
                            onToggleWorkspaceChange: { opID in
                                activeViewModel.toggleWorkspaceChange(messageID: message.id, operationID: opID)
                            },
                            onApplyWorkspacePlan: {
                                activeViewModel.applyWorkspacePlan(in: message.id, in: modelContext)
                            },
                            onUndoWorkspacePlan: {
                                activeViewModel.undoLastWorkspacePlan(in: modelContext)
                            },
                            onDismissWorkspacePlan: { activeViewModel.dismissWorkspacePlan(in: message.id) }
                        )
                        .id(message.id)
                    }

                    if activeViewModel.isThinking {
                        HStack(spacing: NebliiSpacing.xs) {
                            NebliiAIOrbStateView(state: .thinking, size: 32)
                            Text("Thinking…")
                                .font(NebliiTypography.cardSubtitle)
                                .foregroundStyle(NebliiColor.secondaryInk)
                            Spacer(minLength: 0)
                        }
                        .id("neblii-thinking-indicator")
                    }
                }
                .padding(.horizontal, NebliiSpacing.md)
                .padding(.top, 64)
                .padding(.bottom, NebliiSpacing.md)
            }
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: activeViewModel.messages.count) {
                guard let lastID = activeViewModel.conversationMessages.last?.id else { return }
                if reduceMotion { proxy.scrollTo(lastID, anchor: .bottom) } else {
                    withAnimation(.easeOut(duration: 0.25)) { proxy.scrollTo(lastID, anchor: .bottom) }
                }
            }
        }
    }

    var cameraCaptureAction: (() -> Void)? {
        #if canImport(UIKit)
        return NebliiCameraPickerSheet.isCameraAvailable ? { isShowingCameraSheet = true } : nil
        #else
        return nil
        #endif
    }

    var inputBarSection: some View {
        AICompanionInputBarLeafView(
            viewModel: activeViewModel,
            onToggleVoice: handleToggleVoice,
            onSend: {
                if activeViewModel.isListeningVoice { activeViewModel.stopVoiceCapture() }
                Task { await activeViewModel.submitMultimodalTurn(existingTasks: existingTasks, in: modelContext) }
            },
            onPickPhoto: { isShowingPhotoPicker = true },
            onCaptureCamera: cameraCaptureAction,
            onFocusChange: { focused in
                if reduceMotion { isComposerFocused = focused } else {
                    withAnimation(.snappy(duration: 0.22)) { isComposerFocused = focused }
                }
            }
        )
        .padding(.horizontal, NebliiSpacing.md)
        .padding(.top, NebliiSpacing.xs)
        .padding(.bottom, NebliiSpacing.sm)
    }

    func handleToggleVoice() {
        if activeViewModel.isListeningVoice { activeViewModel.stopVoiceCapture() } else { activeViewModel.beginVoiceCapture() }
    }

    @ViewBuilder
    func attachMediaSheets<Content: View>(to content: Content) -> some View {
        let withSetupModal = content.sheet(isPresented: $isShowingModelSetupModal) {
            let dm = activeViewModel.companionService.downloadManager
            ModelSetupModalView(
                downloadState: dm.state, ramWarningMessage: activeViewModel.companionService.ramWarningMessage,
                modeLabel: activeViewModel.companionService.userFacingModeLabel,
                approximateSizeLabel: activeViewModel.companionService.approximateDownloadSizeLabel,
                onDownload: { dm.startDownload() }, onPause: { dm.pauseDownload() },
                onResume: { dm.resumeDownload() }, onRetry: { dm.retryDownload() },
                onDismiss: { isShowingModelSetupModal = false }
            ).presentationDetents([.medium, .large])
        }
        let withPhotoPicker = applyPhotoPicker(to: withSetupModal)
        #if canImport(UIKit)
        withPhotoPicker.sheet(isPresented: $isShowingCameraSheet) {
            NebliiCameraPickerSheet(
                onCapture: { data in
                    isShowingCameraSheet = false
                    Task { await activeViewModel.companionService.attachImage(rawData: data) }
                },
                onCancel: { isShowingCameraSheet = false }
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
                isPresented: $isShowingPhotoPicker, selection: $selectedPhotoItems,
                maxSelectionCount: NebliiCompanionService.maxAttachedImages,
                selectionBehavior: .ordered, matching: .images
            )
            .onChange(of: selectedPhotoItems) { _, newItems in
                guard !newItems.isEmpty else { return }
                selectedPhotoItems = []
                Task {
                    var loadedData: [Data] = []
                    loadedData.reserveCapacity(newItems.count)
                    for item in newItems {
                        if let data = try? await item.loadTransferable(type: Data.self) { loadedData.append(data) }
                    }
                    if !loadedData.isEmpty { await activeViewModel.companionService.attachImages(loadedData) }
                }
            }
        #else
        content
        #endif
    }
}

#Preview("AI Companion") {
    let config = ModelConfiguration(isStoredInMemoryOnly: true, groupContainer: .none, cloudKitDatabase: .none)
    if let container = try? ModelContainer(
        for: NebliiTask.self, SubTask.self, UserProfile.self, NebliiChatSession.self, configurations: config
    ) {
        return AICompanionView()
            .modelContainer(container)
            .preferredColorScheme(.dark)
    }
    return EmptyView()
}
