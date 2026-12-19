import Foundation
import Observation

/// Central navigation coordinator for tab selection, per-tab stack routes, modal sheets, and deep links.
@Observable
@MainActor
public final class AppRouter {
    public var selectedTab: AppTab
    public var isAICompanionSelected: Bool = false
    public var activeSheet: AppSheet?
    public var isShowingOnboarding: Bool

    private var tabNavigationPaths: [AppTab: [AppRoute]]

    /// Active navigation stack path for the currently selected tab.
    public var navigationPath: [AppRoute] {
        get { tabNavigationPaths[selectedTab] ?? [] }
        set { tabNavigationPaths[selectedTab] = newValue }
    }

    public init(
        selectedTab: AppTab = .today,
        navigationPath: [AppRoute] = [],
        activeSheet: AppSheet? = nil,
        isShowingOnboarding: Bool = false
    ) {
        self.selectedTab = selectedTab
        self.tabNavigationPaths = navigationPath.isEmpty ? [:] : [selectedTab: navigationPath]
        self.activeSheet = activeSheet
        self.isShowingOnboarding = isShowingOnboarding
    }

    public func navigationPath(for tab: AppTab) -> [AppRoute] {
        tabNavigationPaths[tab] ?? []
    }

    public func setNavigationPath(_ path: [AppRoute], for tab: AppTab) {
        tabNavigationPaths[tab] = path
    }

    public func push(_ route: AppRoute, in tab: AppTab? = nil) {
        let targetTab = tab ?? selectedTab
        var path = tabNavigationPaths[targetTab] ?? []
        path.append(route)
        tabNavigationPaths[targetTab] = path
    }

    public func pop(in tab: AppTab? = nil) {
        let targetTab = tab ?? selectedTab
        guard var path = tabNavigationPaths[targetTab], !path.isEmpty else { return }
        path.removeLast()
        tabNavigationPaths[targetTab] = path
    }

    public func popToRoot(in tab: AppTab? = nil) {
        let targetTab = tab ?? selectedTab
        tabNavigationPaths[targetTab] = []
    }

    public func popAllToRoot() {
        tabNavigationPaths.removeAll()
    }

    public func present(_ sheet: AppSheet) {
        activeSheet = sheet
    }

    public func dismissSheet() {
        activeSheet = nil
    }

    /// Routes an incoming `orbitoa://` deep link URL, returning `true` if handled.
    @discardableResult
    public func handleDeepLink(_ url: URL) -> Bool {
        guard let deepLink = OrbitoaDeepLink.parse(url) else {
            return false
        }

        switch deepLink {
        case .tab(let tab):
            selectedTab = tab
            popToRoot(in: tab)
            dismissSheet()
        case .aiCompanion:
            present(.aiCompanion)
        case .task(let taskID):
            selectedTab = .today
            setNavigationPath([.taskDetail(taskID)], for: .today)
            dismissSheet()
        case .route(let route):
            push(route)
            dismissSheet()
        }
        return true
    }
}
