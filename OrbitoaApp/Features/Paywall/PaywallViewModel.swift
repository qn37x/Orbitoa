import Foundation
import Observation
import SwiftData

/// Benefit highlight displayed on the Orbitoa Pro paywall.
public struct PaywallBenefit: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let subtitle: String
    public let emoji: String
    public let badgeColor: OrbitoaBadgeColor

    public init(
        id: String,
        title: String,
        subtitle: String,
        emoji: String,
        badgeColor: OrbitoaBadgeColor
    ) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.emoji = emoji
        self.badgeColor = badgeColor
    }

    public static var defaultBenefits: [PaywallBenefit] {
        [
            PaywallBenefit(
                id: "ai-companion",
                title: "Unlimited AI Planning Companion",
                subtitle: "Break big tasks down gently and reshuffle your day in seconds.",
                emoji: "✨",
                badgeColor: .lavender
            ),
            PaywallBenefit(
                id: "calendar-sync",
                title: "Two-Way Calendar Overlay",
                subtitle: "Bring Apple and Google Calendar events straight into Today.",
                emoji: "📅",
                badgeColor: .mint
            ),
            PaywallBenefit(
                id: "routines-soundscapes",
                title: "Custom Routines & Focus Soundscapes",
                subtitle: "Unlimited step-by-step routines and soothing ambient focus mixes.",
                emoji: "🎧",
                badgeColor: .peach
            ),
            PaywallBenefit(
                id: "widgets-desktop",
                title: "Widgets, Live Activities & Desktop",
                subtitle: "Keep visual timers on Lock Screen and pair with Orbitoa on desktop.",
                emoji: "🖥️",
                badgeColor: .sky
            )
        ]
    }
}

/// Observable StoreKit 2 paywall state and entitlement persistence coordinator.
@Observable
@MainActor
public final class PaywallViewModel {
    public private(set) var plans: [PaywallPlanOption]
    public var selectedTier: SubscriptionTier
    public private(set) var activeTier: SubscriptionTier
    public private(set) var isLoadingPlans: Bool = false
    public private(set) var isProcessing: Bool = false
    public var statusMessage: String?
    public var errorMessage: String?

    private let client: any StoreKitPaywallClientProtocol

    public init(
        client: any StoreKitPaywallClientProtocol = LiveStoreKitPaywallClient(),
        initialTier: SubscriptionTier = .free,
        plans: [PaywallPlanOption] = PaywallPlanOption.defaultPlans
    ) {
        self.client = client
        self.activeTier = initialTier
        self.selectedTier = initialTier.isPro ? initialTier : .proAnnual
        self.plans = plans
    }

    /// Selects a purchasable Pro plan tier.
    public func selectTier(_ tier: SubscriptionTier) {
        guard tier.isPro else {
            return
        }
        selectedTier = tier
        errorMessage = nil
    }

    /// Synchronizes `activeTier` from a persisted `UserProfile`.
    public func syncActiveTier(from profile: UserProfile?) {
        let resolvedTier = profile?.subscriptionTier ?? .free
        activeTier = resolvedTier
        if resolvedTier.isPro {
            selectedTier = resolvedTier
        }
    }

    /// Loads StoreKit 2 product options and reconciles any active StoreKit entitlement.
    public func loadPlans(profile: UserProfile?, context: ModelContext?) async {
        isLoadingPlans = true
        defer { isLoadingPlans = false }

        syncActiveTier(from: profile)
        let loadedPlans = await client.loadPlans()
        if !loadedPlans.isEmpty {
            plans = loadedPlans
        }

        let entitlement = await client.currentEntitlement()
        if entitlement.isPro {
            applyEntitlement(entitlement, profile: profile, context: context)
        }
    }

    /// Attempts to purchase the currently selected Pro tier and updates `UserProfile` on success.
    @discardableResult
    public func purchaseSelectedPlan(profile: UserProfile?, context: ModelContext?) async -> Bool {
        guard !isProcessing else {
            return false
        }
        guard selectedTier.isPro else {
            errorMessage = PaywallClientError.productUnavailable.localizedDescription
            return false
        }

        isProcessing = true
        errorMessage = nil
        statusMessage = nil
        defer { isProcessing = false }

        do {
            let outcome = try await client.purchase(tier: selectedTier)
            switch outcome {
            case .purchased(let purchasedTier):
                applyEntitlement(purchasedTier, profile: profile, context: context)
                statusMessage = "Welcome to Orbitoa Pro (\(purchasedTier.displayName))!"
                return true
            case .pending:
                statusMessage = "Purchase is pending approval. Access unlocks once confirmed."
                return false
            case .userCancelled:
                return false
            }
        } catch let paywallError as PaywallClientError {
            errorMessage = paywallError.localizedDescription
            return false
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    /// Restores previous StoreKit 2 entitlements and updates `UserProfile` if found.
    @discardableResult
    public func restorePurchases(profile: UserProfile?, context: ModelContext?) async -> Bool {
        guard !isProcessing else {
            return false
        }

        isProcessing = true
        errorMessage = nil
        statusMessage = nil
        defer { isProcessing = false }

        do {
            guard let restoredTier = try await client.restorePurchases(), restoredTier.isPro else {
                errorMessage = PaywallClientError.restoreFoundNoEntitlements.localizedDescription
                return false
            }
            applyEntitlement(restoredTier, profile: profile, context: context)
            statusMessage = "Restored \(restoredTier.displayName)."
            return true
        } catch let paywallError as PaywallClientError {
            errorMessage = paywallError.localizedDescription
            return false
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    public var selectedPlan: PaywallPlanOption? {
        plans.first(where: { $0.tier == selectedTier })
    }

    public var primaryButtonTitle: String {
        if isProcessing {
            return "Processing..."
        }
        if activeTier == selectedTier && activeTier.isPro {
            return "Active: \(activeTier.displayName)"
        }
        switch selectedTier {
        case .free:
            return "Unlock Orbitoa Pro"
        case .proMonthly:
            return "Start Pro Monthly"
        case .proAnnual:
            return "Start Pro Annual"
        case .proLifetime:
            return "Unlock Lifetime Pro"
        }
    }

    private func applyEntitlement(
        _ tier: SubscriptionTier,
        profile: UserProfile?,
        context: ModelContext?
    ) {
        activeTier = tier
        if tier.isPro {
            selectedTier = tier
        }
        guard let profile else {
            return
        }
        profile.subscriptionTier = tier
        try? context?.save()
    }
}
