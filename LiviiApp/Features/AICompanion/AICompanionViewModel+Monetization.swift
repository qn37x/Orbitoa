import Foundation

public extension AICompanionViewModel {
    /// Checks whether the user can start another real Livii turn, presenting the paywall once 4 free turns are used.
    func allowsRealTurnOrPresentPaywall() -> Bool {
        guard let storeManager else { return true }
        if storeManager.canStartRealTurn() {
            return true
        }
        isShowingPaywall = true
        LiviiHaptics.lightImpact()
        return false
    }

    /// Records a completed real turn with Livii toward the 4-turn offline Aha Moment limit.
    func recordCompletedTurnIfNeeded() {
        storeManager?.recordCompletedRealTurn()
    }

    /// Triggers the one-time App Store review prompt after the first successful action plan completion.
    func recordSuccessfulActionPlanIfNeeded() {
        _ = reviewPromptManager?.recordCompletedActionPlan()
    }
}
