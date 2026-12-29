#if canImport(PhotosUI)
import PhotosUI
#endif
import SwiftData
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Warm-noir OLED conversational AI companion matching reference screens with native iOS 26 Liquid Glass.
@MainActor
public struct AICompanionView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) var reduceTransparency
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @Query(sort: \LiviiTask.sortOrder) private var existingTasks: [LiviiTask]
    @Query private var profiles: [UserProfile]

    @State private var fallbackViewModel = AICompanionViewModel()
    @State private var isShowingPhotoPicker = false
    @State private var isShowingCameraSheet = false
    @State private var isShowingHistoryDrawer = false
    @AppStorage("livii.hasSeenModelSetupModal") private var hasSeenModelSetupModal = false
    @AppStorage("livii.ai.selectedLanguage") private var storedLanguage: AICompanionLanguageOption = .english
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
            .background(LiviiColor.oledSurface.ignoresSafeArea())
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

extension AICompanionView {
    var activeViewModel: AICompanionViewModel {
        injectedViewModel ?? fallbackViewModel
    }
}

private extension AICompanionView {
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

    func dismissKeyboard() {
        #if canImport(UIKit)
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        #endif
    }

    var currentHeroVisualState: LiviiAIOrbVisualState {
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
        if open { dismissKeyboard() }
        if reduceMotion { isShowingHistoryDrawer = open } else {
            withAnimation(.snappy(duration: 0.28)) { isShowingHistoryDrawer = open }
        }
    }

    var historyDrawerSwipeGesture: some Gesture {
        DragGesture(minimumDistance: 20, coordinateSpace: .local).onEnded { value in
            let dx = value.translation.width
            guard abs(dx) > abs(value.translation.height) * 1.2 else { return }
            if !isShowingHistoryDrawer && value.startLocation.x <= 48 && dx > 52 {
                setHistoryDrawer(open: true)
            } else if isShowingHistoryDrawer && dx < -48 {
                setHistoryDrawer(open: false)
            }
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
                    .overlay(drawerShape.strokeBorder(LiviiColor.hairlineBorder, lineWidth: 1))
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
        .simultaneousGesture(historyDrawerSwipeGesture)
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
                            activeViewModel.enqueueEmpatheticVoiceCompletion(
                                existingTasks: existingTasks, in: modelContext
                            )
                        },
                        onDismissKeyboard: dismissKeyboard
                    )
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .safeAreaInset(edge: .top, spacing: 0) {
                VStack(spacing: 0) {
                    topBar
                        .padding(.horizontal, LiviiSpacing.md)
                        .padding(.top, LiviiSpacing.xs)
                        .padding(.bottom, LiviiSpacing.xs)

                    modelStatusBanner
                }
                .background(topHeaderBackdrop)
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                VStack(spacing: 0) {
                    statusBannerSection
                    inputBarSection
                }
                .background(Color.clear)
            }
        }
    }

    var topHeaderBackdrop: some View {
        LinearGradient(
            colors: [LiviiColor.canvas.opacity(0.92), LiviiColor.canvas.opacity(0.6), .clear],
            startPoint: .top, endPoint: .bottom
        ).ignoresSafeArea(edges: .top).allowsHitTesting(false)
    }

    var warmNoirBackground: some View {
        ZStack {
            LiviiColor.canvas.ignoresSafeArea()
            RadialGradient(
                colors: [LiviiColor.cosmicLatte.opacity(0.08), LiviiColor.cosmicLatte.opacity(0.02), .clear],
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
                    Capsule().fill(LiviiColor.primaryInk).frame(width: 16, height: 2)
                    Capsule().fill(LiviiColor.primaryInk).frame(width: 10, height: 2)
                }
                .frame(width: 44, height: 44)
                .contentShape(Circle())
                .background(reduceTransparency ? LiviiColor.oledElevated : .clear, in: Circle())
                .glassEffect(reduceTransparency ? .identity : .regular.interactive(), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Chat history")
            .accessibilityHint("Opens past Livii AI conversations")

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
                        .foregroundStyle(LiviiColor.primaryInk)
                        .frame(width: 44, height: 44)
                        .contentShape(Circle())
                        .background(reduceTransparency ? LiviiColor.oledElevated : .clear, in: Circle())
                        .glassEffect(reduceTransparency ? .identity : .regular.interactive(), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close Livii AI")
            }
        }
    }

    var modelStatusBanner: some View {
        let downloadManager = activeViewModel.companionService.downloadManager
        return LiviiModelStatusBannerView(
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

    var transcriptScrollView: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: LiviiSpacing.md) {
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
                        HStack(spacing: LiviiSpacing.xs) {
                            LiviiAIOrbStateView(state: .thinking, size: 32)
                            Text("Thinking…")
                                .font(LiviiTypography.cardSubtitle)
                                .foregroundStyle(LiviiColor.secondaryInk)
                            Spacer(minLength: 0)
                        }
                        .id("livii-thinking-indicator")
                    }
                }
                .padding(.horizontal, LiviiSpacing.md)
                .padding(.top, LiviiSpacing.sm)
                .padding(.bottom, LiviiSpacing.md)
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
        return LiviiCameraPickerSheet.isCameraAvailable ? {
            Task {
                switch await LiviiCameraAuthorizationHelper.resolveAuthorization() {
                case .authorized: isShowingCameraSheet = true
                case .denied(let msg): activeViewModel.voiceErrorMessage = msg
                case .unavailable: activeViewModel.voiceErrorMessage = "Camera isn’t available on this device."
                }
            }
        } : nil
        #else
        return nil
        #endif
    }

    var inputBarSection: some View {
        AICompanionInputBarLeafView(
            viewModel: activeViewModel,
            onToggleVoice: handleToggleVoice,
            onSend: {
                activeViewModel.enqueueMultimodalTurn(existingTasks: existingTasks, in: modelContext)
            },
            onPickPhoto: { isShowingPhotoPicker = true },
            onCaptureCamera: cameraCaptureAction,
            onFocusChange: { focused in
                if reduceMotion { isComposerFocused = focused } else {
                    withAnimation(.snappy(duration: 0.22)) { isComposerFocused = focused }
                }
            }
        )
        .padding(.horizontal, LiviiSpacing.md)
        .padding(.top, LiviiSpacing.xs)
        .padding(.bottom, LiviiSpacing.sm)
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
        let paywallBinding = Binding(
            get: { activeViewModel.isShowingPaywall },
            set: { activeViewModel.isShowingPaywall = $0 }
        )
        let withPaywall = withSetupModal.sheet(isPresented: paywallBinding) {
            LiviiPaywallView(storeManager: activeViewModel.storeManager ?? LiviiStoreManager()) {
                activeViewModel.isShowingPaywall = false
            }
        }
        let withPhotoPicker = applyPhotoPicker(to: withPaywall)
        #if canImport(UIKit)
        withPhotoPicker.sheet(isPresented: $isShowingCameraSheet) {
            LiviiCameraPickerSheet(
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
                maxSelectionCount: LiviiCompanionService.maxAttachedImages,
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
                    if !loadedData.isEmpty {
                        await activeViewModel.companionService.attachImages(loadedData)
                    } else {
                        activeViewModel.voiceErrorMessage = "Couldn’t load that photo. Check Photos permissions in Settings."
                    }
                }
            }
        #else
        content
        #endif
    }
}
