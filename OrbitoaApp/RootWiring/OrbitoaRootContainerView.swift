import SwiftData
import SwiftUI

private enum RootModalDestination: Identifiable {
    case appSheet(AppSheet)
    case widgetGuide
    case learnHub

    var id: String {
        switch self {
        case .appSheet(let sheet):
            return "sheet-\(sheet.id)"
        case .widgetGuide:
            return "widgetGuide"
        case .learnHub:
            return "learnHub"
        }
    }
}

/// Root container connecting `YolloaRootCoordinator`, `YolloaTabShellView`, routes, sheets, and onboarding.
public struct YolloaRootContainerView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var profiles: [UserProfile]
    @Query(sort: \YolloaTask.sortOrder) private var tasks: [YolloaTask]

    @State private var fallbackCoordinator: YolloaRootCoordinator?
    private let injectedCoordinator: YolloaRootCoordinator?

    public init(coordinator: YolloaRootCoordinator? = nil) {
        self.injectedCoordinator = coordinator
        _fallbackCoordinator = State(
            initialValue: coordinator == nil ? YolloaRootCoordinator() : nil
        )
    }

    private var activeCoordinator: YolloaRootCoordinator {
        if let injectedCoordinator {
            return injectedCoordinator
        }
        if let fallbackCoordinator {
            return fallbackCoordinator
        }
        return YolloaRootCoordinator()
    }

    private var activeProfile: UserProfile? {
        profiles.first
    }

    public var body: some View {
        let coordinator = activeCoordinator
        @Bindable var bindableRouter = coordinator.router

        NavigationStack(path: $bindableRouter.navigationPath) {
            tabShell(using: coordinator)
                .navigationDestination(for: AppRoute.self) { route in
                    YolloaRouteDestinationView(route: route, coordinator: coordinator)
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
        .task {
            coordinator.bootstrapIfNeeded(in: modelContext)
        }
    }
}

private extension YolloaRootContainerView {
    func unifiedModalBinding(for coordinator: YolloaRootCoordinator) -> Binding<RootModalDestination?> {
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
                if coordinator.isShowingLearnHub {
                    return .learnHub
                }
                return nil
            },
            set: { newValue in
                switch newValue {
                case .none:
                    coordinator.router.dismissSheet()
                    coordinator.isShowingWidgetGuide = false
                    coordinator.isShowingLearnHub = false
                case .appSheet(let sheet):
                    coordinator.presentSheet(sheet)
                case .widgetGuide:
                    coordinator.openWidgetGuide()
                case .learnHub:
                    coordinator.openLearnHub()
                }
            }
        )
    }

    @ViewBuilder
    func modalContent(
        for destination: RootModalDestination,
        coordinator: YolloaRootCoordinator
    ) -> some View {
        switch destination {
        case .appSheet(let sheet):
            YolloaSheetDestinationView(sheet: sheet, coordinator: coordinator)
        case .widgetGuide:
            widgetGuideSheet(for: coordinator)
        case .learnHub:
            learnHubSheet(for: coordinator)
        }
    }

    func tabShell(using coordinator: YolloaRootCoordinator) -> some View {
        YolloaTabShellView(
            router: coordinator.router,
            showProBanner: coordinator.shouldShowProBanner(for: activeProfile),
            onTapPro: {
                coordinator.presentSheet(.paywall)
            },
            onTapAICompanion: {
                coordinator.presentSheet(.aiCompanion)
            },
            todo: {
                TodoInboxView(
                    onAddTask: {
                        coordinator.openTaskComposer()
                    },
                    onSelectTask: { _ in },
                    onStartFocus: { task in
                        coordinator.startFocus(for: task)
                    }
                )
            },
            today: {
                TodayPlannerView(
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
                        coordinator.router.push(.appSettings)
                    }
                )
            },
            focus: {
                FocusTimerView(
                    initialTask: coordinator.focusedTask,
                    onSessionCompleted: { _ in
                        coordinator.syncWidgetTasks(from: tasks)
                    }
                )
            },
            progress: {
                ProgressHubView(
                    onOpenSettings: {
                        coordinator.router.push(.appSettings)
                    },
                    onOpenPaywall: {
                        coordinator.presentSheet(.paywall)
                    },
                    onOpenLesson: { lessonID in
                        coordinator.router.push(.lessonDetail(lessonID))
                    }
                )
            }
        )
    }

    func widgetGuideSheet(for coordinator: YolloaRootCoordinator) -> some View {
        NavigationStack {
            WidgetGalleryGuideView(
                sharedDefaults: coordinator.sharedDefaults,
                liveActivityManager: coordinator.liveActivityManager
            ) {
                coordinator.isShowingWidgetGuide = false
            }
        }
    }

    func learnHubSheet(for coordinator: YolloaRootCoordinator) -> some View {
        NavigationStack {
            LearnHubView()
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Close") {
                            coordinator.isShowingLearnHub = false
                        }
                        .frame(minWidth: 44, minHeight: 44)
                        .accessibilityLabel("Close Learn Hub")
                    }
                }
        }
    }

    func onboardingCover(for coordinator: YolloaRootCoordinator) -> some View {
        OnboardingFlowView(
            profile: activeProfile ?? UserProfile(hasCompletedOnboarding: false)
        ) {
            coordinator.router.isShowingOnboarding = false
        }
        .id(activeProfile?.id)
    }
}
