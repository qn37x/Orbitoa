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

/// Observable ViewModel driving App Settings and local workspace export/reset.
@Observable
@MainActor
public final class SettingsViewModel {
    public var statusMessage: String?
    public var errorMessage: String?
    public var isShowingResetConfirmation: Bool = false
    public var activeSheet: SettingsActiveSheet?
    public private(set) var lastExportJSON: String?

    public init() {}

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
            NebliiHaptics.error()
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
        NebliiHaptics.setEnabled(enabled)
        if enabled {
            NebliiHaptics.success()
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

    /// Produces a deterministic, non-secret JSON summary of counts, planning style, and streak.
    public func exportLocalSummaryJSON(
        profile: UserProfile?,
        tasks: [NebliiTask],
        routines: [RoutineTemplate]
    ) -> String {
        let summary = LocalWorkspaceSummaryExport(
            displayName: profile?.displayName ?? "Neblii Friend",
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

    /// Resets and re-seeds the demo workspace cleanly via `NebliiSeedStore`.
    @discardableResult
    public func resetDemoWorkspace(in context: ModelContext, referenceDate: Date = Date()) -> Bool {
        do {
            try NebliiSeedStore.resetAllData(in: context)
            try NebliiSeedStore.seedIfNeeded(in: context, referenceDate: referenceDate)
            errorMessage = nil
            statusMessage = "Demo workspace reset to defaults."
            NebliiHaptics.warning()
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
