import SwiftData
import SwiftUI

private enum RootModalDestination: Identifiable {
    case appSheet(AppSheet)
    case widgetGuide

    var id: String {
        switch self {
        case .appSheet(let sheet):
            return "sheet-\(sheet.id)"
        case .widgetGuide:
            return "widgetGuide"
        }
    }
}

/// Root container connecting `NebliiRootCoordinator`, `NebliiTabShellView`, per-tab stacks, sheets, and onboarding.
public struct NebliiRootContainerView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Namespace private var voiceBarNamespace
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @Query private var profiles: [UserProfile]

    @State private var fallbackCoordinator: NebliiRootCoordinator?
    @State private var dismissedInMemoryBanner = false
    private let injectedCoordinator: NebliiRootCoordinator?
    private let isUsingInMemoryFallback: Bool

    public init(
        coordinator: NebliiRootCoordinator? = nil,
        isUsingInMemoryFallback: Bool = false
    ) {
        self.injectedCoordinator = coordinator
        self.isUsingInMemoryFallback = isUsingInMemoryFallback
        _fallbackCoordinator = State(
            initialValue: coordinator == nil ? NebliiRootCoordinator() : nil
        )
    }

    private var activeCoordinator: NebliiRootCoordinator {
        if let injectedCoordinator {
            return injectedCoordinator
        }
        if let fallbackCoordinator {
            return fallbackCoordinator
        }
        return NebliiRootCoordinator()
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
                    && coordinator.router.activeSheet == nil) {
                voiceBarMorphLayer(for: coordinator)
            }
        }
        .animation(
            reduceMotion ? nil : .spring(duration: 0.42, bounce: 0.16),
            value: coordinator.isVoiceActionBarPresented
        )
            .safeAreaInset(edge: .top, spacing: 0) {
                if isUsingInMemoryFallback && !dismissedInMemoryBanner {
                    inMemoryStorageWarningBanner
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
                }
            }
            .onChange(of: activeProfile?.hapticsEnabled) { _, _ in
                NebliiHaptics.sync(with: activeProfile)
            }
            .task {
                coordinator.bootstrapIfNeeded(in: modelContext)
                NebliiHaptics.sync(with: activeProfile)
            }
    }
}

private extension NebliiRootContainerView {
    var inMemoryStorageWarningBanner: some View {
        HStack(spacing: NebliiSpacing.sm) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(NebliiColor.priorityMediumInk)
            Text("Temporary storage mode: local database couldn't be opened; changes won't be saved after closing.")
                .font(NebliiTypography.caption)
                .foregroundStyle(NebliiColor.primaryInk)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: NebliiSpacing.xs)
            Button {
                dismissedInMemoryBanner = true
            } label: {
                Image(systemName: "xmark")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(NebliiColor.secondaryInk)
            }
            .accessibilityLabel("Dismiss storage warning")
        }
        .padding(.horizontal, NebliiSpacing.md)
        .padding(.vertical, NebliiSpacing.sm)
        .background(NebliiColor.elevatedSurface)
    }

    func unifiedModalBinding(for coordinator: NebliiRootCoordinator) -> Binding<RootModalDestination?> {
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
                return nil
            },
            set: { newValue in
                switch newValue {
                case .none:
                    coordinator.router.dismissSheet()
                    coordinator.isShowingWidgetGuide = false
                case .appSheet(let sheet):
                    coordinator.presentSheet(sheet)
                case .widgetGuide:
                    coordinator.openWidgetGuide()
                }
            }
        )
    }

    @ViewBuilder
    func modalContent(
        for destination: RootModalDestination,
        coordinator: NebliiRootCoordinator
    ) -> some View {
        switch destination {
        case .appSheet(let sheet):
            NebliiSheetDestinationView(sheet: sheet, coordinator: coordinator)
        case .widgetGuide:
            widgetGuideSheet(for: coordinator)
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
        coordinator: NebliiRootCoordinator,
        @ViewBuilder content: () -> Content
    ) -> some View {
        NavigationStack(path: pathBinding(for: tab, router: coordinator.router)) {
            content()
                .navigationDestination(for: AppRoute.self) { route in
                    NebliiRouteDestinationView(route: route, coordinator: coordinator)
                }
        }
    }

    func tabShell(using coordinator: NebliiRootCoordinator) -> some View {
        NebliiTabShellView(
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

    func widgetGuideSheet(for coordinator: NebliiRootCoordinator) -> some View {
        NavigationStack {
            WidgetGalleryGuideView(
                sharedDefaults: coordinator.sharedDefaults,
                liveActivityManager: coordinator.liveActivityManager
            ) {
                coordinator.isShowingWidgetGuide = false
            }
        }
    }

    func presentVoiceBar(for coordinator: NebliiRootCoordinator) {
        if reduceMotion {
            coordinator.presentVoiceActionBar()
        } else {
            withAnimation(.spring(duration: 0.42, bounce: 0.16)) {
                coordinator.presentVoiceActionBar()
            }
        }
    }

    func dismissVoiceBar(for coordinator: NebliiRootCoordinator) {
        if reduceMotion {
            coordinator.dismissVoiceActionBar()
        } else {
            withAnimation(.spring(duration: 0.36, bounce: 0.12)) {
                coordinator.dismissVoiceActionBar()
            }
        }
    }

    func voiceBarMorphLayer(for coordinator: NebliiRootCoordinator) -> some View {
        GlassEffectContainer(spacing: 12) {
            if coordinator.isVoiceActionBarPresented {
                NebliiVoiceActionBarView(
                    controller: coordinator.quickVoiceController,
                    morphNamespace: voiceBarNamespace,
                    morphID: "neblii-voice-bar",
                    onOpenInChat: { coordinator.openVoiceExchangeInChat() },
                    onDismiss: { dismissVoiceBar(for: coordinator) }
                )
                .padding(.bottom, 12)
            } else {
                voiceOrbLongPressOverlay(for: coordinator)
            }
        }
        .frame(maxWidth: .infinity, alignment: .bottomTrailing)
        .ignoresSafeArea(.container, edges: .bottom)
    }

    func voiceOrbLongPressOverlay(for coordinator: NebliiRootCoordinator) -> some View {
        HStack {
            Spacer()
            Color.clear
                .frame(width: 62, height: 62)
                .contentShape(Circle())
                .glassEffect(.identity, in: .circle)
                .glassEffectID("neblii-voice-bar", in: voiceBarNamespace)
                .glassEffectTransition(reduceMotion ? .identity : .matchedGeometry)
                .onTapGesture {
                    coordinator.router.isAICompanionSelected = true
                }
                .onLongPressGesture(minimumDuration: 0.35) {
                    presentVoiceBar(for: coordinator)
                }
                .accessibilityLabel("Neblii AI")
                .accessibilityHint("Tap to open chat, or press and hold for quick voice commands")
                .accessibilityAction(named: "Quick Voice Command") {
                    presentVoiceBar(for: coordinator)
                }
                .padding(.trailing, 20)
                .padding(.bottom, 18)
        }
        .frame(maxWidth: .infinity, alignment: .bottomTrailing)
    }

    func onboardingCover(for coordinator: NebliiRootCoordinator) -> some View {
        OnboardingFlowView(
            profile: activeProfile ?? UserProfile(hasCompletedOnboarding: false)
        ) {
            coordinator.router.isShowingOnboarding = false
        }
        .id(activeProfile?.id)
    }
}
