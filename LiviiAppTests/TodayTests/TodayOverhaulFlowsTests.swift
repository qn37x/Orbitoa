import Foundation
import SwiftData
import SwiftUI
import XCTest

@testable import LiviiApp

final class TodayOverhaulFlowsTests: XCTestCase {
    private func makeUTCGregorianCalendar() -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        calendar.firstWeekday = 2
        calendar.locale = Locale(identifier: "en_US_POSIX")
        return calendar
    }

    @MainActor
    func testBulkMoveTasksToTomorrowPreservesTimeAndUpdatesStatus() throws {
        let calendar = makeUTCGregorianCalendar()
        let today = calendar.date(
            from: DateComponents(timeZone: calendar.timeZone, year: 2026, month: 12, day: 18, hour: 9)
        ) ?? Date()
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: today)) ?? today

        let container = try LiviiModelContainerFactory.makeContainer(inMemory: true)
        let context = ModelContext(container)

        let taskA = LiviiTask(
            title: "Morning review",
            section: .morning,
            scheduledDate: calendar.startOfDay(for: today),
            startTime: today
        )
        let taskB = LiviiTask(
            title: "Do laundry",
            section: .anytime,
            scheduledDate: calendar.startOfDay(for: today)
        )
        context.insert(taskA)
        context.insert(taskB)
        try context.save()

        let viewModel = TodayPlannerViewModel(selectedDate: today, calendar: calendar)
        let movedCount = viewModel.moveTasks([taskA, taskB], toDate: tomorrow, section: nil, in: context)

        XCTAssertEqual(movedCount, 2)
        XCTAssertEqual(viewModel.statusMessage, "Moved 2 tasks")
        XCTAssertTrue(calendar.isDate(taskA.scheduledDate ?? .distantPast, inSameDayAs: tomorrow))
        XCTAssertEqual(calendar.component(.hour, from: taskA.startTime ?? .distantPast), 9)
        XCTAssertTrue(calendar.isDate(taskB.scheduledDate ?? .distantPast, inSameDayAs: tomorrow))
        XCTAssertNil(taskB.startTime)
    }

    func testMoodCheckInSevenStepScaleMapsCleanly() {
        XCTAssertEqual(MoodCheckInStep.allCases.count, 7)
        XCTAssertEqual(MoodCheckInStep.veryUnpleasant.title, "Very Unpleasant")
        XCTAssertEqual(MoodCheckInStep.neutral.title, "Neutral")
        XCTAssertEqual(MoodCheckInStep.veryPleasant.title, "Very Pleasant")
        XCTAssertEqual(MoodCheckInStep.veryUnpleasant.mappedEnergyLevel, 1)
        XCTAssertEqual(MoodCheckInStep.neutral.mappedEnergyLevel, 3)
        XCTAssertEqual(MoodCheckInStep.veryPleasant.mappedEnergyLevel, 5)
        XCTAssertEqual(MoodCheckInStep.from(moodKind: .calm), .neutral)
        let assetNames = MoodCheckInStep.allCases.map(\.mascotAssetName)
        XCTAssertEqual(Set(assetNames).count, 7)
        XCTAssertEqual(MoodCheckInStep.veryUnpleasant.mascotAssetName, "LiviiMood_veryUnpleasant")
        XCTAssertEqual(MoodCheckInStep.neutral.mascotAssetName, "LiviiMascot_idle")
        XCTAssertEqual(MoodCheckInStep.veryPleasant.mascotAssetName, "LiviiMood_veryPleasant")
    }

    func testRepeatRulesAndNoonSectionParity() {
        XCTAssertEqual(TaskRepeatRule.allCases.count, 9)
        XCTAssertEqual(TaskRepeatRule.none.quickAddLabel, "NO")
        XCTAssertEqual(TaskRepeatRule.daily.quickAddLabel, "DAILY")
        XCTAssertEqual(TimeOfDaySection.day.calendarDisplayTitle, "NOON")
        XCTAssertEqual(TimeOfDaySection.day.menuTitle, "Noon")
    }

    @MainActor
    func testExploreRoutinesCatalogHasCuratedItems() {
        let catalog = ExploreRoutinesSheetView.catalog
        XCTAssertFalse(catalog.isEmpty)
        XCTAssertTrue(catalog.allSatisfy { !$0.steps.isEmpty && $0.durationMinutes > 0 })
    }
}
