import SwiftUI

/// Binary On/Off menu option helper for `SettingsMenuRow`.
public enum SettingsToggleOption: String, CaseIterable, Identifiable, Hashable, Sendable {
    case on
    case off

    public var id: String { rawValue }

    public var displayName: String {
        self == .on ? "On" : "Off"
    }

    public var boolValue: Bool {
        self == .on
    }

    public init(isEnabled: Bool) {
        self = isEnabled ? .on : .off
    }
}

/// Section 1: `Profile` (`Edit profile name`, `Create new profile`).
public struct SettingsProfileSection: View {
    public let displayName: String
    public let onEditName: () -> Void
    public let onCreateProfile: () -> Void

    public init(
        displayName: String,
        onEditName: @escaping () -> Void,
        onCreateProfile: @escaping () -> Void
    ) {
        self.displayName = displayName
        self.onEditName = onEditName
        self.onCreateProfile = onCreateProfile
    }

    public var body: some View {
        SettingsSectionContainer(title: "Profile") {
            SettingsValueRow(
                title: "Edit profile name",
                value: displayName,
                action: onEditName
            )
            SettingsRowDivider()
            SettingsLockedRow(
                title: "Create new profile",
                action: onCreateProfile
            )
        }
    }
}

/// Section 2: `External connections` (`Connected calendars`, `Apple Reminder`).
public struct SettingsExternalConnectionsSection: View {
    public let onOpenCalendars: () -> Void
    public let onOpenAppleReminder: () -> Void

    public init(
        onOpenCalendars: @escaping () -> Void,
        onOpenAppleReminder: @escaping () -> Void
    ) {
        self.onOpenCalendars = onOpenCalendars
        self.onOpenAppleReminder = onOpenAppleReminder
    }

    public var body: some View {
        SettingsSectionContainer(title: "External connections") {
            SettingsNavigationRow(
                title: "Connected calendars",
                action: onOpenCalendars
            )
            SettingsRowDivider()
            SettingsLockedRow(
                title: "Apple Reminder",
                action: onOpenAppleReminder
            )
        }
    }
}

/// Section 3: `Appearance` (`Appearance`, `Haptics`, `Font settings`, `Theme`, `App icon`).
public struct SettingsAppearanceSection: View {
    public let appearance: AppAppearancePreference
    public let hapticsEnabled: Bool
    public let fontStyle: SettingsFontStyle
    public let onSelectAppearance: (AppAppearancePreference) -> Void
    public let onSelectHaptics: (Bool) -> Void
    public let onOpenFontSettings: () -> Void
    public let onOpenTheme: () -> Void
    public let onOpenAppIcon: () -> Void

    public init(
        appearance: AppAppearancePreference,
        hapticsEnabled: Bool,
        fontStyle: SettingsFontStyle,
        onSelectAppearance: @escaping (AppAppearancePreference) -> Void,
        onSelectHaptics: @escaping (Bool) -> Void,
        onOpenFontSettings: @escaping () -> Void,
        onOpenTheme: @escaping () -> Void,
        onOpenAppIcon: @escaping () -> Void
    ) {
        self.appearance = appearance
        self.hapticsEnabled = hapticsEnabled
        self.fontStyle = fontStyle
        self.onSelectAppearance = onSelectAppearance
        self.onSelectHaptics = onSelectHaptics
        self.onOpenFontSettings = onOpenFontSettings
        self.onOpenTheme = onOpenTheme
        self.onOpenAppIcon = onOpenAppIcon
    }

    public var body: some View {
        let hapticsSelection = SettingsToggleOption(isEnabled: hapticsEnabled)
        SettingsSectionContainer(title: "Appearance") {
            SettingsMenuRow(
                title: "Appearance",
                selectedLabel: appearance.displayName,
                options: AppAppearancePreference.allCases,
                selectedOption: appearance,
                labelForOption: \.displayName,
                onSelect: onSelectAppearance
            )
            SettingsRowDivider()
            SettingsMenuRow(
                title: "Haptics",
                selectedLabel: hapticsSelection.displayName,
                options: SettingsToggleOption.allCases,
                selectedOption: hapticsSelection,
                labelForOption: \.displayName,
                onSelect: { option in
                    onSelectHaptics(option.boolValue)
                }
            )
            SettingsRowDivider()
            SettingsNavigationRow(
                title: "Font settings",
                trailingValue: fontStyle.displayName,
                action: onOpenFontSettings
            )
            SettingsRowDivider()
            SettingsNavigationRow(
                title: "Theme",
                action: onOpenTheme
            )
            SettingsRowDivider()
            SettingsNavigationRow(
                title: "App icon",
                action: onOpenAppIcon
            )
        }
    }
}

/// Section 4: `App settings` (`Calendar layout`, `First day of week`, `Notifications`, `Sounds`).
public struct SettingsAppSettingsSection: View {
    public let calendarLayout: SettingsCalendarLayout
    public let firstDayOfWeek: SettingsFirstDayOfWeek
    public let notificationsEnabled: Bool
    public let onSelectCalendarLayout: (SettingsCalendarLayout) -> Void
    public let onSelectFirstDayOfWeek: (SettingsFirstDayOfWeek) -> Void
    public let onOpenNotifications: () -> Void
    public let onOpenSounds: () -> Void

    public init(
        calendarLayout: SettingsCalendarLayout,
        firstDayOfWeek: SettingsFirstDayOfWeek,
        notificationsEnabled: Bool,
        onSelectCalendarLayout: @escaping (SettingsCalendarLayout) -> Void,
        onSelectFirstDayOfWeek: @escaping (SettingsFirstDayOfWeek) -> Void,
        onOpenNotifications: @escaping () -> Void,
        onOpenSounds: @escaping () -> Void
    ) {
        self.calendarLayout = calendarLayout
        self.firstDayOfWeek = firstDayOfWeek
        self.notificationsEnabled = notificationsEnabled
        self.onSelectCalendarLayout = onSelectCalendarLayout
        self.onSelectFirstDayOfWeek = onSelectFirstDayOfWeek
        self.onOpenNotifications = onOpenNotifications
        self.onOpenSounds = onOpenSounds
    }

    public var body: some View {
        SettingsSectionContainer(title: "App settings") {
            SettingsMenuRow(
                title: "Calendar layout",
                selectedLabel: calendarLayout.displayName,
                options: SettingsCalendarLayout.allCases,
                selectedOption: calendarLayout,
                labelForOption: \.displayName,
                onSelect: onSelectCalendarLayout
            )
            SettingsRowDivider()
            SettingsMenuRow(
                title: "First day of week",
                selectedLabel: firstDayOfWeek.displayName,
                options: SettingsFirstDayOfWeek.allCases,
                selectedOption: firstDayOfWeek,
                labelForOption: \.displayName,
                onSelect: onSelectFirstDayOfWeek
            )
            SettingsRowDivider()
            SettingsNavigationRow(
                title: "Notifications",
                trailingValue: notificationsEnabled ? "On" : "Off",
                action: onOpenNotifications
            )
            SettingsRowDivider()
            SettingsNavigationRow(
                title: "Sounds",
                action: onOpenSounds
            )
        }
    }
}

/// Section 5: `Account & subscription` (`Restore purchase`, `Redeem offer code`, `Change email`, `Sign out`, `Delete account`).
public struct SettingsAccountSubscriptionSection: View {
    public let email: String
    public let isRestoringPurchases: Bool
    public let onRestorePurchase: () -> Void
    public let onRedeemOfferCode: () -> Void
    public let onChangeEmail: () -> Void
    public let onSignOut: () -> Void
    public let onDeleteAccount: () -> Void

    public init(
        email: String,
        isRestoringPurchases: Bool,
        onRestorePurchase: @escaping () -> Void,
        onRedeemOfferCode: @escaping () -> Void,
        onChangeEmail: @escaping () -> Void,
        onSignOut: @escaping () -> Void,
        onDeleteAccount: @escaping () -> Void
    ) {
        self.email = email
        self.isRestoringPurchases = isRestoringPurchases
        self.onRestorePurchase = onRestorePurchase
        self.onRedeemOfferCode = onRedeemOfferCode
        self.onChangeEmail = onChangeEmail
        self.onSignOut = onSignOut
        self.onDeleteAccount = onDeleteAccount
    }

    public var body: some View {
        SettingsSectionContainer(title: "Account & subscription") {
            SettingsNavigationRow(
                title: "Restore purchase",
                isLoading: isRestoringPurchases,
                action: onRestorePurchase
            )
            SettingsRowDivider()
            SettingsNavigationRow(
                title: "Redeem offer code",
                action: onRedeemOfferCode
            )
            SettingsRowDivider()
            SettingsValueRow(
                title: "Change email",
                value: email.isEmpty ? "Add email" : email,
                action: onChangeEmail
            )
            SettingsRowDivider()
            SettingsNavigationRow(
                title: "Sign out",
                action: onSignOut
            )
            SettingsRowDivider()
            SettingsDestructiveRow(
                title: "Delete account",
                action: onDeleteAccount
            )
        }
    }
}

/// Section 6: `Other` (`Privacy policy`, `Terms of service`).
public struct SettingsOtherSection: View {
    public let onOpenPrivacyPolicy: () -> Void
    public let onOpenTermsOfService: () -> Void

    public init(
        onOpenPrivacyPolicy: @escaping () -> Void,
        onOpenTermsOfService: @escaping () -> Void
    ) {
        self.onOpenPrivacyPolicy = onOpenPrivacyPolicy
        self.onOpenTermsOfService = onOpenTermsOfService
    }

    public var body: some View {
        SettingsSectionContainer(title: "Other") {
            SettingsNavigationRow(
                title: "Privacy policy",
                action: onOpenPrivacyPolicy
            )
            SettingsRowDivider()
            SettingsNavigationRow(
                title: "Terms of service",
                action: onOpenTermsOfService
            )
        }
    }
}
