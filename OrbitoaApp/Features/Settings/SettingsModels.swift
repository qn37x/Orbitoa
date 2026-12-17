import Foundation
import SwiftUI

/// Appearance override persisted in `UserProfile.preferredAppearanceRaw`.
public enum AppAppearancePreference: String, CaseIterable, Codable, Sendable, Identifiable {
    case system
    case light
    case dark

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .system:
            return "System"
        case .light:
            return "Light"
        case .dark:
            return "Dark"
        }
    }

    public var systemImage: String {
        switch self {
        case .system:
            return "circle.lefthalf.filled"
        case .light:
            return "sun.max.fill"
        case .dark:
            return "moon.stars.fill"
        }
    }

    public var colorScheme: ColorScheme? {
        switch self {
        case .system:
            return nil
        case .light:
            return .light
        case .dark:
            return .dark
        }
    }

    /// Resolves an appearance preference from a raw persisted string with `.system` fallback.
    public init(rawPreference: String) {
        self = AppAppearancePreference(rawValue: rawPreference) ?? .system
    }
}

/// Active desktop companion pairing session with short-lived verification code.
public struct DesktopPairingSession: Equatable, Sendable {
    public let code: String
    public let pairURL: URL
    public let createdAt: Date
    public let expiresAt: Date

    public init(code: String, pairURL: URL, createdAt: Date, expiresAt: Date) {
        self.code = code
        self.pairURL = pairURL
        self.createdAt = createdAt
        self.expiresAt = expiresAt
    }

    public func isExpired(at date: Date = Date()) -> Bool {
        date >= expiresAt
    }
}

/// Pure, deterministic pairing code generator, normalizer, and validator for Desktop Companion.
public enum DesktopPairingEngine: Sendable {
    public static let codeLength = 6
    public static let sessionLifetimeSeconds: TimeInterval = 15 * 60
    public static let pairingHostURLString = "https://app.orbitoa.demo/pair"
    public static let alphabet: [Character] = Array("ABCDEFGHJKLMNPQRSTUVWXYZ23456789")

    private static let allowedSet = Set(alphabet)

    /// Strips separators, uppercases characters, and formats valid 6-character codes as `XXX-XXX`.
    public static func normalizeCode(_ raw: String) -> String {
        let cleaned = raw
            .uppercased()
            .filter { $0.isASCII && ($0.isLetter || $0.isNumber) }
        guard cleaned.count == codeLength else {
            return cleaned
        }
        let prefix = cleaned.prefix(3)
        let suffix = cleaned.suffix(3)
        return "\(prefix)-\(suffix)"
    }

    /// Validates that `raw` normalizes to 6 unambiguous characters from `DesktopPairingEngine.alphabet`.
    public static func isValidCode(_ raw: String) -> Bool {
        let stripped = raw
            .uppercased()
            .filter { $0 != "-" && !$0.isWhitespace }
        guard stripped.count == codeLength else {
            return false
        }
        return stripped.allSatisfy { allowedSet.contains($0) }
    }

    /// Deterministically creates a 15-minute `DesktopPairingSession` from `seed` and `now`.
    public static func makeSession(seed: UInt64, now: Date = Date()) -> DesktopPairingSession {
        var state = seed == 0 ? 0x9E37_79B9_7F4A_7C15 : seed
        var chars: [Character] = []
        chars.reserveCapacity(codeLength)

        for _ in 0..<codeLength {
            state = splitMixNext(state)
            let idx = Int(state % UInt64(alphabet.count))
            chars.append(alphabet[idx])
        }

        let formatted = "\(String(chars.prefix(3)))-\(String(chars.suffix(3)))"
        let pairURL = URL(string: "\(pairingHostURLString)?code=\(formatted)")
            ?? URL(fileURLWithPath: "/")

        return DesktopPairingSession(
            code: formatted,
            pairURL: pairURL,
            createdAt: now,
            expiresAt: now.addingTimeInterval(sessionLifetimeSeconds)
        )
    }

    /// Generates a fresh 15-minute `DesktopPairingSession` using a random seed.
    public static func makeSession(now: Date = Date()) -> DesktopPairingSession {
        let randomSeed = UInt64.random(in: UInt64.min...UInt64.max)
        return makeSession(seed: randomSeed, now: now)
    }

    /// Returns whole minutes remaining until `session.expiresAt`, or `0` once expired.
    public static func remainingMinutes(for session: DesktopPairingSession, at date: Date = Date()) -> Int {
        let remaining = session.expiresAt.timeIntervalSince(date)
        guard remaining > 0 else {
            return 0
        }
        return max(1, Int(ceil(remaining / 60.0)))
    }

    private static func splitMixNext(_ value: UInt64) -> UInt64 {
        var mixed = value &+ 0x9E37_79B9_7F4A_7C15
        mixed = (mixed ^ (mixed >> 30)) &* 0xBF58_476D_1CE4_E5B9
        mixed = (mixed ^ (mixed >> 27)) &* 0x94D0_49BB_1331_11EB
        return mixed ^ (mixed >> 31)
    }
}

/// Structured section inside a legal or privacy disclosure document.
public struct LegalDocumentSection: Identifiable, Equatable, Sendable {
    public let id: String
    public let heading: String
    public let body: String
    public let badgeText: String?

    public init(id: String, heading: String, body: String, badgeText: String? = nil) {
        self.id = id
        self.heading = heading
        self.body = body
        self.badgeText = badgeText
    }
}

/// Legal, privacy, data safety, and open-source license categories displayed in `LegalPrivacyView`.
public enum LegalDocumentKind: String, CaseIterable, Sendable, Identifiable {
    case privacyPolicy
    case termsOfService
    case dataSafety
    case licenses

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .privacyPolicy:
            return "Privacy Policy"
        case .termsOfService:
            return "Terms of Service"
        case .dataSafety:
            return "Data Safety"
        case .licenses:
            return "Licenses"
        }
    }

    public var subtitle: String {
        switch self {
        case .privacyPolicy:
            return "Local-first storage, zero third-party ad trackers, and your choices."
        case .termsOfService:
            return "Subscriptions, personal use license, and App Store billing terms."
        case .dataSafety:
            return "How SwiftData, App Groups, EventKit, and StoreKit stay private."
        case .licenses:
            return "Apple frameworks and bundled open-source acknowledgments."
        }
    }

    public var systemImage: String {
        switch self {
        case .privacyPolicy:
            return "hand.raised.fill"
        case .termsOfService:
            return "doc.text.fill"
        case .dataSafety:
            return "lock.shield.fill"
        case .licenses:
            return "shippingbox.fill"
        }
    }

    public var lastUpdated: String {
        "Updated December 2026"
    }

    public var sections: [LegalDocumentSection] {
        switch self {
        case .privacyPolicy:
            return Self.privacyPolicySections
        case .termsOfService:
            return Self.termsOfServiceSections
        case .dataSafety:
            return Self.dataSafetySections
        case .licenses:
            return Self.licenseSections
        }
    }
}

private extension LegalDocumentKind {
    static var privacyPolicySections: [LegalDocumentSection] {
        [
            LegalDocumentSection(
                id: "pp-local",
                heading: "On-Device First",
                body: "Your tasks, routines, mood reflections, and focus sessions live in your private "
                    + "on-device SwiftData store. Orbitoa never sells personal planning data or runs "
                    + "third-party behavioral advertising SDKs.",
                badgeText: "Zero Trackers"
            ),
            LegalDocumentSection(
                id: "pp-permissions",
                heading: "Optional System Permissions",
                body: "Notifications, Microphone & Speech Recognition, and Apple Calendar access are "
                    + "strictly opt-in. You can grant or revoke any permission in iOS Settings at any time.",
                badgeText: "Opt-In"
            ),
            LegalDocumentSection(
                id: "pp-control",
                heading: "Export & Full Reset",
                body: "You can export a non-sensitive workspace summary JSON or permanently erase all "
                    + "local records directly inside App Settings or Account Management."
            )
        ]
    }

    static var termsOfServiceSections: [LegalDocumentSection] {
        [
            LegalDocumentSection(
                id: "tos-use",
                heading: "Personal Planning Companion",
                body: "Orbitoa is a visual daily planning and focus support tool designed for personal "
                    + "productivity and wellbeing. It is not a medical or clinical diagnostic service."
            ),
            LegalDocumentSection(
                id: "tos-billing",
                heading: "Orbitoa Pro & StoreKit 2 Billing",
                body: "Monthly and Annual subscriptions are billed through your Apple ID and renew "
                    + "automatically unless canceled at least 24 hours before the end of the current period. "
                    + "Lifetime unlocks Pro features with a single non-consumable purchase.",
                badgeText: "Apple Billing"
            ),
            LegalDocumentSection(
                id: "tos-restore",
                heading: "Managing & Restoring Plans",
                body: "You can manage or cancel renewals in your App Store account settings and restore "
                    + "active entitlements on any signed-in device from the Orbitoa Pro screen."
            )
        ]
    }

    static var dataSafetySections: [LegalDocumentSection] {
        [
            LegalDocumentSection(
                id: "ds-appgroup",
                heading: "App Group Widget Snapshots",
                body: "Home Screen widgets and Focus Live Activities read lightweight task and timer "
                    + "snapshots stored inside your encrypted device App Group container.",
                badgeText: "Encrypted"
            ),
            LegalDocumentSection(
                id: "ds-desktop",
                heading: "Desktop Companion Pairing",
                body: "Desktop pairing uses short-lived 15-minute 6-character codes (`XXX-XXX`) that "
                    + "exclude ambiguous characters and expire automatically.",
                badgeText: "15m Expiry"
            ),
            LegalDocumentSection(
                id: "ds-iap",
                heading: "Cryptographically Verified Purchases",
                body: "StoreKit 2 verifies every transaction signature locally via Apple App Store "
                    + "cryptographic verification before unlocking Pro tiers."
            )
        ]
    }

    static var licenseSections: [LegalDocumentSection] {
        [
            LegalDocumentSection(
                id: "lic-apple",
                heading: "Apple System Frameworks",
                body: "Built natively with Swift 6, SwiftUI, SwiftData, StoreKit 2, EventKit, "
                    + "WidgetKit, ActivityKit, AppIntents, Speech, and AuthenticationServices."
            ),
            LegalDocumentSection(
                id: "lic-fonts",
                heading: "System Typography & Icons",
                body: "Uses Apple SF Pro, New York editorial serif design tokens, and SF Symbols "
                    + "with full Dynamic Type, Reduce Motion, and Reduce Transparency support."
            )
        ]
    }
}
