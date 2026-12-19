import Foundation
import Observation
import SwiftData

/// Observable coordinator for Progress analytics and mood logging.
@Observable
@MainActor
public final class ProgressViewModel {
    public private(set) var summary: ProgressSummaryMetrics
    public private(set) var weeklyStats: [ProgressDayStat]
    public private(set) var dominantMood: MoodKind?
    public var isShowingMoodSheet: Bool
    public private(set) var lastErrorMessage: String?

    public init(
        summary: ProgressSummaryMetrics = ProgressSummaryMetrics(),
        weeklyStats: [ProgressDayStat] = [],
        dominantMood: MoodKind? = nil,
        isShowingMoodSheet: Bool = false
    ) {
        self.summary = summary
        self.weeklyStats = weeklyStats
        self.dominantMood = dominantMood
        self.isShowingMoodSheet = isShowingMoodSheet
        self.lastErrorMessage = nil
    }

    /// Recomputes summary metrics, 7-day completion buckets, and dominant mood from persisted records.
    public func refresh(
        tasks: [OrbitoaTask],
        sessions: [FocusSessionRecord],
        reflections: [MoodReflection],
        profile: UserProfile?,
        referenceDate: Date = Date(),
        calendar: Calendar = .current
    ) {
        summary = ProgressAnalyticsEngine.computeSummary(
            tasks: tasks,
            sessions: sessions,
            reflections: reflections,
            profile: profile
        )
        weeklyStats = ProgressAnalyticsEngine.weeklyCompletionCounts(
            tasks: tasks,
            referenceDate: referenceDate,
            calendar: calendar
        )
        dominantMood = ProgressAnalyticsEngine.dominantMood(from: reflections)
    }

    /// Persists a `MoodReflection` and closes the mood sheet.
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
            try context.save()
            lastErrorMessage = nil
        } catch {
            lastErrorMessage = error.localizedDescription
        }

        isShowingMoodSheet = false
        return reflection
    }
}
