import Foundation
import SwiftData
#if canImport(UIKit)
import UIKit
#endif

public extension SettingsViewModel {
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
}
