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

    @Query(sort: \OrbitoaTask.sortOrder) private var existingTasks: [OrbitoaTask]
    @Query private var profiles: [UserProfile]

    @State private var fallbackViewModel = AICompanionViewModel()
    @State private var isShowingPhotoPicker = false
    @State private var isShowingCameraSheet = false
    @State private var isShowingHistoryDrawer = false
    @AppStorage("orbitoa.hasSeenModelSetupModal") private var hasSeenModelSetupModal = false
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
                    onNewChat: {
                        _ = activeViewModel.startNewChat()
                        setHistoryDrawer(open: false)
                    },
                    onSelectSession: { session in
                        activeViewModel.selectSession(session)
                        setHistoryDrawer(open: false)
                    },
                    onDeleteSession: { session in
                        activeViewModel.deleteSession(session)
                    },
                    onClose: { setHistoryDrawer(open: false) }
                )
                .frame(width: drawerWidth)
                .allowsHitTesting(isShowingHistoryDrawer)
                .accessibilityHidden(!isShowingHistoryDrawer)

                drawerStage(width: proxy.size.width, height: proxy.size.height, drawerWidth: drawerWidth)
            }
            .background(OrbitoaColor.oledSurface.ignoresSafeArea())
        }
        .preferredColorScheme(.dark)
        .onAppear {
            activeViewModel.attachModelContextIfNeeded(modelContext)
            if !hasSeenModelSetupModal, case .notDownloaded = activeViewModel.gemmaService.downloadManager.state {
                hasSeenModelSetupModal = true
                isShowingModelSetupModal = true
            }
        }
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

    var currentHeroVisualState: OrbitoaAIOrbVisualState {
        if activeViewModel.voiceErrorMessage != nil { return .error }
        if activeViewModel.isListeningVoice { return .listening }
        if activeViewModel.isThinking { return .thinking }
        if case .downloading(let progress, _, _) = activeViewModel.gemmaService.downloadManager.state {
            return .downloading(progress: progress)
        }
        if activeViewModel.statusMessage != nil { return .completed }
        return .idle
    }

    var use24Hour: Bool {
        profiles.first?.use24HourClock ?? false
    }

    func setHistoryDrawer(open: Bool) {
        if reduceMotion {
            isShowingHistoryDrawer = open
        } else {
            withAnimation(.snappy(duration: 0.28)) {
                isShowingHistoryDrawer = open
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
                    .overlay(drawerShape.strokeBorder(Color.white.opacity(0.14), lineWidth: 1))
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

            VStack(spacing: 0) {
                if activeViewModel.hasUserConversation {
                    transcriptScrollView
                } else {
                    let hasDraft = !activeViewModel.draftText
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                        .isEmpty
                    AICompanionHeroStageView(
                        visualState: currentHeroVisualState,
                        isThinking: activeViewModel.isThinking,
                        isListeningVoice: activeViewModel.isListeningVoice,
                        hasDraftText: hasDraft,
                        isComposerFocused: isComposerFocused,
                        onSelectPrompt: { prompt in
                            activeViewModel.sendQuickPrompt(prompt, existingTasks: existingTasks)
                        }
                    )
                    .padding(.top, 56)
                }

                inputBarSection
            }
            .zIndex(0)

            if activeViewModel.hasUserConversation {
                topScrollScrim
                    .zIndex(1)
            }

            VStack(spacing: 0) {
                topBar
                    .padding(.horizontal, OrbitoaSpacing.md)
                    .padding(.top, OrbitoaSpacing.xs)

                modelStatusBanner
                statusBannerSection
            }
            .zIndex(2)
        }
    }

    var topScrollScrim: some View {
        LinearGradient(
            colors: [
                OrbitoaColor.canvas.opacity(0.72),
                OrbitoaColor.canvas.opacity(0.28),
                Color.clear
            ],
            startPoint: .top,
            endPoint: .bottom
        )
        .frame(height: 84)
        .ignoresSafeArea(edges: .top)
        .allowsHitTesting(false)
    }

    var warmNoirBackground: some View {
        ZStack {
            OrbitoaColor.canvas.ignoresSafeArea()

            RadialGradient(
                colors: [
                    OrbitoaColor.cosmicLatte.opacity(0.14),
                    OrbitoaColor.cosmicLatte.opacity(0.03),
                    Color.clear
                ],
                center: .top,
                startRadius: 20,
                endRadius: 440
            )
            .ignoresSafeArea()
        }
    }

    var topBar: some View {
        HStack {
            Button {
                setHistoryDrawer(open: !isShowingHistoryDrawer)
            } label: {
                VStack(alignment: .leading, spacing: 5) {
                    Capsule()
                        .fill(Color.white.opacity(0.92))
                        .frame(width: 16, height: 2)
                    Capsule()
                        .fill(Color.white.opacity(0.92))
                        .frame(width: 10, height: 2)
                }
                .frame(width: 44, height: 44)
                .contentShape(Circle())
                .orbitoaGlassCircle(isInteractive: true)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Chat history")
            .accessibilityHint("Opens past Orbitoa AI conversations")

            Spacer()

            if let onDismiss {
                Button {
                    activeViewModel.cancelVoiceCapture()
                    activeViewModel.gemmaService.cancelActiveRecording()
                    onDismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Color.white.opacity(0.9))
                        .frame(width: 44, height: 44)
                        .contentShape(Circle())
                        .orbitoaGlassCircle(isInteractive: true)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close Orbitoa AI")
            }
        }
    }

    var modelStatusBanner: some View {
        let downloadManager = activeViewModel.gemmaService.downloadManager
        return GemmaModelStatusBannerView(
            downloadState: downloadManager.state,
            ramWarningMessage: activeViewModel.gemmaService.ramWarningMessage,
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
            bannerPill(text: errorText, icon: errorIcon, tint: OrbitoaColor.destructive)
                .orbitoaAutoDismiss(id: "voice-\(errorText)", after: .seconds(4.5)) {
                    activeViewModel.voiceErrorMessage = nil
                }
        } else if let mediaError = activeViewModel.gemmaService.mediaErrorMessage {
            bannerPill(text: mediaError, icon: "exclamationmark.circle.fill", tint: OrbitoaColor.destructive)
                .orbitoaAutoDismiss(id: "media-\(mediaError)", after: .seconds(4.5)) {
                    activeViewModel.gemmaService.clearMediaError()
                }
        } else if let statusText = activeViewModel.statusMessage {
            bannerPill(text: statusText, icon: "checkmark.circle.fill", tint: OrbitoaColor.success)
                .orbitoaAutoDismiss(id: "status-\(statusText)", after: .seconds(3.5)) {
                    activeViewModel.statusMessage = nil
                }
        }
    }

    func bannerPill(text: String, icon: String, tint: Color) -> some View {
        HStack(spacing: OrbitoaSpacing.sm) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 30, height: 30)
                .background(
                    Circle().fill(reduceTransparency ? OrbitoaColor.oledElevated : tint.opacity(0.16))
                )
                .accessibilityHidden(true)

            Text(text)
                .font(OrbitoaTypography.cardSubtitle)
                .foregroundStyle(OrbitoaColor.primaryInk)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, OrbitoaSpacing.sm)
        .padding(.vertical, OrbitoaSpacing.xs)
        .orbitoaGlassSurface(cornerRadius: OrbitoaRadius.card, isInteractive: false)
        .overlay(
            RoundedRectangle(cornerRadius: OrbitoaRadius.card, style: .continuous)
                .strokeBorder(OrbitoaColor.hairlineBorder, lineWidth: 1)
        )
        .padding(.horizontal, OrbitoaSpacing.md)
        .padding(.top, OrbitoaSpacing.xs)
    }

    var transcriptScrollView: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: OrbitoaSpacing.md) {
                    ForEach(activeViewModel.conversationMessages) { message in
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
                            },
                            onDismissPlan: {
                                activeViewModel.dismissProposedPlan(in: message.id)
                            }
                        )
                        .id(message.id)
                    }
                }
                .padding(.horizontal, OrbitoaSpacing.md)
                .padding(.top, 64)
                .padding(.bottom, OrbitoaSpacing.md)
            }
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: activeViewModel.messages.count) {
                guard let lastID = activeViewModel.conversationMessages.last?.id else { return }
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
                if activeViewModel.isListeningVoice {
                    activeViewModel.stopVoiceCapture()
                }
                Task {
                    await activeViewModel.submitMultimodalTurn(
                        existingTasks: existingTasks,
                        in: modelContext
                    )
                }
            },
            onPickPhoto: { isShowingPhotoPicker = true },
            onCaptureCamera: cameraCaptureAction,
            onFocusChange: { focused in
                if reduceMotion {
                    isComposerFocused = focused
                } else {
                    withAnimation(.snappy(duration: 0.22)) {
                        isComposerFocused = focused
                    }
                }
            }
        )
        .padding(.horizontal, OrbitoaSpacing.md)
        .padding(.top, OrbitoaSpacing.xs)
        .padding(.bottom, OrbitoaSpacing.sm)
    }

    func handleToggleVoice() {
        if activeViewModel.gemmaService.audioRecorder.isRecording {
            activeViewModel.gemmaService.cancelActiveRecording()
        }
        if activeViewModel.isListeningVoice {
            activeViewModel.stopVoiceCapture()
        } else {
            activeViewModel.beginVoiceCapture()
        }
    }

    @ViewBuilder
    func attachMediaSheets<Content: View>(to content: Content) -> some View {
        let withSetupModal = content.sheet(isPresented: $isShowingModelSetupModal) {
            let downloadManager = activeViewModel.gemmaService.downloadManager
            ModelSetupModalView(
                downloadState: downloadManager.state,
                ramWarningMessage: activeViewModel.gemmaService.ramWarningMessage,
                onDownload: { downloadManager.startDownload() },
                onPause: { downloadManager.pauseDownload() },
                onResume: { downloadManager.resumeDownload() },
                onRetry: { downloadManager.retryDownload() },
                onDismiss: { isShowingModelSetupModal = false }
            )
            .presentationDetents([.medium, .large])
        }
        let withPhotoPicker = applyPhotoPicker(to: withSetupModal)
        #if canImport(UIKit)
        withPhotoPicker.sheet(isPresented: $isShowingCameraSheet) {
            GemmaCameraPickerSheet(
                onCapture: { data in
                    isShowingCameraSheet = false
                    Task { await activeViewModel.gemmaService.attachImage(rawData: data) }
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
                isPresented: $isShowingPhotoPicker,
                selection: $selectedPhotoItems,
                maxSelectionCount: GemmaCompanionService.maxAttachedImages,
                selectionBehavior: .ordered,
                matching: .images
            )
            .onChange(of: selectedPhotoItems) { _, newItems in
                guard !newItems.isEmpty else { return }
                selectedPhotoItems = []
                Task {
                    var loadedData: [Data] = []
                    loadedData.reserveCapacity(newItems.count)
                    for item in newItems {
                        if let data = try? await item.loadTransferable(type: Data.self) {
                            loadedData.append(data)
                        }
                    }
                    if !loadedData.isEmpty {
                        await activeViewModel.gemmaService.attachImages(loadedData)
                    }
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
        for: OrbitoaTask.self, SubTask.self, UserProfile.self, OrbitoaChatSession.self, configurations: config
    ) {
        return AICompanionView()
            .modelContainer(container)
            .preferredColorScheme(.dark)
    }
    return EmptyView()
}
