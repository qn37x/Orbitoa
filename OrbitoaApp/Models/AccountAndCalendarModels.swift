import Foundation
import SwiftData

/// Connected external calendar feed displayed alongside Orbitoa tasks.
@Model
public final class CalendarConnection {
    public var id: UUID
    public var providerRaw: String
    public var accountEmail: String
    public var calendarIdentifier: String
    public var calendarTitle: String
    public var colorHex: String
    public var isEnabled: Bool
    public var isVisibleInTimeline: Bool
    public var lastSyncedAt: Date?

    public var provider: CalendarProvider {
        get { CalendarProvider(rawValue: providerRaw) ?? .appleEventKit }
        set { providerRaw = newValue.rawValue }
    }

    public init(
        id: UUID = UUID(),
        provider: CalendarProvider,
        accountEmail: String,
        calendarIdentifier: String,
        calendarTitle: String,
        colorHex: String = "#FFF8E7",
        isEnabled: Bool = true,
        isVisibleInTimeline: Bool = true,
        lastSyncedAt: Date? = nil
    ) {
        self.id = id
        self.providerRaw = provider.rawValue
        self.accountEmail = accountEmail
        self.calendarIdentifier = calendarIdentifier
        self.calendarTitle = calendarTitle
        self.colorHex = colorHex
        self.isEnabled = isEnabled
        self.isVisibleInTimeline = isVisibleInTimeline
        self.lastSyncedAt = lastSyncedAt
    }
}

/// Local user preferences and gentle streak state.
@Model
public final class UserProfile {
    public var id: UUID
    public var displayName: String
    public var email: String
    public var isAuthenticated: Bool
    public var authProvider: String
    public var hasCompletedOnboarding: Bool
    public var planningStyleRaw: String
    public var currentStreakDays: Int
    public var longestStreakDays: Int
    public var notificationsEnabled: Bool
    public var hapticsEnabled: Bool
    public var use24HourClock: Bool
    public var preferredSoundscapeRaw: String
    public var preferredAppearanceRaw: String
    public var preferredFontStyleRaw: String = "default"
    public var preferredThemeRaw: String = "cosmicLatte"
    public var preferredAppIconRaw: String = "default"
    public var calendarLayoutRaw: String = "timeline"
    public var firstDayOfWeekRaw: String = "automatic"
    public var createdAt: Date

    public var planningStyle: PlanningStyle {
        get { PlanningStyle(rawValue: planningStyleRaw) ?? .hybridVisual }
        set { planningStyleRaw = newValue.rawValue }
    }

    public var preferredSoundscape: SoundscapeKind {
        get { SoundscapeKind(rawValue: preferredSoundscapeRaw) ?? .lofiBeats }
        set { preferredSoundscapeRaw = newValue.rawValue }
    }

    public init(
        id: UUID = UUID(),
        displayName: String = "Orbitoa Friend",
        email: String = "",
        isAuthenticated: Bool = false,
        authProvider: String = "local",
        hasCompletedOnboarding: Bool = false,
        planningStyle: PlanningStyle = .hybridVisual,
        currentStreakDays: Int = 0,
        longestStreakDays: Int = 0,
        notificationsEnabled: Bool = true,
        hapticsEnabled: Bool = true,
        use24HourClock: Bool = false,
        preferredSoundscape: SoundscapeKind = .lofiBeats,
        preferredAppearanceRaw: String = "system",
        preferredFontStyleRaw: String = "default",
        preferredThemeRaw: String = "cosmicLatte",
        preferredAppIconRaw: String = "default",
        calendarLayoutRaw: String = "timeline",
        firstDayOfWeekRaw: String = "automatic",
        createdAt: Date = Date()
    ) {
        let clampedCurrent = max(0, currentStreakDays)
        self.id = id
        self.displayName = displayName
        self.email = email
        self.isAuthenticated = isAuthenticated
        self.authProvider = authProvider
        self.hasCompletedOnboarding = hasCompletedOnboarding
        self.planningStyleRaw = planningStyle.rawValue
        self.currentStreakDays = clampedCurrent
        self.longestStreakDays = max(clampedCurrent, longestStreakDays)
        self.notificationsEnabled = notificationsEnabled
        self.hapticsEnabled = hapticsEnabled
        self.use24HourClock = use24HourClock
        self.preferredSoundscapeRaw = preferredSoundscape.rawValue
        self.preferredAppearanceRaw = preferredAppearanceRaw
        self.preferredFontStyleRaw = preferredFontStyleRaw
        self.preferredThemeRaw = preferredThemeRaw
        self.preferredAppIconRaw = preferredAppIconRaw
        self.calendarLayoutRaw = calendarLayoutRaw
        self.firstDayOfWeekRaw = firstDayOfWeekRaw
        self.createdAt = createdAt
    }

    /// Increments the active streak counter and updates the longest streak record.
    public func recordStreakDay() {
        currentStreakDays = max(0, currentStreakDays) + 1
        longestStreakDays = max(longestStreakDays, currentStreakDays)
    }
}
