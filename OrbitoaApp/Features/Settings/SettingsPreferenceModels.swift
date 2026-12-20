import Foundation

/// Font style option persisted in `UserProfile.preferredFontStyleRaw`.
public enum SettingsFontStyle: String, CaseIterable, Codable, Sendable, Identifiable {
    case defaultStyle = "default"
    case rounded
    case serif

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .defaultStyle:
            return "Default"
        case .rounded:
            return "Rounded"
        case .serif:
            return "Serif"
        }
    }

    public var subtitle: String {
        switch self {
        case .defaultStyle:
            return "Outfit headings with native SF Pro UI"
        case .rounded:
            return "Soft rounded system numerals and controls"
        case .serif:
            return "Editorial serif accents for reflection views"
        }
    }

    public init(rawPreference: String) {
        self = SettingsFontStyle(rawValue: rawPreference) ?? .defaultStyle
    }
}

/// Theme accent style persisted in `UserProfile.preferredThemeRaw`.
public enum SettingsThemeOption: String, CaseIterable, Codable, Sendable, Identifiable {
    case cosmicLatte
    case oledMinimal

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .cosmicLatte:
            return "Cosmic Latte"
        case .oledMinimal:
            return "OLED Minimal"
        }
    }

    public var subtitle: String {
        switch self {
        case .cosmicLatte:
            return "Warm #FFF8E7 accents with high-contrast #111111 ink"
        case .oledMinimal:
            return "Pure black surfaces with understated warm cream cues"
        }
    }

    public init(rawPreference: String) {
        self = SettingsThemeOption(rawValue: rawPreference) ?? .cosmicLatte
    }
}

/// App icon preference persisted in `UserProfile.preferredAppIconRaw`.
public enum SettingsAppIconOption: String, CaseIterable, Codable, Sendable, Identifiable {
    case defaultIcon = "default"
    case dark

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .defaultIcon:
            return "Default"
        case .dark:
            return "Dark"
        }
    }

    public var subtitle: String {
        switch self {
        case .defaultIcon:
            return "Cosmic Latte emblem with dark ink contrast"
        case .dark:
            return "Pure OLED obsidian emblem with Cosmic Latte glow"
        }
    }

    public var alternateIconName: String? {
        switch self {
        case .defaultIcon:
            return nil
        case .dark:
            return "AppIconDark"
        }
    }

    public init(rawPreference: String) {
        self = SettingsAppIconOption(rawValue: rawPreference) ?? .defaultIcon
    }
}

/// Calendar layout mode persisted in `UserProfile.calendarLayoutRaw`.
public enum SettingsCalendarLayout: String, CaseIterable, Codable, Sendable, Identifiable {
    case timeline
    case list
    case compact

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .timeline:
            return "Timeline"
        case .list:
            return "List"
        case .compact:
            return "Compact"
        }
    }

    public init(rawPreference: String) {
        self = SettingsCalendarLayout(rawValue: rawPreference) ?? .timeline
    }
}

/// First day of week preference persisted in `UserProfile.firstDayOfWeekRaw`.
public enum SettingsFirstDayOfWeek: String, CaseIterable, Codable, Sendable, Identifiable {
    case automatic
    case sunday
    case monday

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .automatic:
            return "Automatic"
        case .sunday:
            return "Sunday"
        case .monday:
            return "Monday"
        }
    }

    public init(rawPreference: String) {
        self = SettingsFirstDayOfWeek(rawValue: rawPreference) ?? .automatic
    }
}

/// Active modal sheet presented from `AppSettingsView`.
public enum SettingsActiveSheet: Identifiable, Hashable, Sendable {
    case editProfileName
    case changeEmail
    case fontSettings
    case themeSettings
    case appIconSettings
    case notificationsSettings
    case soundsSettings
    case redeemOfferCode
    case proInfo(featureTitle: String)

    public var id: String {
        switch self {
        case .editProfileName:
            return "editProfileName"
        case .changeEmail:
            return "changeEmail"
        case .fontSettings:
            return "fontSettings"
        case .themeSettings:
            return "themeSettings"
        case .appIconSettings:
            return "appIconSettings"
        case .notificationsSettings:
            return "notificationsSettings"
        case .soundsSettings:
            return "soundsSettings"
        case .redeemOfferCode:
            return "redeemOfferCode"
        case .proInfo(let featureTitle):
            return "proInfo-\(featureTitle)"
        }
    }
}
