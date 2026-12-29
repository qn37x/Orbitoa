import Foundation

public extension AICompanionViewModel {
    /// Checks whether the user is in the 7-day unlimited trial or owns Lifetime; otherwise presents the paywall.
    func allowsRealTurnOrPresentPaywall() -> Bool {
        guard let storeManager else { return true }
        if storeManager.canStartRealTurn() {
            return true
        }
        isShowingPaywall = true
        LiviiHaptics.lightImpact()
        return false
    }

    /// Records a completed real turn with Livii and ensures the 7-day trial clock is active.
    func recordCompletedTurnIfNeeded() {
        storeManager?.recordCompletedRealTurn()
    }

    /// Triggers the one-time App Store review prompt after the first successful action plan completion.
    func recordSuccessfulActionPlanIfNeeded() {
        _ = reviewPromptManager?.recordCompletedActionPlan()
    }
}
