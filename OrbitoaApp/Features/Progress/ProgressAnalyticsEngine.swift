import Foundation

/// Aggregated progress metrics computed from tasks, focus sessions, mood logs, trophies, and profile.
public struct ProgressSummaryMetrics: Equatable, Sendable {
    public let completedTasksCount: Int
    public let totalTasksCount: Int
    public let completionRate: Double
    public let totalFocusMinutes: Int
    public let averageEnergyLevel: Double
    public let unlockedTrophyCount: Int
    public let totalTrophyCount: Int
    public let currentStreakDays: Int

    public init(
        completedTasksCount: Int = 0,
        totalTasksCount: Int = 0,
        completionRate: Double = 0.0,
        totalFocusMinutes: Int = 0,
        averageEnergyLevel: Double = 0.0,
        unlockedTrophyCount: Int = 0,
        totalTrophyCount: Int = 0,
        currentStreakDays: Int = 0
    ) {
        self.completedTasksCount = max(0, completedTasksCount)
        self.totalTasksCount = max(0, totalTasksCount)
        self.completionRate = min(max(completionRate, 0.0), 1.0)
        self.totalFocusMinutes = max(0, totalFocusMinutes)
        self.averageEnergyLevel = max(0.0, averageEnergyLevel)
        self.unlockedTrophyCount = max(0, unlockedTrophyCount)
        self.totalTrophyCount = max(0, totalTrophyCount)
        self.currentStreakDays = max(0, currentStreakDays)
    }
}

/// Daily bucket representing completed task volume for a single calendar day.
public struct ProgressDayStat: Identifiable, Equatable, Sendable {
    public let id: String
    public let label: String
    public let completedCount: Int
    public let date: Date

    public init(id: String, label: String, completedCount: Int, date: Date) {
        self.id = id
        self.label = label
        self.completedCount = max(0, completedCount)
        self.date = date
    }
}

/// Pure, deterministic analytics engine for Progress insights and mood trends.
public enum ProgressAnalyticsEngine {
    /// Computes overall summary metrics with safe division-by-zero guards for empty collections.
    public static func computeSummary(
        tasks: [OrbitoaTask],
        sessions: [FocusSessionRecord],
        reflections: [MoodReflection],
        trophies: [TrophyRecord],
        profile: UserProfile?
    ) -> ProgressSummaryMetrics {
        let totalTasks = tasks.count
        let completedTasks = tasks.filter(\.isCompleted).count
        let completionRate: Double = totalTasks > 0
            ? Double(completedTasks) / Double(totalTasks)
            : 0.0

        let totalSeconds = sessions.reduce(0) { partial, session in
            partial + max(0, session.elapsedSeconds)
        }
        let totalFocusMinutes = totalSeconds / 60

        let averageEnergy: Double
        if reflections.isEmpty {
            averageEnergy = 0.0
        } else {
            let energySum = reflections.reduce(0) { partial, reflection in
                partial + min(max(reflection.energyLevel, 1), 5)
            }
            averageEnergy = Double(energySum) / Double(reflections.count)
        }

        let unlockedCount = trophies.filter(\.isUnlocked).count
        let streakDays = max(0, profile?.currentStreakDays ?? 0)

        return ProgressSummaryMetrics(
            completedTasksCount: completedTasks,
            totalTasksCount: totalTasks,
            completionRate: completionRate,
            totalFocusMinutes: totalFocusMinutes,
            averageEnergyLevel: averageEnergy,
            unlockedTrophyCount: unlockedCount,
            totalTrophyCount: trophies.count,
            currentStreakDays: streakDays
        )
    }

    /// Returns 7 consecutive daily buckets ending on `referenceDate`'s day.
    public static func weeklyCompletionCounts(
        tasks: [OrbitoaTask],
        referenceDate: Date = Date(),
        calendar: Calendar = .current
    ) -> [ProgressDayStat] {
        let referenceDay = calendar.startOfDay(for: referenceDate)
        let completionDates: [Date] = tasks.compactMap { task in
            guard task.isCompleted else { return nil }
            return task.completedAt ?? task.scheduledDate
        }

        return (-6...0).map { dayOffset in
            let dayStart = calendar.date(byAdding: .day, value: dayOffset, to: referenceDay) ?? referenceDay
            let count = completionDates.filter { calendar.isDate($0, inSameDayAs: dayStart) }.count
            return ProgressDayStat(
                id: stableDayIdentifier(for: dayStart, calendar: calendar),
                label: shortWeekdayLabel(for: dayStart, calendar: calendar),
                completedCount: count,
                date: dayStart
            )
        }
    }

    /// Returns the most frequent mood, breaking ties by latest timestamp then `MoodKind.allCases` order.
    public static func dominantMood(from reflections: [MoodReflection]) -> MoodKind? {
        guard !reflections.isEmpty else {
            return nil
        }

        var counts: [MoodKind: Int] = [:]
        var latestDates: [MoodKind: Date] = [:]

        for reflection in reflections {
            let mood = reflection.mood
            counts[mood, default: 0] += 1
            if let existingDate = latestDates[mood] {
                if reflection.createdAt > existingDate {
                    latestDates[mood] = reflection.createdAt
                }
            } else {
                latestDates[mood] = reflection.createdAt
            }
        }

        let caseOrder = Dictionary(uniqueKeysWithValues: MoodKind.allCases.enumerated().map { ($1, $0) })

        return counts.keys.max { lhs, rhs in
            let lhsCount = counts[lhs, default: 0]
            let rhsCount = counts[rhs, default: 0]
            if lhsCount != rhsCount {
                return lhsCount < rhsCount
            }

            let lhsDate = latestDates[lhs] ?? .distantPast
            let rhsDate = latestDates[rhs] ?? .distantPast
            if lhsDate != rhsDate {
                return lhsDate < rhsDate
            }

            let lhsIndex = caseOrder[lhs, default: 0]
            let rhsIndex = caseOrder[rhs, default: 0]
            return lhsIndex > rhsIndex
        }
    }

    private static func stableDayIdentifier(for date: Date, calendar: Calendar) -> String {
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        let year = components.year ?? 1970
        let month = components.month ?? 1
        let day = components.day ?? 1
        return String(format: "%04d-%02d-%02d", year, month, day)
    }

    private static func shortWeekdayLabel(for date: Date, calendar: Calendar) -> String {
        let symbols = calendar.shortWeekdaySymbols
        guard !symbols.isEmpty else {
            return "-"
        }
        let weekday = calendar.component(.weekday, from: date)
        let index = min(max(weekday - 1, 0), symbols.count - 1)
        return symbols[index]
    }
}
