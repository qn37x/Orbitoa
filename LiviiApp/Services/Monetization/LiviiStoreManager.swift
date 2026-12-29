import Foundation
import Observation

/// Observable StoreKit 2 manager governing lifetime unlocks, offline persistence, and Livii's 7-day unlimited trial.
@Observable
@MainActor
public final class LiviiStoreManager {
    public static let freeTurnLimit = 4
    public static let freeTrialDurationDays = 7
    public static let freeTrialDurationSeconds: TimeInterval = TimeInterval(freeTrialDurationDays * 24 * 60 * 60)

    public private(set) var products: [LiviiStoreProduct] = []
    public private(set) var hasLifetimeAccess: Bool
    public private(set) var purchasedProductIDs: Set<String>
    public private(set) var freeTurnsUsed: Int
    public private(set) var trialStartedAt: Date?
    public private(set) var hasShownTrialExpiredPaywall: Bool
    public private(set) var isLoadingProducts = false
    public private(set) var isPurchasing = false
    public private(set) var isRestoring = false
    public private(set) var isOffline = false
    public var activePhase: LiviiMonetizationPhase
    public var errorMessage: String?
    public var statusMessage: String?

    private let client: any LiviiStoreKitClient
    private let persistence: LiviiEntitlementStore
    private let nowProvider: @Sendable () -> Date
    @ObservationIgnored private let transactionObserverTaskBox = LiviiTaskBox<Void, Never>()
    private var hasStarted = false

    public var trialEndsAt: Date? {
        trialStartedAt?.addingTimeInterval(Self.freeTrialDurationSeconds)
    }

    public var isInFreeTrial: Bool {
        guard !hasLifetimeAccess, let endsAt = trialEndsAt else { return false }
        return nowProvider() < endsAt
    }

    public var hasTrialExpired: Bool {
        guard !hasLifetimeAccess, let endsAt = trialEndsAt else { return false }
        return nowProvider() >= endsAt
    }

    public var trialDaysRemaining: Int {
        guard !hasLifetimeAccess, let endsAt = trialEndsAt else { return 0 }
        let remaining = endsAt.timeIntervalSince(nowProvider())
        guard remaining > 0 else { return 0 }
        return min(Self.freeTrialDurationDays, max(1, Int(ceil(remaining / 86_400))))
    }

    public var hasFullAccess: Bool {
        hasLifetimeAccess || isInFreeTrial
    }

    public var isLimitedModeActive: Bool {
        !hasLifetimeAccess && hasTrialExpired
    }

    public var shouldAutoPresentExpiredPaywall: Bool {
        isLimitedModeActive && !hasShownTrialExpiredPaywall
    }

    public var remainingFreeTurns: Int {
        hasFullAccess ? Self.freeTurnLimit : 0
    }

    public var requiresPaywallForNextTurn: Bool {
        isLimitedModeActive
    }

    /// Ordered StoreKit 2 products active for the current launch pricing phase.
    public var activePaywallProducts: [LiviiStoreProduct] {
        activePhase.activeProductIDs.compactMap { targetID in
            products.first { $0.id == targetID }
        }
    }

    public init(
        client: (any LiviiStoreKitClient)? = nil,
        persistence: LiviiEntitlementStore? = nil,
        activePhase: LiviiMonetizationPhase = .launchWeek,
        nowProvider: @escaping @Sendable () -> Date = { Date() }
    ) {
        let resolvedPersistence = persistence ?? LiviiEntitlementStore()
        let cachedEntitlement = resolvedPersistence.loadEntitlement()

        self.client = client ?? LiveStoreKitClient()
        self.persistence = resolvedPersistence
        self.activePhase = activePhase
        self.nowProvider = nowProvider
        self.hasLifetimeAccess = cachedEntitlement.hasLifetimeAccess
        self.purchasedProductIDs = cachedEntitlement.purchasedProductIDs
        self.freeTurnsUsed = resolvedPersistence.loadFreeAITurnsUsed()
        self.trialStartedAt = resolvedPersistence.loadTrialStartedAt()
        self.hasShownTrialExpiredPaywall = resolvedPersistence.loadHasShownTrialExpiredPaywall()
    }

    /// Starts StoreKit 2 transaction observation, hydrates verified entitlements, and loads catalog prices.
    public func start() {
        guard !hasStarted else { return }
        hasStarted = true

        transactionObserverTaskBox.current = client.observeTransactionUpdates { [weak self] unlockedIDs in
            Task { @MainActor [weak self] in
                self?.applyVerifiedEntitlementIDs(unlockedIDs, allowRevocation: true)
            }
        }

        Task { [weak self] in
            guard let self else { return }
            await self.refreshEntitlements()
            await self.loadProducts()
        }
    }

    /// Starts the offline 7-day unlimited free trial clock once if not already recorded.
    public func startFreeTrialIfNeeded() {
        guard trialStartedAt == nil else { return }
        let started = nowProvider()
        trialStartedAt = started
        persistence.saveTrialStartedAt(started)
    }

    /// Records that the automatic post-trial paywall was presented so users can continue in limited mode.
    public func markTrialExpiredPaywallShown() {
        guard !hasShownTrialExpiredPaywall else { return }
        hasShownTrialExpiredPaywall = true
        persistence.saveHasShownTrialExpiredPaywall(true)
    }

    /// Loads localized product metadata and StoreKit `displayPrice` values without hardcoding amounts.
    public func loadProducts() async {
        guard !isLoadingProducts else { return }
        isLoadingProducts = true
        defer { isLoadingProducts = false }

        do {
            let loaded = try await client.fetchProducts(for: LiviiProductID.allCases)
            products = loaded
            isOffline = false
            if loaded.isEmpty {
                errorMessage = "Store options are currently unavailable. Please try again later."
            } else {
                errorMessage = nil
            }
        } catch {
            isOffline = true
            if products.isEmpty {
                errorMessage = "Connect to the internet to load App Store pricing."
            }
        }
    }

    /// Re-verifies locally cached StoreKit 2 entitlements without clearing offline-unlocked access on empty state.
    public func refreshEntitlements() async {
        let unlockedIDs = await client.currentVerifiedEntitlementIDs()
        if !unlockedIDs.isEmpty {
            applyVerifiedEntitlementIDs(unlockedIDs, allowRevocation: false)
        }
    }

    /// Purchases a non-consumable lifetime option and persists verified entitlement immediately for offline use.
    @discardableResult
    public func purchase(_ productID: LiviiProductID) async -> LiviiPurchaseOutcome {
        guard !isPurchasing else { return .pending }
        isPurchasing = true
        errorMessage = nil
        statusMessage = nil
        defer { isPurchasing = false }

        do {
            let outcome = try await client.purchase(productID)
            switch outcome {
            case .purchased(let unlockedID):
                var updated = purchasedProductIDs
                updated.insert(unlockedID.rawValue)
                applyVerifiedEntitlementIDs(updated, allowRevocation: false)
                statusMessage = "Lifetime access unlocked. Thank you for supporting Livii."
            case .userCancelled:
                break
            case .pending:
                statusMessage = "Purchase is pending approval. Livii will unlock as soon as it completes."
            case .unverified(let reason):
                errorMessage = "Could not verify your purchase (\(reason))."
            case .failed(let message):
                errorMessage = message
            }
            return outcome
        } catch {
            isOffline = true
            let message = "Unable to complete purchase right now. Check your connection and try again."
            errorMessage = message
            return .failed(message)
        }
    }

    /// Syncs App Store receipts and restores any verified non-consumable lifetime purchases.
    @discardableResult
    public func restorePurchases() async -> Bool {
        guard !isRestoring else { return hasLifetimeAccess }
        isRestoring = true
        errorMessage = nil
        statusMessage = nil
        defer { isRestoring = false }

        do {
            try await client.syncPurchases()
            let unlockedIDs = await client.currentVerifiedEntitlementIDs()
            if !unlockedIDs.isEmpty {
                applyVerifiedEntitlementIDs(unlockedIDs, allowRevocation: false)
                statusMessage = "Purchases restored. Welcome back to Livii."
                return true
            }
            if hasLifetimeAccess {
                statusMessage = "Your Livii Lifetime access is already active."
                return true
            }
            statusMessage = "No previous Livii purchases were found on this Apple Account."
            return false
        } catch {
            isOffline = true
            errorMessage = "Unable to restore purchases offline. Try again when you're connected."
            return hasLifetimeAccess
        }
    }

    /// Returns `true` during the 7-day unlimited trial or with lifetime access; `false` once the trial expires.
    public func canStartRealTurn() -> Bool {
        hasLifetimeAccess || !hasTrialExpired
    }

    /// Ensures the 7-day trial clock is active and records completed AI turns for non-unlocked users.
    public func recordCompletedRealTurn() {
        guard !hasLifetimeAccess else { return }
        startFreeTrialIfNeeded()
        freeTurnsUsed += 1
        persistence.saveFreeAITurnsUsed(freeTurnsUsed)
    }

    private func applyVerifiedEntitlementIDs(_ unlockedIDs: Set<String>, allowRevocation: Bool) {
        let merged = allowRevocation ? unlockedIDs : purchasedProductIDs.union(unlockedIDs)
        let unlocked = !merged.isEmpty
        purchasedProductIDs = merged
        hasLifetimeAccess = unlocked
        let snapshot = LiviiEntitlementSnapshot(
            hasLifetimeAccess: unlocked,
            purchasedProductIDs: merged,
            lastVerifiedAt: nowProvider()
        )
        persistence.saveEntitlement(snapshot)
    }
}
