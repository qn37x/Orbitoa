import Foundation
import Observation
import SwiftData

/// Safe non-secret JSON summary exported from local workspace state.
public struct LocalWorkspaceSummaryExport: Codable, Equatable, Sendable {
    public let schemaVersion: Int
    public let displayName: String
    public let planningStyle: String
    public let appearance: String
    public let currentStreakDays: Int
    public let longestStreakDays: Int
    public let totalTasks: Int
    public let completedTasks: Int
    public let totalRoutines: Int
    public let activeRoutines: Int

    public init(
        schemaVersion: Int = 1,
        displayName: String,
        planningStyle: String,
        appearance: String,
        currentStreakDays: Int,
        longestStreakDays: Int,
        totalTasks: Int,
        completedTasks: Int,
        totalRoutines: Int,
        activeRoutines: Int
    ) {
        self.schemaVersion = schemaVersion
        self.displayName = displayName
        self.planningStyle = planningStyle
        self.appearance = appearance
        self.currentStreakDays = currentStreakDays
        self.longestStreakDays = longestStreakDays
        self.totalTasks = totalTasks
        self.completedTasks = completedTasks
        self.totalRoutines = totalRoutines
        self.activeRoutines = activeRoutines
    }
}

/// Observable ViewModel driving App Settings, Desktop Companion pairing, and local workspace export/reset.
@Observable
@MainActor
public final class SettingsViewModel {
    public var desktopSession: DesktopPairingSession
    public var pairingCodeInput: String = ""
    public var statusMessage: String?
    public var errorMessage: String?
    public var isShowingResetConfirmation: Bool = false
    public var activeSheet: SettingsActiveSheet?
    public private(set) var lastExportJSON: String?

    public init(now: Date = Date(), initialSession: DesktopPairingSession? = nil) {
        self.desktopSession = initialSession ?? DesktopPairingEngine.makeSession(now: now)
    }

    /// Validates and saves an updated display name onto `profile`.
    @discardableResult
    public func updateDisplayName(
        _ name: String,
        profile: UserProfile,
        in context: ModelContext
    ) -> Bool {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            errorMessage = "Display name cannot be empty."
            OrbitoaHaptics.error()
            return false
        }
        let limited = String(trimmed.prefix(60))
        profile.displayName = limited
        return persistChanges(in: context, status: "Display name saved.")
    }

    /// Updates the user's preferred planning style.
    public func updatePlanningStyle(
        _ style: PlanningStyle,
        profile: UserProfile,
        in context: ModelContext
    ) {
        profile.planningStyle = style
        persistChanges(in: context, status: "Planning style set to \(style.title).")
    }

    /// Updates the user's preferred color scheme appearance.
    public func updateAppearance(
        _ appearance: AppAppearancePreference,
        profile: UserProfile,
        in context: ModelContext
    ) {
        profile.preferredAppearanceRaw = appearance.rawValue
        persistChanges(in: context, status: "Appearance set to \(appearance.displayName).")
    }

    /// Updates whether the timeline formats times in 24-hour clock format.
    public func updateUse24HourClock(
        _ enabled: Bool,
        profile: UserProfile,
        in context: ModelContext
    ) {
        profile.use24HourClock = enabled
        persistChanges(in: context, status: enabled ? "24-hour clock enabled." : "12-hour clock enabled.")
    }

    /// Updates notification reminder preference.
    public func updateNotificationsEnabled(
        _ enabled: Bool,
        profile: UserProfile,
        in context: ModelContext
    ) {
        profile.notificationsEnabled = enabled
        persistChanges(in: context, status: enabled ? "Reminders enabled." : "Reminders paused.")
    }

    /// Updates haptic feedback preference and emits an immediate confirmation haptic when enabled.
    public func updateHapticsEnabled(
        _ enabled: Bool,
        profile: UserProfile,
        in context: ModelContext
    ) {
        profile.hapticsEnabled = enabled
        OrbitoaHaptics.setEnabled(enabled)
        if enabled {
            OrbitoaHaptics.success()
        }
        persistChanges(in: context, status: enabled ? "Haptics enabled." : "Haptics turned off.")
    }

    /// Updates default focus session soundscape.
    public func updatePreferredSoundscape(
        _ soundscape: SoundscapeKind,
        profile: UserProfile,
        in context: ModelContext
    ) {
        profile.preferredSoundscape = soundscape
        persistChanges(in: context, status: "Default soundscape set to \(soundscape.displayName).")
    }

    /// Generates a fresh 15-minute desktop pairing code and URL.
    public func generateDesktopPairingSession(now: Date = Date()) {
        desktopSession = DesktopPairingEngine.makeSession(now: now)
        errorMessage = nil
        statusMessage = "Generated new pairing code \(desktopSession.code)."
    }

    /// Normalizes and verifies a manually entered code against the active desktop pairing session.
    @discardableResult
    public func verifyEnteredPairingCode(_ rawCode: String, at date: Date = Date()) -> Bool {
        let normalized = DesktopPairingEngine.normalizeCode(rawCode)
        guard DesktopPairingEngine.isValidCode(normalized) else {
            errorMessage = "Enter a valid 6-character code (for example, ABC-234)."
            return false
        }
        guard !desktopSession.isExpired(at: date) else {
            errorMessage = "This pairing code has expired. Generate a new code to continue."
            return false
        }
        guard normalized == desktopSession.code else {
            errorMessage = "Code does not match your active desktop session."
            return false
        }
        pairingCodeInput = normalized
        errorMessage = nil
        statusMessage = "Desktop session verified (\(normalized))."
        return true
    }

    /// Produces a deterministic, non-secret JSON summary of counts, planning style, and streak.
    public func exportLocalSummaryJSON(
        profile: UserProfile?,
        tasks: [OrbitoaTask],
        routines: [RoutineTemplate]
    ) -> String {
        let summary = LocalWorkspaceSummaryExport(
            displayName: profile?.displayName ?? "Orbitoa Friend",
            planningStyle: (profile?.planningStyle ?? .hybridVisual).rawValue,
            appearance: AppAppearancePreference(
                rawPreference: profile?.preferredAppearanceRaw ?? "system"
            ).rawValue,
            currentStreakDays: profile?.currentStreakDays ?? 0,
            longestStreakDays: profile?.longestStreakDays ?? 0,
            totalTasks: tasks.count,
            completedTasks: tasks.filter(\.isCompleted).count,
            totalRoutines: routines.count,
            activeRoutines: routines.filter(\.isActive).count
        )

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(summary),
              let json = String(data: data, encoding: .utf8) else {
            errorMessage = "Unable to generate local summary export."
            return "{}"
        }
        lastExportJSON = json
        errorMessage = nil
        statusMessage = "Exported local workspace summary JSON."
        return json
    }

    /// Resets and re-seeds the demo workspace cleanly via `OrbitoaSeedStore`.
    @discardableResult
    public func resetDemoWorkspace(in context: ModelContext, referenceDate: Date = Date()) -> Bool {
        do {
            try OrbitoaSeedStore.resetAllData(in: context)
            try OrbitoaSeedStore.seedIfNeeded(in: context, referenceDate: referenceDate)
            errorMessage = nil
            statusMessage = "Demo workspace reset to defaults."
            OrbitoaHaptics.warning()
            return true
        } catch {
            errorMessage = "Couldn't reset demo data: \(error.localizedDescription)"
            return false
        }
    }

    @discardableResult
    func persistChanges(in context: ModelContext, status: String) -> Bool {
        do {
            try context.save()
            errorMessage = nil
            statusMessage = status
            return true
        } catch {
            errorMessage = "Couldn't save your setting right now."
            return false
        }
    }
}
