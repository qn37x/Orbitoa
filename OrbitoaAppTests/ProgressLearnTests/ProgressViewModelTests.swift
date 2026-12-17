import Foundation
import SwiftData
import XCTest

@testable import OrbitoaApp

final class ProgressViewModelTests: XCTestCase {
    @MainActor
    func testInitialStateAndRefreshUpdatesAndResetsMetrics() async {
        let viewModel = ProgressViewModel()
        XCTAssertEqual(viewModel.summary, ProgressSummaryMetrics())
        XCTAssertTrue(viewModel.weeklyStats.isEmpty)
        XCTAssertNil(viewModel.dominantMood)
        XCTAssertNil(viewModel.selectedTrophyForSheet)
        XCTAssertFalse(viewModel.isShowingMoodSheet)
        XCTAssertNil(viewModel.lastErrorMessage)

        let referenceDate = Date(timeIntervalSince1970: 1_700_000_000)
        let task = OrbitoaTask(title: "Done", isCompleted: true, completedAt: referenceDate)
        let session = FocusSessionRecord(taskTitle: "Focus", elapsedSeconds: 300, didComplete: true)
        let reflection = MoodReflection(mood: .focused, energyLevel: 4, createdAt: referenceDate)
        let trophy = TrophyRecord(kind: .ignition, progressCount: 1, isUnlocked: true, unlockedAt: referenceDate)
        let profile = UserProfile(currentStreakDays: 3)

        viewModel.refresh(
            tasks: [task],
            sessions: [session],
            reflections: [reflection],
            trophies: [trophy],
            profile: profile,
            referenceDate: referenceDate
        )
        XCTAssertEqual(viewModel.summary.completedTasksCount, 1)
        XCTAssertEqual(viewModel.summary.totalFocusMinutes, 5)
        XCTAssertEqual(viewModel.summary.currentStreakDays, 3)
        XCTAssertEqual(viewModel.weeklyStats.count, 7)
        XCTAssertEqual(viewModel.weeklyStats.last?.completedCount, 1)
        XCTAssertEqual(viewModel.dominantMood, .focused)

        viewModel.refresh(
            tasks: [],
            sessions: [],
            reflections: [],
            trophies: [],
            profile: nil,
            referenceDate: referenceDate
        )
        XCTAssertEqual(viewModel.summary, ProgressSummaryMetrics())
        XCTAssertEqual(viewModel.weeklyStats.count, 7)
        XCTAssertEqual(viewModel.weeklyStats.last?.completedCount, 0)
        XCTAssertNil(viewModel.dominantMood)
    }

    @MainActor
    func testLogMoodReflectionAdvancesExistingMindfulWeekAndPreservesUnlockDate() async throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let referenceDate = Date(timeIntervalSince1970: 1_700_000_000)
        try OrbitoaSeedStore.seedIfNeeded(in: context, referenceDate: referenceDate)

        let viewModel = ProgressViewModel()
        viewModel.isShowingMoodSheet = true

        let first = viewModel.logMoodReflection(
            mood: .grateful,
            energyLevel: 4,
            note: "  Took a calm walk outside.  ",
            in: context,
            at: referenceDate
        )
        XCTAssertEqual(first.mood, .grateful)
        XCTAssertEqual(first.energyLevel, 4)
        XCTAssertEqual(first.note, "Took a calm walk outside.")
        XCTAssertFalse(viewModel.isShowingMoodSheet)
        XCTAssertNil(viewModel.lastErrorMessage)

        var trophies = try context.fetch(FetchDescriptor<TrophyRecord>())
        var mindful = try XCTUnwrap(trophies.first(where: { $0.kind == .mindfulWeek }))
        XCTAssertEqual(mindful.progressCount, 1)
        XCTAssertFalse(mindful.isUnlocked)
        XCTAssertNil(mindful.unlockedAt)

        for step in 2...6 {
            viewModel.logMoodReflection(
                mood: .calm,
                energyLevel: 3,
                note: "Day \(step)",
                in: context,
                at: referenceDate.addingTimeInterval(TimeInterval(step * 60))
            )
        }
        mindful = try XCTUnwrap(
            try context.fetch(FetchDescriptor<TrophyRecord>()).first(where: { $0.kind == .mindfulWeek })
        )
        XCTAssertEqual(mindful.progressCount, 6)
        XCTAssertFalse(mindful.isUnlocked)
        XCTAssertNil(mindful.unlockedAt)

        let unlockDate = referenceDate.addingTimeInterval(7 * 60)
        viewModel.logMoodReflection(mood: .energized, energyLevel: 5, note: "Day 7", in: context, at: unlockDate)

        trophies = try context.fetch(FetchDescriptor<TrophyRecord>())
        let mindfulMatches = trophies.filter { $0.kind == .mindfulWeek }
        XCTAssertEqual(mindfulMatches.count, 1)
        mindful = try XCTUnwrap(mindfulMatches.first)
        XCTAssertEqual(mindful.progressCount, 7)
        XCTAssertTrue(mindful.isUnlocked)
        XCTAssertEqual(mindful.unlockedAt, unlockDate)

        viewModel.logMoodReflection(
            mood: .focused,
            energyLevel: 4,
            note: "Day 8",
            in: context,
            at: unlockDate.addingTimeInterval(120)
        )
        XCTAssertEqual(mindful.progressCount, 8)
        XCTAssertTrue(mindful.isUnlocked)
        XCTAssertEqual(mindful.unlockedAt, unlockDate)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<MoodReflection>()), 8)
    }

    @MainActor
    func testLogMoodReflectionWithoutMindfulWeekCreatesOneAndClampsEnergy() async throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        context.insert(TrophyRecord(kind: .ignition, progressCount: 1, isUnlocked: true))
        try context.save()

        let viewModel = ProgressViewModel()
        let neg = viewModel.logMoodReflection(mood: .tired, energyLevel: -5, note: " \n\t ", in: context)
        let zero = viewModel.logMoodReflection(mood: .tired, energyLevel: 0, note: "", in: context)
        let one = viewModel.logMoodReflection(mood: .tired, energyLevel: 1, note: "", in: context)
        let five = viewModel.logMoodReflection(mood: .energized, energyLevel: 5, note: "", in: context)
        let high = viewModel.logMoodReflection(mood: .energized, energyLevel: 99, note: "", in: context)

        XCTAssertEqual(neg.energyLevel, 1)
        XCTAssertEqual(neg.note, "")
        XCTAssertEqual(zero.energyLevel, 1)
        XCTAssertEqual(one.energyLevel, 1)
        XCTAssertEqual(five.energyLevel, 5)
        XCTAssertEqual(high.energyLevel, 5)

        let trophies = try context.fetch(FetchDescriptor<TrophyRecord>())
        XCTAssertEqual(trophies.count, 2)
        let mindful = try XCTUnwrap(trophies.first(where: { $0.kind == .mindfulWeek }))
        XCTAssertEqual(mindful.progressCount, 5)
        XCTAssertFalse(mindful.isUnlocked)
        XCTAssertNil(mindful.unlockedAt)
    }

    @MainActor
    func testUnlockTrophyTransitionsAndRejectsAlreadyUnlocked() async throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let unlockDate = Date(timeIntervalSince1970: 1_700_050_000)

        let viewModel = ProgressViewModel()
        let ignition = TrophyRecord(kind: .ignition, progressCount: 0, isUnlocked: false)
        let deepDiver = TrophyRecord(kind: .deepDiver, progressCount: 9, isUnlocked: false)
        context.insert(ignition)
        context.insert(deepDiver)
        try context.save()

        XCTAssertTrue(viewModel.unlockTrophy(ignition, in: context, at: unlockDate))
        XCTAssertTrue(ignition.isUnlocked)
        XCTAssertEqual(ignition.unlockedAt, unlockDate)
        XCTAssertEqual(ignition.progressCount, 1)
        XCTAssertNil(viewModel.lastErrorMessage)

        XCTAssertFalse(viewModel.unlockTrophy(ignition, in: context, at: unlockDate.addingTimeInterval(500)))
        XCTAssertEqual(ignition.unlockedAt, unlockDate)
        XCTAssertEqual(ignition.progressCount, 1)

        XCTAssertTrue(viewModel.unlockTrophy(deepDiver, in: context, at: unlockDate))
        XCTAssertTrue(deepDiver.isUnlocked)
        XCTAssertEqual(deepDiver.progressCount, 9)
        XCTAssertEqual(deepDiver.unlockedAt, unlockDate)
    }
}
