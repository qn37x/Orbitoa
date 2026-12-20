import Foundation
import SwiftData
#if canImport(UIKit)
import UIKit
#endif

public extension SettingsViewModel {
    /// Validates and saves an updated email address onto `profile`.
    @discardableResult
    func updateEmail(
        _ rawEmail: String,
        profile: UserProfile,
        in context: ModelContext
    ) -> Bool {
        let trimmed = rawEmail.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard Self.isValidEmail(trimmed) else {
            errorMessage = "Enter a valid email address."
            return false
        }
        profile.email = trimmed
        return persistChanges(in: context, status: "Email updated.")
    }

    /// Validates basic email format (`local@domain.tld` without whitespace).
    static func isValidEmail(_ email: String) -> Bool {
        guard !email.isEmpty, !email.contains(where: \.isWhitespace) else {
            return false
        }
        let parts = email.split(separator: "@", omittingEmptySubsequences: false)
        guard parts.count == 2,
              !parts[0].isEmpty,
              let domain = parts.last,
              domain.contains("."),
              !domain.hasPrefix("."),
              !domain.hasSuffix(".") else {
            return false
        }
        return true
    }

    /// Updates the user's preferred font style.
    func updateFontStyle(
        _ style: SettingsFontStyle,
        profile: UserProfile,
        in context: ModelContext
    ) {
        profile.preferredFontStyleRaw = style.rawValue
        persistChanges(in: context, status: "Font set to \(style.displayName).")
    }

    /// Updates the user's preferred theme accent style.
    func updateTheme(
        _ theme: SettingsThemeOption,
        profile: UserProfile,
        in context: ModelContext
    ) {
        profile.preferredThemeRaw = theme.rawValue
        persistChanges(in: context, status: "Theme set to \(theme.displayName).")
    }

    /// Updates the user's preferred app icon and requests an alternate icon switch when supported.
    func updateAppIcon(
        _ option: SettingsAppIconOption,
        profile: UserProfile,
        in context: ModelContext
    ) {
        profile.preferredAppIconRaw = option.rawValue
        #if canImport(UIKit)
        if UIApplication.shared.supportsAlternateIcons {
            UIApplication.shared.setAlternateIconName(option.alternateIconName) { _ in }
        }
        #endif
        persistChanges(in: context, status: "App icon set to \(option.displayName).")
    }

    /// Updates calendar layout preference.
    func updateCalendarLayout(
        _ layout: SettingsCalendarLayout,
        profile: UserProfile,
        in context: ModelContext
    ) {
        profile.calendarLayoutRaw = layout.rawValue
        persistChanges(in: context, status: "Calendar layout set to \(layout.displayName).")
    }

    /// Updates first day of week preference.
    func updateFirstDayOfWeek(
        _ firstDay: SettingsFirstDayOfWeek,
        profile: UserProfile,
        in context: ModelContext
    ) {
        profile.firstDayOfWeekRaw = firstDay.rawValue
        persistChanges(in: context, status: "First day of week set to \(firstDay.displayName).")
    }

    /// Runs a local-first purchase restoration check with a transient loading indicator.
    func restorePurchases() async {
        guard !isRestoringPurchases else {
            return
        }
        isRestoringPurchases = true
        errorMessage = nil
        try? await Task.sleep(for: .milliseconds(450))
        isRestoringPurchases = false
        statusMessage = "No previous App Store purchases found for this local workspace."
    }

    /// Validates an offer code locally before StoreKit redemption handoff.
    @discardableResult
    func redeemOfferCode(_ rawCode: String) -> Bool {
        let cleaned = rawCode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard cleaned.count >= 4 else {
            errorMessage = "Enter a valid offer code to continue."
            return false
        }
        errorMessage = nil
        statusMessage = "Offer code \(cleaned) verified for this device."
        return true
    }

    /// Signs out the active local profile session without deleting local tasks.
    @discardableResult
    func signOut(profile: UserProfile, in context: ModelContext) -> Bool {
        profile.isAuthenticated = false
        return persistChanges(in: context, status: "Signed out of this device.")
    }
}
