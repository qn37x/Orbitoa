import Foundation
import SwiftData
import SwiftUI
import XCTest

@testable import OrbitoaApp

final class ProgressViewModelTests: XCTestCase {
    @MainActor
    func testInitialStateAndRefreshUpdatesAndResetsMetrics() async {
        let viewModel = ProgressViewModel()
        XCTAssertEqual(viewModel.summary, ProgressSummaryMetrics())
        XCTAssertTrue(viewModel.weeklyStats.isEmpty)
        XCTAssertNil(viewModel.dominantMood)
        XCTAssertFalse(viewModel.isShowingMoodSheet)
        XCTAssertNil(viewModel.lastErrorMessage)

        let referenceDate = Date(timeIntervalSince1970: 1_700_000_000)
        let task = OrbitoaTask(title: "Done", isCompleted: true, completedAt: referenceDate)
        let session = FocusSessionRecord(taskTitle: "Focus", elapsedSeconds: 300, didComplete: true)
        let reflection = MoodReflection(mood: .focused, energyLevel: 4, createdAt: referenceDate)
        let profile = UserProfile(currentStreakDays: 3)

        viewModel.refresh(
            tasks: [task],
            sessions: [session],
            reflections: [reflection],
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
            profile: nil,
            referenceDate: referenceDate
        )
        XCTAssertEqual(viewModel.summary, ProgressSummaryMetrics())
        XCTAssertEqual(viewModel.weeklyStats.count, 7)
        XCTAssertEqual(viewModel.weeklyStats.last?.completedCount, 0)
        XCTAssertNil(viewModel.dominantMood)
    }

    @MainActor
    func testLogMoodReflectionPersistsTrimmedNoteAndClampsEnergy() async throws {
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
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<MoodReflection>()), 6)
    }

    @MainActor
    func testProgressViewsInstantiateCleanly() async {
        let viewModel = ProgressViewModel()
        let hub = ProgressHubView(viewModel: viewModel, onOpenSettings: {})
        let hero = ProgressStreakHeroCard(currentStreakDays: 4, longestStreakDays: 7)
        let stat = ProgressDayStat(id: "mon", label: "Mon", completedCount: 2, date: Date(timeIntervalSince1970: 1_700_000_000))
        let bars = ProgressWeeklyBarsCard(stats: [stat], completedCount: 2, totalCount: 3, completionRate: 0.67)
        let tile = ProgressSummaryTileCard(
            icon: "timer",
            badgeColor: .sky,
            title: "Focus",
            valueText: "25m",
            detailText: "1 session"
        )
        let moodSheet = ProgressMoodSheetView(initialMood: .focused, onSave: { _, _, _ in })

        XCTAssertNotNil(hub.body)
        XCTAssertNotNil(hero.body)
        XCTAssertNotNil(bars.body)
        XCTAssertNotNil(tile.body)
        XCTAssertNotNil(moodSheet.body)
    }
}
