import Foundation
#if canImport(StoreKit)
import StoreKit
#endif

/// StoreKit 2 product identifiers mapped to Tiimo Pro subscription tiers.
public enum PaywallProductID: String, CaseIterable, Codable, Sendable, Identifiable {
    case monthly = "com.tiimoclone.pro.monthly"
    case annual = "com.tiimoclone.pro.annual"
    case lifetime = "com.tiimoclone.pro.lifetime"

    public var id: String { rawValue }

    public static var allProductIDs: [String] {
        allCases.map(\.rawValue)
    }

    public var subscriptionTier: SubscriptionTier {
        switch self {
        case .monthly:
            return .proMonthly
        case .annual:
            return .proAnnual
        case .lifetime:
            return .proLifetime
        }
    }

    /// Maps a `SubscriptionTier` to its corresponding StoreKit product identifier, or `nil` for `.free`.
    public init?(tier: SubscriptionTier) {
        switch tier {
        case .free:
            return nil
        case .proMonthly:
            self = .monthly
        case .proAnnual:
            self = .annual
        case .proLifetime:
            self = .lifetime
        }
    }
}

/// Displayable plan option shown on the Tiimo Pro paywall.
public struct PaywallPlanOption: Identifiable, Equatable, Sendable {
    public let id: String
    public let tier: SubscriptionTier
    public let title: String
    public let subtitle: String
    public let displayPrice: String
    public let periodLabel: String
    public let badgeText: String?
    public let trialDescription: String?
    public let savingsPercent: Int?

    public init(
        id: String,
        tier: SubscriptionTier,
        title: String,
        subtitle: String,
        displayPrice: String,
        periodLabel: String,
        badgeText: String? = nil,
        trialDescription: String? = nil,
        savingsPercent: Int? = nil
    ) {
        self.id = id
        self.tier = tier
        self.title = title
        self.subtitle = subtitle
        self.displayPrice = displayPrice
        self.periodLabel = periodLabel
        self.badgeText = badgeText
        self.trialDescription = trialDescription
        self.savingsPercent = savingsPercent
    }

    public static var defaultPlans: [PaywallPlanOption] {
        [
            PaywallPlanOption(
                id: PaywallProductID.annual.rawValue,
                tier: .proAnnual,
                title: "Annual",
                subtitle: "Best rhythm for year-round calm planning",
                displayPrice: "$49.99",
                periodLabel: "/ year",
                badgeText: "Save 45%",
                trialDescription: "14-day free trial • ~$4.16/mo",
                savingsPercent: 45
            ),
            PaywallPlanOption(
                id: PaywallProductID.monthly.rawValue,
                tier: .proMonthly,
                title: "Monthly",
                subtitle: "Flexible month-to-month support",
                displayPrice: "$7.99",
                periodLabel: "/ month",
                badgeText: nil,
                trialDescription: "7-day free trial • Cancel anytime",
                savingsPercent: nil
            ),
            PaywallPlanOption(
                id: PaywallProductID.lifetime.rawValue,
                tier: .proLifetime,
                title: "Lifetime",
                subtitle: "One-time purchase with all future updates",
                displayPrice: "$129.99",
                periodLabel: "one-time",
                badgeText: "Forever Access",
                trialDescription: "Pay once, keep Tiimo Pro forever",
                savingsPercent: nil
            )
        ]
    }

    /// Merges StoreKit display prices into default plans while preserving fallback copy.
    public static func mergedPlans(
        pricesByProductID: [PaywallProductID: String]
    ) -> [PaywallPlanOption] {
        defaultPlans.map { plan in
            guard let productID = PaywallProductID(tier: plan.tier),
                  let livePrice = pricesByProductID[productID],
                  !livePrice.isEmpty else {
                return plan
            }
            return PaywallPlanOption(
                id: plan.id,
                tier: plan.tier,
                title: plan.title,
                subtitle: plan.subtitle,
                displayPrice: livePrice,
                periodLabel: plan.periodLabel,
                badgeText: plan.badgeText,
                trialDescription: plan.trialDescription,
                savingsPercent: plan.savingsPercent
            )
        }
    }
}

/// Outcome returned by a StoreKit 2 purchase attempt.
public enum PaywallPurchaseOutcome: Equatable, Sendable {
    case purchased(SubscriptionTier)
    case pending
    case userCancelled
}

/// Typed errors surfaced during StoreKit 2 plan loading, purchase, or restore flows.
public enum PaywallClientError: LocalizedError, Equatable, Sendable {
    case productUnavailable
    case unverifiedTransaction
    case purchaseFailed(String)
    case restoreFoundNoEntitlements

    public var errorDescription: String? {
        switch self {
        case .productUnavailable:
            return "Subscription plans are unavailable in this environment right now."
        case .unverifiedTransaction:
            return "We couldn't verify this App Store transaction."
        case .purchaseFailed(let reason):
            return reason.isEmpty ? "Purchase could not be completed." : reason
        case .restoreFoundNoEntitlements:
            return "No active Tiimo Pro subscription was found to restore."
        }
    }
}

/// Protocol abstracting StoreKit 2 plan loading, purchases, restoration, and entitlements.
public protocol StoreKitPaywallClientProtocol: Sendable {
    func loadPlans() async -> [PaywallPlanOption]
    func purchase(tier: SubscriptionTier) async throws -> PaywallPurchaseOutcome
    func restorePurchases() async throws -> SubscriptionTier?
    func currentEntitlement() async -> SubscriptionTier
}

/// Live StoreKit 2 implementation with safe Simulator fallbacks when StoreKit configuration is absent.
public struct LiveStoreKitPaywallClient: StoreKitPaywallClientProtocol, Sendable {
    public init() {}

    public func loadPlans() async -> [PaywallPlanOption] {
        #if canImport(StoreKit)
        do {
            let products = try await Product.products(for: PaywallProductID.allProductIDs)
            guard !products.isEmpty else {
                return PaywallPlanOption.defaultPlans
            }
            var prices: [PaywallProductID: String] = [:]
            for product in products {
                if let productID = PaywallProductID(rawValue: product.id) {
                    prices[productID] = product.displayPrice
                }
            }
            return PaywallPlanOption.mergedPlans(pricesByProductID: prices)
        } catch {
            return PaywallPlanOption.defaultPlans
        }
        #else
        return PaywallPlanOption.defaultPlans
        #endif
    }

    public func purchase(tier: SubscriptionTier) async throws -> PaywallPurchaseOutcome {
        #if canImport(StoreKit)
        guard let productID = PaywallProductID(tier: tier) else {
            throw PaywallClientError.productUnavailable
        }
        let products: [Product]
        do {
            products = try await Product.products(for: [productID.rawValue])
        } catch {
            throw PaywallClientError.purchaseFailed(error.localizedDescription)
        }
        guard let product = products.first else {
            throw PaywallClientError.productUnavailable
        }

        let result: Product.PurchaseResult
        do {
            result = try await product.purchase()
        } catch {
            throw PaywallClientError.purchaseFailed(error.localizedDescription)
        }

        switch result {
        case .success(let verification):
            switch verification {
            case .verified(let transaction):
                await transaction.finish()
                let resolvedTier = PaywallProductID(rawValue: transaction.productID)?.subscriptionTier ?? tier
                return .purchased(resolvedTier)
            case .unverified:
                throw PaywallClientError.unverifiedTransaction
            }
        case .userCancelled:
            return .userCancelled
        case .pending:
            return .pending
        @unknown default:
            throw PaywallClientError.purchaseFailed("Unknown App Store purchase response.")
        }
        #else
        throw PaywallClientError.productUnavailable
        #endif
    }

    public func restorePurchases() async throws -> SubscriptionTier? {
        #if canImport(StoreKit)
        do {
            try await AppStore.sync()
        } catch {
            throw PaywallClientError.purchaseFailed(error.localizedDescription)
        }
        let entitlement = await currentEntitlement()
        return entitlement.isPro ? entitlement : nil
        #else
        throw PaywallClientError.restoreFoundNoEntitlements
        #endif
    }

    public func currentEntitlement() async -> SubscriptionTier {
        #if canImport(StoreKit)
        var bestTier: SubscriptionTier = .free
        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result,
                  transaction.revocationDate == nil,
                  let productID = PaywallProductID(rawValue: transaction.productID) else {
                continue
            }
            let tier = productID.subscriptionTier
            if tierPriority(tier) > tierPriority(bestTier) {
                bestTier = tier
            }
        }
        return bestTier
        #else
        return .free
        #endif
    }

    private func tierPriority(_ tier: SubscriptionTier) -> Int {
        switch tier {
        case .free:
            return 0
        case .proMonthly:
            return 1
        case .proAnnual:
            return 2
        case .proLifetime:
            return 3
        }
    }
}
