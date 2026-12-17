import Foundation
import Observation

/// Central navigation coordinator for tab selection, stack routes, modal sheets, and deep links.
@Observable
@MainActor
public final class AppRouter {
    public var selectedTab: AppTab
    public var navigationPath: [AppRoute]
    public var activeSheet: AppSheet?
    public var isShowingOnboarding: Bool

    public init(
        selectedTab: AppTab = .today,
        navigationPath: [AppRoute] = [],
        activeSheet: AppSheet? = nil,
        isShowingOnboarding: Bool = false
    ) {
        self.selectedTab = selectedTab
        self.navigationPath = navigationPath
        self.activeSheet = activeSheet
        self.isShowingOnboarding = isShowingOnboarding
    }

    public func push(_ route: AppRoute) {
        navigationPath.append(route)
    }

    public func pop() {
        guard !navigationPath.isEmpty else { return }
        navigationPath.removeLast()
    }

    public func popToRoot() {
        navigationPath.removeAll()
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
            popToRoot()
            dismissSheet()
        case .aiCompanion:
            present(.aiCompanion)
        case .task(let taskID):
            selectedTab = .today
            navigationPath = [.taskDetail(taskID)]
            dismissSheet()
        case .route(let route):
            push(route)
            dismissSheet()
        }
        return true
    }
}
