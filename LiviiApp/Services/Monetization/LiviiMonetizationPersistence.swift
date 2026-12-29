import Foundation

/// Offline-safe local persistence for Livii lifetime entitlements, 7-day trial dates, and review state.
public final class LiviiEntitlementStore: @unchecked Sendable {
    private enum StorageKey {
        static let entitlementSnapshot = "livii.monetization.entitlementSnapshot.v1"
        static let freeAITurnsUsed = "livii.monetization.freeAITurnsUsed.v1"
        static let trialStartedAt = "livii.monetization.trialStartedAt.v1"
        static let hasShownTrialExpiredPaywall = "livii.monetization.hasShownTrialExpiredPaywall.v1"
        static let hasRequestedFirstPlanReview = "livii.monetization.hasRequestedFirstPlanReview.v1"
    }

    private let defaultsProvider: @Sendable () -> UserDefaults

    public init(sharedDefaults: LiviiSharedDefaults = LiviiSharedDefaults()) {
        self.defaultsProvider = { sharedDefaults.resolveDefaults() }
    }

    public init(userDefaults: UserDefaults) {
        nonisolated(unsafe) let box = userDefaults
        self.defaultsProvider = { box }
    }

    public func loadEntitlement() -> LiviiEntitlementSnapshot {
        let defaults = defaultsProvider()
        guard let data = defaults.data(forKey: StorageKey.entitlementSnapshot) else {
            return .free
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (try? decoder.decode(LiviiEntitlementSnapshot.self, from: data)) ?? .free
    }

    public func saveEntitlement(_ snapshot: LiviiEntitlementSnapshot) {
        let defaults = defaultsProvider()
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(snapshot) else { return }
        defaults.set(data, forKey: StorageKey.entitlementSnapshot)
    }

    public func loadFreeAITurnsUsed() -> Int {
        max(0, defaultsProvider().integer(forKey: StorageKey.freeAITurnsUsed))
    }

    public func saveFreeAITurnsUsed(_ count: Int) {
        defaultsProvider().set(max(0, count), forKey: StorageKey.freeAITurnsUsed)
    }

    public func loadTrialStartedAt() -> Date? {
        let defaults = defaultsProvider()
        guard let raw = defaults.object(forKey: StorageKey.trialStartedAt) as? Double else {
            return nil
        }
        return Date(timeIntervalSince1970: raw)
    }

    public func saveTrialStartedAt(_ date: Date) {
        defaultsProvider().set(date.timeIntervalSince1970, forKey: StorageKey.trialStartedAt)
    }

    public func loadHasShownTrialExpiredPaywall() -> Bool {
        defaultsProvider().bool(forKey: StorageKey.hasShownTrialExpiredPaywall)
    }

    public func saveHasShownTrialExpiredPaywall(_ shown: Bool) {
        defaultsProvider().set(shown, forKey: StorageKey.hasShownTrialExpiredPaywall)
    }

    public func loadHasRequestedFirstPlanReview() -> Bool {
        defaultsProvider().bool(forKey: StorageKey.hasRequestedFirstPlanReview)
    }

    public func saveHasRequestedFirstPlanReview(_ requested: Bool) {
        defaultsProvider().set(requested, forKey: StorageKey.hasRequestedFirstPlanReview)
    }

    public func resetAll() {
        let defaults = defaultsProvider()
        defaults.removeObject(forKey: StorageKey.entitlementSnapshot)
        defaults.removeObject(forKey: StorageKey.freeAITurnsUsed)
        defaults.removeObject(forKey: StorageKey.trialStartedAt)
        defaults.removeObject(forKey: StorageKey.hasShownTrialExpiredPaywall)
        defaults.removeObject(forKey: StorageKey.hasRequestedFirstPlanReview)
    }
}
