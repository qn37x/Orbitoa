import Foundation
import StoreKit
#if canImport(UIKit)
import UIKit
#endif

/// Abstraction over StoreKit review presentation for deterministic unit testing.
@MainActor
public protocol LiviiReviewRequester: Sendable {
    func requestReview()
}

/// Production StoreKit review presenter invoking Apple's native in-app review sheet.
@MainActor
public final class LiveReviewRequester: LiviiReviewRequester {
    public init() {}

    public func requestReview() {
        #if canImport(UIKit)
        let activeScene = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive }
            ?? UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        guard let scene = activeScene else { return }
        AppStore.requestReview(in: scene)
        #endif
    }
}

/// Triggers the native App Store review prompt strictly once after the first completed action plan.
@MainActor
public final class LiviiReviewPromptManager {
    public private(set) var hasRequestedFirstPlanReview: Bool
    private let persistence: LiviiEntitlementStore
    private let requester: any LiviiReviewRequester

    public init(
        persistence: LiviiEntitlementStore? = nil,
        requester: (any LiviiReviewRequester)? = nil
    ) {
        let resolvedPersistence = persistence ?? LiviiEntitlementStore()
        self.persistence = resolvedPersistence
        self.requester = requester ?? LiveReviewRequester()
        self.hasRequestedFirstPlanReview = resolvedPersistence.loadHasRequestedFirstPlanReview()
    }

    /// Marks the first completed action plan and triggers a one-time review prompt.
    @discardableResult
    public func recordCompletedActionPlan() -> Bool {
        guard !hasRequestedFirstPlanReview else { return false }
        hasRequestedFirstPlanReview = true
        persistence.saveHasRequestedFirstPlanReview(true)
        requester.requestReview()
        return true
    }
}
