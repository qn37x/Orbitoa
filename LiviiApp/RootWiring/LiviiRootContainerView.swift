import SwiftData
import SwiftUI

private enum RootModalDestination: Identifiable {
    case appSheet(AppSheet)
    case widgetGuide
    case paywall

    var id: String {
        switch self {
        case .appSheet(let sheet):
            return "sheet-\(sheet.id)"
        case .widgetGuide:
            return "widgetGuide"
        case .paywall:
            return "paywall"
        }
    }
}

/// Root container connecting `LiviiRootCoordinator`, `LiviiTabShellView`, per-tab stacks, sheets, and onboarding.
public struct LiviiRootContainerView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Namespace private var voiceBarNamespace
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @Query private var profiles: [UserProfile]

    @State private var fallbackCoordinator: LiviiRootCoordinator?
    @State private var dismissedInMemoryBanner = false
    @State private var isHoldingVoiceOrb = false
    private let injectedCoordinator: LiviiRootCoordinator?
    private let isUsingInMemoryFallback: Bool

    public init(
        coordinator: LiviiRootCoordinator? = nil,
        isUsingInMemoryFallback: Bool = false
    ) {
        self.injectedCoordinator = coordinator
        self.isUsingInMemoryFallback = isUsingInMemoryFallback
        _fallbackCoordinator = State(
            initialValue: coordinator == nil ? LiviiRootCoordinator() : nil
        )
    }

    private var activeCoordinator: LiviiRootCoordinator {
        if let injectedCoordinator {
            return injectedCoordinator
        }
        if let fallbackCoordinator {
            return fallbackCoordinator
        }
        return LiviiRootCoordinator()
    }

    private var activeProfile: UserProfile? {
        profiles.first
    }

    public var body: some View {
        let coordinator = activeCoordinator
        @Bindable var bindableRouter = coordinator.router

        ZStack(alignment: .bottom) {
            tabShell(using: coordinator)

            if coordinator.isVoiceActionBarPresented {
                Color.black.opacity(0.32)
                    .ignoresSafeArea()
                    .onTapGesture {
                        dismissVoiceBar(for: coordinator)
                    }
                    .transition(.opacity)
            }

            if coordinator.isVoiceActionBarPresented
                || (!coordinator.router.isShowingOnboarding
                    && coordinator.router.activeSheet == nil
                    && !coordinator.router.isAICompanionSelected) {
                voiceBarMorphLayer(for: coordinator)
            }
        }
        .animation(
            reduceMotion ? nil : .spring(duration: 0.42, bounce: 0.16),
            value: coordinator.isVoiceActionBarPresented
        )
        .safeAreaInset(edge: .top, spacing: 0) {
                VStack(spacing: 0) {
                                    if isUsingInMemoryFallback && !dismissedInMemoryBanner {
                inMemoryStorageWarningBanner
            }
                    if let bootstrapError = coordinator.bootstrapErrorMessage {
                        bootstrapErrorBanner(message: bootstrapError, coordinator: coordinator)
                    }
                }
        }
        .sheet(item: unifiedModalBinding(for: coordinator)) { destination in
            modalContent(for: destination, coordinator: coordinator)
        }
        .fullScreenCover(isPresented: $bindableRouter.isShowingOnboarding) {
            onboardingCover(for: coordinator)
        }
        .preferredColorScheme(coordinator.preferredColorScheme(for: activeProfile))
        .onOpenURL { url in
            coordinator.handleIncomingURL(url)
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                coordinator.reconcileWidgetMutations(in: modelContext)
                coordinator.evaluateTrialPaywallIfNeeded()
            }
        }
        .onChange(of: activeProfile?.hapticsEnabled) { _, _ in
            LiviiHaptics.sync(with: activeProfile)
        }
        .task {
            coordinator.bootstrapIfNeeded(in: modelContext)
            coordinator.storeManager.start()
            coordinator.evaluateTrialPaywallIfNeeded()
            LiviiHaptics.sync(with: activeProfile)
        }
    }
}

private extension LiviiRootContainerView {
    var inMemoryStorageWarningBanner: some View {
        HStack(spacing: LiviiSpacing.sm) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(LiviiColor.priorityMediumInk)
            Text("Temporary storage mode: local database couldn't be opened; changes won't be saved after closing.")
                .font(LiviiTypography.caption)
                .foregroundStyle(LiviiColor.primaryInk)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: LiviiSpacing.xs)
            Button {
                dismissedInMemoryBanner = true
            } label: {
                Image(systemName: "xmark")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(LiviiColor.secondaryInk)
            }
            .accessibilityLabel("Dismiss storage warning")
        }
        .padding(.horizontal, LiviiSpacing.md)
        .padding(.vertical, LiviiSpacing.sm)
        .background(LiviiColor.elevatedSurface)
    }
    func bootstrapErrorBanner(message: String, coordinator: LiviiRootCoordinator) -> some View {
        HStack(spacing: LiviiSpacing.sm) {
            Image(systemName: "exclamationmark.octagon.fill")
                .foregroundStyle(LiviiColor.destructive)
            Text("Couldn't load your workspace: \(message)")
                .font(LiviiTypography.caption)
                .foregroundStyle(LiviiColor.primaryInk)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: LiviiSpacing.xs)
            Button("Retry") {
                coordinator.bootstrapIfNeeded(in: modelContext)
            }
            .font(LiviiTypography.caption.weight(.semibold))
            .foregroundStyle(LiviiColor.destructive)
            .accessibilityLabel("Retry loading workspace")
        }
        .padding(.horizontal, LiviiSpacing.md)
        .padding(.vertical, LiviiSpacing.sm)
        .background(LiviiColor.priorityHighSurface)
    }

    func unifiedModalBinding(for coordinator: LiviiRootCoordinator) -> Binding<RootModalDestination?> {
        Binding(
            get: {
                guard !coordinator.router.isShowingOnboarding else {
                    return nil
                }
                if let activeSheet = coordinator.router.activeSheet {
                    return .appSheet(activeSheet)
                }
                if coordinator.isShowingWidgetGuide {
                    return .widgetGuide
                }
                if coordinator.isShowingPaywall {
                    return .paywall
                }
                return nil
            },
            set: { newValue in
                switch newValue {
                case .none:
                    coordinator.router.dismissSheet()
                    coordinator.isShowingWidgetGuide = false
                    coordinator.isShowingPaywall = false
                case .appSheet(let sheet):
                    coordinator.presentSheet(sheet)
                case .widgetGuide:
                    coordinator.openWidgetGuide()
                case .paywall:
                    coordinator.isShowingPaywall = true
                }
            }
        )
    }

    @ViewBuilder
    func modalContent(
        for destination: RootModalDestination,
        coordinator: LiviiRootCoordinator
    ) -> some View {
        switch destination {
        case .appSheet(let sheet):
            LiviiSheetDestinationView(sheet: sheet, coordinator: coordinator)
        case .widgetGuide:
            widgetGuideSheet(for: coordinator)
        case .paywall:
            LiviiPaywallView(storeManager: coordinator.storeManager) {
                coordinator.isShowingPaywall = false
            }
        }
    }

    func pathBinding(for tab: AppTab, router: AppRouter) -> Binding<[AppRoute]> {
        Binding(
            get: { router.navigationPath(for: tab) },
            set: { router.setNavigationPath($0, for: tab) }
        )
    }

    func tabNavigationStack<Content: View>(
        for tab: AppTab,
        coordinator: LiviiRootCoordinator,
        @ViewBuilder content: () -> Content
    ) -> some View {
        NavigationStack(path: pathBinding(for: tab, router: coordinator.router)) {
            content()
                .navigationDestination(for: AppRoute.self) { route in
                    LiviiRouteDestinationView(route: route, coordinator: coordinator)
                }
        }
    }

    func tabShell(using coordinator: LiviiRootCoordinator) -> some View {
        LiviiTabShellView(
            router: coordinator.router,
            isTabBarHidden: coordinator.isVoiceActionBarPresented,
            onTapAICompanion: {
                coordinator.router.isAICompanionSelected = true
            },
            todo: {
                tabNavigationStack(for: .todo, coordinator: coordinator) {
                    TodoInboxView(
                        viewModel: coordinator.todoViewModel,
                        onAddTask: {
                            coordinator.openTaskComposer()
                        },
                        onSelectTask: { _ in },
                        onStartFocus: { task in
                            coordinator.startFocus(for: task)
                        }
                    )
                }
            },
            today: {
                tabNavigationStack(for: .today, coordinator: coordinator) {
                    TodayPlannerView(
                        viewModel: coordinator.todayViewModel,
                        onAddTask: {
                            coordinator.openTaskComposer()
                        },
                        onSelectTask: { task in
                            coordinator.openTaskDetail(for: task)
                        },
                        onStartFocus: { task in
                            coordinator.startFocus(for: task)
                        },
                        onOpenSettings: {
                            coordinator.router.push(.appSettings, in: .today)
                        },
                        onExploreRoutines: {
                            coordinator.router.push(.routinesLibrary, in: .today)
                        },
                        onLogMood: {
                            coordinator.presentSheet(.moodCheckIn)
                        }
                    )
                }
            },
            focus: {
                tabNavigationStack(for: .focus, coordinator: coordinator) {
                    FocusTimerView(
                        viewModel: coordinator.focusViewModel,
                        initialTask: coordinator.focusedTask,
                        onSessionCompleted: { _ in
                            coordinator.syncWidgetTasks(in: modelContext)
                        }
                    )
                }
            },
            progress: {
                tabNavigationStack(for: .progress, coordinator: coordinator) {
                    ProgressHubView(
                        onOpenSettings: {
                            coordinator.router.push(.appSettings, in: .progress)
                        }
                    )
                }
            },
            aiCompanion: {
                AICompanionView(viewModel: coordinator.aiCompanionViewModel)
            }
        )
    }

    func widgetGuideSheet(for coordinator: LiviiRootCoordinator) -> some View {
        NavigationStack {
            WidgetGalleryGuideView(
                sharedDefaults: coordinator.sharedDefaults,
                liveActivityManager: coordinator.liveActivityManager
            ) {
                coordinator.isShowingWidgetGuide = false
            }
        }
    }

    func presentVoiceBar(for coordinator: LiviiRootCoordinator) {
        if reduceMotion {
            coordinator.presentVoiceActionBar()
        } else {
            withAnimation(.spring(duration: 0.42, bounce: 0.16)) {
                coordinator.presentVoiceActionBar()
            }
        }
    }

    func dismissVoiceBar(for coordinator: LiviiRootCoordinator) {
        if reduceMotion {
            coordinator.dismissVoiceActionBar()
        } else {
            withAnimation(.spring(duration: 0.36, bounce: 0.12)) {
                coordinator.dismissVoiceActionBar()
            }
        }
    }

    func voiceBarMorphLayer(for coordinator: LiviiRootCoordinator) -> some View {
        GlassEffectContainer(spacing: 12) {
            ZStack(alignment: .bottomTrailing) {
                if coordinator.isVoiceActionBarPresented {
                    LiviiVoiceActionBarView(
                        controller: coordinator.quickVoiceController,
                        morphNamespace: voiceBarNamespace,
                        morphID: "livii-voice-bar",
                        onOpenInChat: { coordinator.openVoiceExchangeInChat(in: modelContext) },
                        onSubmitToNewChat: { coordinator.submitQuickVoiceIntoNewChat(in: modelContext) },
                        onDismiss: {
                            isHoldingVoiceOrb = false
                            dismissVoiceBar(for: coordinator)
                        }
                    )
                    .padding(.bottom, 12)
                }

                if !coordinator.isVoiceActionBarPresented || isHoldingVoiceOrb {
                    voiceOrbLongPressOverlay(for: coordinator)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .bottomTrailing)
        .ignoresSafeArea(.container, edges: .bottom)
    }

    func voiceOrbLongPressOverlay(for coordinator: LiviiRootCoordinator) -> some View {
        let holdAndRelease = LongPressGesture(minimumDuration: 0.35)
            .sequenced(before: DragGesture(minimumDistance: 0))
            .onChanged { value in
                if case .second(true, _) = value, !isHoldingVoiceOrb {
                    isHoldingVoiceOrb = true
                    presentVoiceBar(for: coordinator)
                }
            }
            .onEnded { value in
                let wasHolding = isHoldingVoiceOrb
                isHoldingVoiceOrb = false
                if case .second(true, _) = value, wasHolding {
                    let captured = coordinator.quickVoiceController.transcript
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                    if !captured.isEmpty {
                        coordinator.submitQuickVoiceIntoNewChat(in: modelContext)
                    }
                }
            }
        let pressOrTap = holdAndRelease.exclusively(before: TapGesture().onEnded {
            coordinator.router.isAICompanionSelected = true
        })
        return HStack {
            Spacer()
            Color.clear
                .frame(width: 64, height: 64)
                .contentShape(Circle())
                .glassEffectID("livii-voice-bar", in: voiceBarNamespace)
                .glassEffectTransition(reduceMotion ? .identity : .matchedGeometry)
                .highPriorityGesture(pressOrTap)
                .accessibilityLabel("Livii AI")
                .accessibilityHint("Tap to open chat, or press and hold to dictate a new AI chat")
                .accessibilityAction(named: "Quick Voice Command") {
                    presentVoiceBar(for: coordinator)
                }
                .padding(.trailing, 18)
                .padding(.bottom, 18)
        }
        .frame(maxWidth: .infinity, alignment: .bottomTrailing)
    }

    func onboardingCover(for coordinator: LiviiRootCoordinator) -> some View {
        OnboardingFlowView(
            profile: activeProfile ?? UserProfile(hasCompletedOnboarding: false)
        ) {
            coordinator.completeOnboardingFlow()
        }
        .id(activeProfile?.id)
    }
}
