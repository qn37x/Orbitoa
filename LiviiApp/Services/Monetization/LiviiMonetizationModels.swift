import Foundation

/// Canonical non-consumable StoreKit 2 product identifiers for Livii's launch pricing ladder.
public enum LiviiProductID: String, CaseIterable, Identifiable, Codable, Sendable {
    case launchWeek = "com.orbitoa.lifetime.launch"
    case foundingLifetime = "com.orbitoa.lifetime.founding"
    case founderSupporter = "com.orbitoa.lifetime.founder"

    public var id: String { rawValue }

    /// Short display badge shown on the paywall card (never includes hardcoded currency amounts).
    public var badgeTitle: String {
        switch self {
        case .launchWeek:
            return "LAUNCH WEEK"
        case .foundingLifetime:
            return "FOUNDING"
        case .founderSupporter:
            return "SUPPORTER"
        }
    }

    /// Fallback title used only before StoreKit 2 metadata is available.
    public var fallbackTitle: String {
        switch self {
        case .launchWeek:
            return "Launch Week Lifetime"
        case .foundingLifetime:
            return "Founding Lifetime"
        case .founderSupporter:
            return "Founder / Supporter"
        }
    }

    /// Concise value summary mentioning only Livii (never underlying model names).
    public var subtitle: String {
        switch self {
        case .launchWeek:
            return "Unlimited private offline conversations and plans with Livii, one-time unlock."
        case .foundingLifetime:
            return "Full lifetime access to Livii on-device planning with no recurring subscription."
        case .founderSupporter:
            return "Everything in Lifetime plus direct support for Livii's independent roadmap."
        }
    }

    /// Whether this option should be visually highlighted as the recommended default choice.
    public var isHighlightedByDefault: Bool {
        self == .launchWeek || self == .foundingLifetime
    }
}

/// Active launch pricing window controlling which two lifetime options appear in the paywall.
public enum LiviiMonetizationPhase: String, CaseIterable, Codable, Sendable {
    case launchWeek
    case foundingWindow

    /// Ordered product identifiers displayed together in the paywall for this phase.
    public var activeProductIDs: [LiviiProductID] {
        switch self {
        case .launchWeek:
            return [.launchWeek, .founderSupporter]
        case .foundingWindow:
            return [.foundingLifetime, .founderSupporter]
        }
    }
}

/// Value-type representation of a StoreKit 2 product for UI and deterministic testing.
public struct LiviiStoreProduct: Identifiable, Equatable, Sendable {
    public let id: LiviiProductID
    public let displayName: String
    public let description: String
    public let displayPrice: String
    public let price: Decimal

    public init(
        id: LiviiProductID,
        displayName: String,
        description: String,
        displayPrice: String,
        price: Decimal
    ) {
        self.id = id
        self.displayName = displayName
        self.description = description
        self.displayPrice = displayPrice
        self.price = price
    }
}

/// Normalized outcome of a StoreKit 2 purchase attempt.
public enum LiviiPurchaseOutcome: Equatable, Sendable {
    case purchased(LiviiProductID)
    case userCancelled
    case pending
    case unverified(String)
    case failed(String)
}

/// Locally persisted entitlement snapshot enabling 100% offline access in Airplane Mode.
public struct LiviiEntitlementSnapshot: Codable, Equatable, Sendable {
    public var hasLifetimeAccess: Bool
    public var purchasedProductIDs: Set<String>
    public var lastVerifiedAt: Date?

    public init(
        hasLifetimeAccess: Bool = false,
        purchasedProductIDs: Set<String> = [],
        lastVerifiedAt: Date? = nil
    ) {
        self.hasLifetimeAccess = hasLifetimeAccess
        self.purchasedProductIDs = purchasedProductIDs
        self.lastVerifiedAt = lastVerifiedAt
    }

    public static let free = LiviiEntitlementSnapshot()
}
