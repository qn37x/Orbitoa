import Foundation
import Observation
import SwiftData

/// Observable coordinator for Progress analytics, mood logging, and trophy unlock ceremonies.
@Observable
@MainActor
public final class ProgressViewModel {
    public private(set) var summary: ProgressSummaryMetrics
    public private(set) var weeklyStats: [ProgressDayStat]
    public private(set) var dominantMood: MoodKind?
    public var selectedTrophyForSheet: TrophyRecord?
    public var isShowingMoodSheet: Bool
    public private(set) var lastErrorMessage: String?

    public init(
        summary: ProgressSummaryMetrics = ProgressSummaryMetrics(),
        weeklyStats: [ProgressDayStat] = [],
        dominantMood: MoodKind? = nil,
        selectedTrophyForSheet: TrophyRecord? = nil,
        isShowingMoodSheet: Bool = false
    ) {
        self.summary = summary
        self.weeklyStats = weeklyStats
        self.dominantMood = dominantMood
        self.selectedTrophyForSheet = selectedTrophyForSheet
        self.isShowingMoodSheet = isShowingMoodSheet
        self.lastErrorMessage = nil
    }

    /// Recomputes summary metrics, 7-day completion buckets, and dominant mood from persisted records.
    public func refresh(
        tasks: [OrbitoaTask],
        sessions: [FocusSessionRecord],
        reflections: [MoodReflection],
        trophies: [TrophyRecord],
        profile: UserProfile?,
        referenceDate: Date = Date(),
        calendar: Calendar = .current
    ) {
        summary = ProgressAnalyticsEngine.computeSummary(
            tasks: tasks,
            sessions: sessions,
            reflections: reflections,
            trophies: trophies,
            profile: profile
        )
        weeklyStats = ProgressAnalyticsEngine.weeklyCompletionCounts(
            tasks: tasks,
            referenceDate: referenceDate,
            calendar: calendar
        )
        dominantMood = ProgressAnalyticsEngine.dominantMood(from: reflections)
    }

    /// Persists a `MoodReflection`, advances the `mindfulWeek` trophy, and closes the mood sheet.
    @discardableResult
    public func logMoodReflection(
        mood: MoodKind,
        energyLevel: Int,
        note: String,
        in context: ModelContext,
        at date: Date = Date()
    ) -> MoodReflection {
        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        let reflection = MoodReflection(
            mood: mood,
            energyLevel: energyLevel,
            note: trimmedNote,
            createdAt: date
        )
        context.insert(reflection)

        do {
            let trophies = try context.fetch(FetchDescriptor<TrophyRecord>())
            if let mindfulTrophy = trophies.first(where: { $0.kind == .mindfulWeek }) {
                mindfulTrophy.incrementProgress(by: 1, at: date)
            } else {
                let mindfulTrophy = TrophyRecord(kind: .mindfulWeek, progressCount: 0, isUnlocked: false)
                context.insert(mindfulTrophy)
                mindfulTrophy.incrementProgress(by: 1, at: date)
            }
            try context.save()
            lastErrorMessage = nil
        } catch {
            lastErrorMessage = error.localizedDescription
        }

        isShowingMoodSheet = false
        return reflection
    }

    /// Transitions a locked trophy to unlocked and persists the unlock timestamp.
    @discardableResult
    public func unlockTrophy(
        _ trophy: TrophyRecord,
        in context: ModelContext,
        at date: Date = Date()
    ) -> Bool {
        guard !trophy.isUnlocked else {
            return false
        }

        let previousProgressCount = trophy.progressCount
        let previousIsUnlocked = trophy.isUnlocked
        let previousUnlockedAt = trophy.unlockedAt

        trophy.progressCount = max(trophy.progressCount, trophy.kind.unlockRequirement)
        trophy.isUnlocked = true
        trophy.unlockedAt = trophy.unlockedAt ?? date

        do {
            try context.save()
            lastErrorMessage = nil
            return true
        } catch {
            trophy.progressCount = previousProgressCount
            trophy.isUnlocked = previousIsUnlocked
            trophy.unlockedAt = previousUnlockedAt
            lastErrorMessage = error.localizedDescription
            return false
        }
    }

    /// Returns the higher of stored trophy progress or live activity counts for display and readiness.
    public func effectiveProgressCount(
        for trophy: TrophyRecord,
        tasks: [OrbitoaTask],
        sessions: [FocusSessionRecord],
        reflections: [MoodReflection]
    ) -> Int {
        let derived: Int
        switch trophy.kind {
        case .ignition:
            derived = tasks.filter(\.isCompleted).count
        case .deepDiver:
            derived = sessions.filter(\.didComplete).count
        case .mindfulWeek:
            derived = reflections.count
        case .brainDumper:
            derived = tasks.filter { $0.section == .anytime }.count
        case .earlyBird:
            derived = tasks.filter { $0.isCompleted && $0.section == .morning }.count
        case .routineMaster, .calendarPro, .steadyFlame:
            derived = 0
        }
        return max(trophy.progressCount, derived)
    }

    /// Indicates whether a locked trophy has met its unlock threshold and is ready for Slide-to-Unlock.
    public func isTrophyUnlockReady(
        _ trophy: TrophyRecord,
        tasks: [OrbitoaTask],
        sessions: [FocusSessionRecord],
        reflections: [MoodReflection]
    ) -> Bool {
        guard !trophy.isUnlocked else {
            return false
        }
        let progress = effectiveProgressCount(
            for: trophy,
            tasks: tasks,
            sessions: sessions,
            reflections: reflections
        )
        return progress >= trophy.kind.unlockRequirement
    }
}
