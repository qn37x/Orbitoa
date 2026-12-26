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
            return "Personal use license and local-first workspace terms."
        case .dataSafety:
            return "How SwiftData, App Groups, and EventKit stay private."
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
                    + "on-device SwiftData store. Neblii never sells personal planning data or runs "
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
                    + "local records directly inside App Settings."
            )
        ]
    }

    static var termsOfServiceSections: [LegalDocumentSection] {
        [
            LegalDocumentSection(
                id: "tos-use",
                heading: "Personal Planning Companion",
                body: "Neblii is a visual daily planning and focus support tool designed for personal "
                    + "productivity and wellbeing. It is not a medical or clinical diagnostic service."
            ),
            LegalDocumentSection(
                id: "tos-local",
                heading: "Local-First Ownership",
                body: "All planning features run locally on your device without recurring subscriptions "
                    + "or mandatory cloud accounts.",
                badgeText: "On-Device"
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
            )
        ]
    }

    static var licenseSections: [LegalDocumentSection] {
        [
            LegalDocumentSection(
                id: "lic-apple",
                heading: "Apple System Frameworks",
                body: "Built natively with Swift 6, SwiftUI, SwiftData, EventKit, "
                    + "WidgetKit, ActivityKit, AppIntents, and Speech."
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
