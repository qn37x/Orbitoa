import Foundation
import XCTest

@testable import OrbitoaApp

final class ProgressAndLearnTests: XCTestCase {
    func testAnalyticsEngineEmptyInputsGuardDivisionsByZeroAndClamping() {
        let defaultMetrics = ProgressSummaryMetrics()
        XCTAssertEqual(defaultMetrics.completedTasksCount, 0)
        XCTAssertEqual(defaultMetrics.totalTasksCount, 0)
        XCTAssertEqual(defaultMetrics.completionRate, 0.0, accuracy: 0.0001)
        XCTAssertEqual(defaultMetrics.totalFocusMinutes, 0)
        XCTAssertEqual(defaultMetrics.averageEnergyLevel, 0.0, accuracy: 0.0001)
        XCTAssertEqual(defaultMetrics.unlockedTrophyCount, 0)
        XCTAssertEqual(defaultMetrics.totalTrophyCount, 0)
        XCTAssertEqual(defaultMetrics.currentStreakDays, 0)

        let clampedLow = ProgressSummaryMetrics(
            completedTasksCount: -2,
            totalTasksCount: -5,
            completionRate: -0.5,
            totalFocusMinutes: -10,
            averageEnergyLevel: -1.5,
            unlockedTrophyCount: -1,
            totalTrophyCount: -3,
            currentStreakDays: -4
        )
        XCTAssertEqual(clampedLow.completedTasksCount, 0)
        XCTAssertEqual(clampedLow.totalTasksCount, 0)
        XCTAssertEqual(clampedLow.completionRate, 0.0, accuracy: 0.0001)
        XCTAssertEqual(clampedLow.totalFocusMinutes, 0)
        XCTAssertEqual(clampedLow.averageEnergyLevel, 0.0, accuracy: 0.0001)
        XCTAssertEqual(clampedLow.unlockedTrophyCount, 0)
        XCTAssertEqual(clampedLow.totalTrophyCount, 0)
        XCTAssertEqual(clampedLow.currentStreakDays, 0)

        let clampedHigh = ProgressSummaryMetrics(completionRate: 1.8)
        XCTAssertEqual(clampedHigh.completionRate, 1.0, accuracy: 0.0001)

        let referenceDate = Date(timeIntervalSince1970: 1_700_000_000)
        let clampedStat = ProgressDayStat(id: "2023-11-14", label: "Tue", completedCount: -3, date: referenceDate)
        XCTAssertEqual(clampedStat.completedCount, 0)

        let emptyMetrics = ProgressAnalyticsEngine.computeSummary(
            tasks: [],
            sessions: [],
            reflections: [],
            trophies: [],
            profile: nil
        )
        XCTAssertEqual(emptyMetrics, ProgressSummaryMetrics())

        let weekly = ProgressAnalyticsEngine.weeklyCompletionCounts(
            tasks: [],
            referenceDate: referenceDate,
            calendar: makeUTCCalendar()
        )
        XCTAssertEqual(weekly.count, 7)
        XCTAssertTrue(weekly.allSatisfy { $0.completedCount == 0 })
        XCTAssertTrue(weekly.allSatisfy { !$0.label.isEmpty && !$0.id.isEmpty })
        XCTAssertEqual(Set(weekly.map(\.id)).count, 7)
        XCTAssertNil(ProgressAnalyticsEngine.dominantMood(from: []))
    }

    func testAnalyticsEngineComputeSummaryZeroAndFullWithClampedInputs() {
        let referenceDate = Date(timeIntervalSince1970: 1_700_000_000)
        let zeroDoneTasks = [
            OrbitoaTask(title: "Open 1", isCompleted: false),
            OrbitoaTask(title: "Open 2", isCompleted: false)
        ]
        let zeroDoneMetrics = ProgressAnalyticsEngine.computeSummary(
            tasks: zeroDoneTasks,
            sessions: [FocusSessionRecord(taskTitle: "Sub-min", elapsedSeconds: 59, didComplete: true)],
            reflections: [MoodReflection(mood: .overwhelmed, energyLevel: 2, createdAt: referenceDate)],
            trophies: [TrophyRecord(kind: .ignition, isUnlocked: false)],
            profile: UserProfile(currentStreakDays: 0)
        )
        XCTAssertEqual(zeroDoneMetrics.completedTasksCount, 0)
        XCTAssertEqual(zeroDoneMetrics.totalTasksCount, 2)
        XCTAssertEqual(zeroDoneMetrics.completionRate, 0.0, accuracy: 0.0001)
        XCTAssertEqual(zeroDoneMetrics.totalFocusMinutes, 0)
        XCTAssertEqual(zeroDoneMetrics.averageEnergyLevel, 2.0, accuracy: 0.0001)
        XCTAssertEqual(zeroDoneMetrics.unlockedTrophyCount, 0)
        XCTAssertEqual(zeroDoneMetrics.totalTrophyCount, 1)
        XCTAssertEqual(zeroDoneMetrics.currentStreakDays, 0)

        let negativeStreakProfile = UserProfile(currentStreakDays: 1)
        negativeStreakProfile.currentStreakDays = -4
        let negativeSession = FocusSessionRecord(taskTitle: "Neg", elapsedSeconds: 60, didComplete: false)
        negativeSession.elapsedSeconds = -120
        let lowEnergy = MoodReflection(mood: .tired, energyLevel: 1, createdAt: referenceDate)
        lowEnergy.energyLevel = 0
        let highEnergy = MoodReflection(mood: .energized, energyLevel: 5, createdAt: referenceDate)
        highEnergy.energyLevel = 9

        let fullTasks = [
            OrbitoaTask(title: "Done 1", isCompleted: true, completedAt: referenceDate),
            OrbitoaTask(title: "Done 2", isCompleted: true, completedAt: referenceDate)
        ]
        let fullMetrics = ProgressAnalyticsEngine.computeSummary(
            tasks: fullTasks,
            sessions: [
                negativeSession,
                FocusSessionRecord(taskTitle: "Exact", elapsedSeconds: 119, didComplete: false),
                FocusSessionRecord(taskTitle: "Deep", elapsedSeconds: 1500, didComplete: true)
            ],
            reflections: [lowEnergy, highEnergy],
            trophies: [
                TrophyRecord(kind: .ignition, isUnlocked: true),
                TrophyRecord(kind: .earlyBird, isUnlocked: true)
            ],
            profile: negativeStreakProfile
        )
        XCTAssertEqual(fullMetrics.completedTasksCount, 2)
        XCTAssertEqual(fullMetrics.totalTasksCount, 2)
        XCTAssertEqual(fullMetrics.completionRate, 1.0, accuracy: 0.0001)
        XCTAssertEqual(fullMetrics.totalFocusMinutes, 26)
        XCTAssertEqual(fullMetrics.averageEnergyLevel, 3.0, accuracy: 0.0001)
        XCTAssertEqual(fullMetrics.unlockedTrophyCount, 2)
        XCTAssertEqual(fullMetrics.totalTrophyCount, 2)
        XCTAssertEqual(fullMetrics.currentStreakDays, 0)
    }

    func testAnalyticsEngineComputeSummaryPartialAndMixedCollections() {
        let referenceDate = Date(timeIntervalSince1970: 1_700_000_000)
        let tasks = [
            OrbitoaTask(title: "Done 1", isCompleted: true, completedAt: referenceDate),
            OrbitoaTask(title: "Done 2", isCompleted: true, completedAt: referenceDate),
            OrbitoaTask(title: "Open", isCompleted: false),
            OrbitoaTask(title: "Done 3", isCompleted: true)
        ]
        let sessions = [
            FocusSessionRecord(taskTitle: "A", elapsedSeconds: 1500, didComplete: true),
            FocusSessionRecord(taskTitle: "B", elapsedSeconds: 90, didComplete: false),
            FocusSessionRecord(taskTitle: "C", elapsedSeconds: 90, didComplete: true)
        ]
        let reflections = [
            MoodReflection(mood: .calm, energyLevel: 3),
            MoodReflection(mood: .focused, energyLevel: 4)
        ]
        let trophies = [
            TrophyRecord(kind: .ignition, isUnlocked: true),
            TrophyRecord(kind: .deepDiver, isUnlocked: false)
        ]
        let partialMetrics = ProgressAnalyticsEngine.computeSummary(
            tasks: tasks,
            sessions: sessions,
            reflections: reflections,
            trophies: trophies,
            profile: UserProfile(displayName: "Alex", currentStreakDays: 6, longestStreakDays: 10)
        )
        XCTAssertEqual(partialMetrics.completedTasksCount, 3)
        XCTAssertEqual(partialMetrics.totalTasksCount, 4)
        XCTAssertEqual(partialMetrics.completionRate, 0.75, accuracy: 0.0001)
        XCTAssertEqual(partialMetrics.totalFocusMinutes, 28)
        XCTAssertEqual(partialMetrics.averageEnergyLevel, 3.5, accuracy: 0.0001)
        XCTAssertEqual(partialMetrics.unlockedTrophyCount, 1)
        XCTAssertEqual(partialMetrics.totalTrophyCount, 2)
        XCTAssertEqual(partialMetrics.currentStreakDays, 6)
    }

    func testWeeklyCompletionCountsWindowBoundariesAndFallbackDates() {
        let calendar = makeUTCCalendar()
        let referenceDay = calendar.startOfDay(for: Date(timeIntervalSince1970: 1_700_000_000))
        let midDayReference = referenceDay.addingTimeInterval(15 * 3600)
        let sixDaysAgo = calendar.date(byAdding: .day, value: -6, to: referenceDay) ?? referenceDay
        let twoDaysAgo = calendar.date(byAdding: .day, value: -2, to: referenceDay) ?? referenceDay
        let sevenDaysAgo = calendar.date(byAdding: .day, value: -7, to: referenceDay) ?? referenceDay
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: referenceDay) ?? referenceDay

        let tasks = [
            OrbitoaTask(title: "Today 1", isCompleted: true, completedAt: referenceDay.addingTimeInterval(60)),
            OrbitoaTask(title: "Today 2", isCompleted: true, completedAt: referenceDay.addingTimeInterval(23 * 3600)),
            OrbitoaTask(
                title: "CompletedAt Overrides Scheduled",
                scheduledDate: twoDaysAgo,
                isCompleted: true,
                completedAt: referenceDay.addingTimeInterval(3600)
            ),
            OrbitoaTask(
                title: "Today Incomplete",
                scheduledDate: twoDaysAgo,
                isCompleted: false,
                completedAt: referenceDay
            ),
            OrbitoaTask(title: "Two Days Ago Scheduled", scheduledDate: twoDaysAgo, isCompleted: true),
            OrbitoaTask(title: "Six Days Ago", isCompleted: true, completedAt: sixDaysAgo),
            OrbitoaTask(title: "Too Old", isCompleted: true, completedAt: sevenDaysAgo),
            OrbitoaTask(title: "Future", isCompleted: true, completedAt: tomorrow),
            OrbitoaTask(title: "No Date", isCompleted: true)
        ]

        let stats = ProgressAnalyticsEngine.weeklyCompletionCounts(
            tasks: tasks,
            referenceDate: midDayReference,
            calendar: calendar
        )

        XCTAssertEqual(stats.count, 7)
        for offset in 0..<7 {
            let expectedDay = calendar.date(byAdding: .day, value: offset - 6, to: referenceDay) ?? referenceDay
            XCTAssertEqual(stats[offset].date, expectedDay)
        }
        XCTAssertEqual(stats.map(\.completedCount), [1, 0, 0, 0, 1, 0, 3])
        XCTAssertEqual(stats.map(\.completedCount).reduce(0, +), 5)
        XCTAssertEqual(stats[0].id.count, 10)
        XCTAssertNotEqual(stats[0].id, stats[6].id)
        XCTAssertNotEqual(stats[0].label, stats[6].label)
    }

    func testDominantMoodSingleClearWinnerAndDeterministicTies() {
        let baseDate = Date(timeIntervalSince1970: 1_700_000_000)

        let singleSet = [MoodReflection(mood: .overwhelmed, createdAt: baseDate)]
        XCTAssertEqual(ProgressAnalyticsEngine.dominantMood(from: singleSet), .overwhelmed)

        let countBeatsNewerTimestamp = [
            MoodReflection(mood: .calm, createdAt: baseDate),
            MoodReflection(mood: .calm, createdAt: baseDate.addingTimeInterval(10)),
            MoodReflection(mood: .energized, createdAt: baseDate.addingTimeInterval(500))
        ]
        XCTAssertEqual(ProgressAnalyticsEngine.dominantMood(from: countBeatsNewerTimestamp), .calm)

        let timestampTieBeatsEnumOrder = [
            MoodReflection(mood: .calm, createdAt: baseDate),
            MoodReflection(mood: .tired, createdAt: baseDate.addingTimeInterval(300))
        ]
        XCTAssertEqual(ProgressAnalyticsEngine.dominantMood(from: timestampTieBeatsEnumOrder), .tired)

        let multiCountTimestampTie = [
            MoodReflection(mood: .calm, createdAt: baseDate),
            MoodReflection(mood: .calm, createdAt: baseDate.addingTimeInterval(10)),
            MoodReflection(mood: .grateful, createdAt: baseDate.addingTimeInterval(5)),
            MoodReflection(mood: .grateful, createdAt: baseDate.addingTimeInterval(300))
        ]
        XCTAssertEqual(ProgressAnalyticsEngine.dominantMood(from: multiCountTimestampTie), .grateful)

        let exactTieReversed = [
            MoodReflection(mood: .tired, createdAt: baseDate),
            MoodReflection(mood: .calm, createdAt: baseDate)
        ]
        XCTAssertEqual(ProgressAnalyticsEngine.dominantMood(from: exactTieReversed), .calm)

        let exactTieOrdered = [
            MoodReflection(mood: .calm, createdAt: baseDate),
            MoodReflection(mood: .tired, createdAt: baseDate)
        ]
        XCTAssertEqual(ProgressAnalyticsEngine.dominantMood(from: exactTieOrdered), .calm)

        let exactTieMidCases = [
            MoodReflection(mood: .grateful, createdAt: baseDate),
            MoodReflection(mood: .focused, createdAt: baseDate)
        ]
        XCTAssertEqual(ProgressAnalyticsEngine.dominantMood(from: exactTieMidCases), .focused)
    }

    private func makeUTCCalendar() -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        calendar.locale = Locale(identifier: "en_US_POSIX")
        return calendar
    }
}
