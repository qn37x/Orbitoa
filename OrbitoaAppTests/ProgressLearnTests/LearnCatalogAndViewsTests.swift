import Foundation
import SwiftUI
import XCTest

@testable import OrbitoaApp

final class LearnCatalogAndViewsTests: XCTestCase {
    func testLearnTopicCategoryMetadataAndLessonClamping() {
        let categories = LearnTopicCategory.allCases
        XCTAssertEqual(categories.count, 4)

        XCTAssertEqual(LearnTopicCategory.timeBlocking.id, "timeBlocking")
        XCTAssertEqual(LearnTopicCategory.timeBlocking.displayTitle, "Time Blocking")
        XCTAssertEqual(LearnTopicCategory.timeBlocking.systemImage, "calendar.badge.clock")
        XCTAssertEqual(LearnTopicCategory.timeBlocking.badgeColor, .lavender)

        XCTAssertEqual(LearnTopicCategory.executiveFunction.id, "executiveFunction")
        XCTAssertEqual(LearnTopicCategory.executiveFunction.displayTitle, "Executive Function")
        XCTAssertEqual(LearnTopicCategory.executiveFunction.systemImage, "brain.head.profile")
        XCTAssertEqual(LearnTopicCategory.executiveFunction.badgeColor, .sky)

        XCTAssertEqual(LearnTopicCategory.focusHabits.id, "focusHabits")
        XCTAssertEqual(LearnTopicCategory.focusHabits.displayTitle, "Focus Habits")
        XCTAssertEqual(LearnTopicCategory.focusHabits.systemImage, "headphones")
        XCTAssertEqual(LearnTopicCategory.focusHabits.badgeColor, .mint)

        XCTAssertEqual(LearnTopicCategory.emotionalCare.id, "emotionalCare")
        XCTAssertEqual(LearnTopicCategory.emotionalCare.displayTitle, "Emotional Care")
        XCTAssertEqual(LearnTopicCategory.emotionalCare.systemImage, "heart.text.square")
        XCTAssertEqual(LearnTopicCategory.emotionalCare.badgeColor, .peach)

        let zeroMinutes = LearnLesson(
            id: UUID(),
            title: "Zero",
            subtitle: "Sub",
            emoji: "✨",
            badgeColor: .mint,
            category: .focusHabits,
            readMinutes: 0,
            takeaways: ["One"],
            bodyParagraphs: ["Body"]
        )
        let negativeMinutes = LearnLesson(
            id: UUID(),
            title: "Neg",
            subtitle: "Sub",
            emoji: "✨",
            badgeColor: .mint,
            category: .focusHabits,
            readMinutes: -4,
            takeaways: ["One"],
            bodyParagraphs: ["Body"]
        )
        let normalMinutes = LearnLesson(
            id: UUID(),
            title: "Norm",
            subtitle: "Sub",
            emoji: "✨",
            badgeColor: .mint,
            category: .focusHabits,
            readMinutes: 4,
            takeaways: ["One"],
            bodyParagraphs: ["Body"]
        )
        XCTAssertEqual(zeroMinutes.readMinutes, 1)
        XCTAssertEqual(negativeMinutes.readMinutes, 1)
        XCTAssertEqual(normalMinutes.readMinutes, 4)
    }

    func testLearnCatalogDeterministicUUIDsLookupAndCategoryFilters() {
        let allLessons = LearnCatalog.allLessons
        XCTAssertEqual(allLessons.count, 6)
        XCTAssertEqual(Set(allLessons.map(\.id)).count, 6)

        let expectedIDs = [
            UUID(uuidString: "11111111-1111-4111-8111-000000000001"),
            UUID(uuidString: "11111111-1111-4111-8111-000000000002"),
            UUID(uuidString: "11111111-1111-4111-8111-000000000003"),
            UUID(uuidString: "11111111-1111-4111-8111-000000000004"),
            UUID(uuidString: "11111111-1111-4111-8111-000000000005"),
            UUID(uuidString: "11111111-1111-4111-8111-000000000006")
        ].compactMap { $0 }
        XCTAssertEqual(allLessons.map(\.id), expectedIDs)
        XCTAssertEqual(LearnCatalog.lessons(in: nil), allLessons)

        XCTAssertEqual(LearnCatalog.lessons(in: .timeBlocking).count, 1)
        XCTAssertEqual(LearnCatalog.lessons(in: .executiveFunction).count, 2)
        XCTAssertEqual(LearnCatalog.lessons(in: .focusHabits).count, 2)
        XCTAssertEqual(LearnCatalog.lessons(in: .emotionalCare).count, 1)

        for category in LearnTopicCategory.allCases {
            let filtered = LearnCatalog.lessons(in: category)
            XCTAssertFalse(filtered.isEmpty)
            XCTAssertTrue(filtered.allSatisfy { $0.category == category })
        }

        for lesson in allLessons {
            XCTAssertFalse(lesson.title.isEmpty)
            XCTAssertFalse(lesson.subtitle.isEmpty)
            XCTAssertFalse(lesson.emoji.isEmpty)
            XCTAssertGreaterThan(lesson.readMinutes, 0)
            XCTAssertFalse(lesson.takeaways.isEmpty)
            XCTAssertFalse(lesson.bodyParagraphs.isEmpty)
            XCTAssertEqual(LearnCatalog.lesson(for: lesson.id), lesson)
        }

        XCTAssertNil(LearnCatalog.lesson(for: UUID()))
    }

    func testLearnReadProgressCodecRoundTripAndEdgeCases() {
        XCTAssertEqual(LearnReadProgressCodec.encodeIDs([]), "")
        XCTAssertTrue(LearnReadProgressCodec.decodeIDs(from: "").isEmpty)
        XCTAssertTrue(LearnReadProgressCodec.decodeIDs(from: "not-a-uuid").isEmpty)
        XCTAssertTrue(LearnReadProgressCodec.decodeIDs(from: ",,, ,1234").isEmpty)

        let first = LearnCatalog.allLessons[0].id
        let second = LearnCatalog.allLessons[1].id

        XCTAssertEqual(LearnReadProgressCodec.encodeIDs([first]), first.uuidString)
        XCTAssertEqual(LearnReadProgressCodec.decodeIDs(from: first.uuidString), [first])
        XCTAssertEqual(LearnReadProgressCodec.decodeIDs(from: first.uuidString.lowercased()), [first])

        let encodedOrderA = LearnReadProgressCodec.encodeIDs([second, first])
        let encodedOrderB = LearnReadProgressCodec.encodeIDs([first, second])
        XCTAssertEqual(encodedOrderA, encodedOrderB)
        XCTAssertEqual(encodedOrderA, "\(first.uuidString),\(second.uuidString)")
        XCTAssertEqual(LearnReadProgressCodec.decodeIDs(from: encodedOrderA), [first, second])

        let dirtyPayload = ",\(first.uuidString),not-a-uuid,,\(first.uuidString),\(second.uuidString),"
        XCTAssertEqual(LearnReadProgressCodec.decodeIDs(from: dirtyPayload), [first, second])
    }

    @MainActor
    func testProgressAndLearnViewsInstantiateCleanly() async {
        let lockedOrb = ProgressTrophyOrbView(
            kind: .deepDiver,
            isUnlocked: false,
            progressFraction: -0.5,
            size: 20
        )
        let readyOrb = ProgressTrophyOrbView(
            kind: .ignition,
            isUnlocked: false,
            isUnlockReady: true,
            progressFraction: 1.5
        )
        let unlockedOrb = ProgressTrophyOrbView(
            kind: .mindfulWeek,
            isUnlocked: true,
            progressFraction: .nan
        )
        _ = lockedOrb.body
        _ = readyOrb.body
        _ = unlockedOrb.body

        let moodSheet = ProgressMoodSheetView(onSave: { _, _, _ in }, onCancel: {})
        _ = moodSheet.body

        let ignition = TrophyRecord(kind: .ignition, progressCount: 1, isUnlocked: false)
        let earlyBird = TrophyRecord(kind: .earlyBird, progressCount: 1, isUnlocked: false)
        let unlockedTrophy = TrophyRecord(kind: .mindfulWeek, progressCount: 7, isUnlocked: true, unlockedAt: Date())

        let readySheet = ProgressTrophyUnlockSheet(
            trophy: ignition,
            isUnlockReady: true,
            effectiveProgressCount: 1,
            onUnlock: {},
            onDismiss: {}
        )
        let inProgressSheet = ProgressTrophyUnlockSheet(
            trophy: earlyBird,
            isUnlockReady: false,
            effectiveProgressCount: 1,
            onUnlock: {},
            onDismiss: {}
        )
        let unlockedSheet = ProgressTrophyUnlockSheet(
            trophy: unlockedTrophy,
            isUnlockReady: false,
            effectiveProgressCount: 7,
            onUnlock: {},
            onDismiss: {}
        )
        _ = readySheet.body
        _ = inProgressSheet.body
        _ = unlockedSheet.body

        _ = LearnHubView().body
        _ = LearnArticleDetailView(lesson: LearnCatalog.allLessons[0]).body
        _ = LearnArticleDetailView(lessonID: LearnCatalog.allLessons[1].id).body
        _ = LearnArticleDetailView(lessonID: UUID()).body

        XCTAssertEqual(LearnCatalog.allLessons.count, 6)
    }

    @MainActor
    func testOptionalLessonCallbackSemanticsAndChildViews() async {
        let injectedViewModel = ProgressViewModel()
        var openedFromHub: UUID?
        let defaultHub = ProgressHubView()
        let nilCallbackHub = ProgressHubView(onOpenLesson: nil)
        let customHub = ProgressHubView(
            viewModel: injectedViewModel,
            onOpenSettings: {},
            onOpenPaywall: {},
            onOpenLesson: { openedFromHub = $0 }
        )
        _ = (defaultHub, nilCallbackHub, customHub)
        XCTAssertNil(openedFromHub)

        let previewWithoutCallback = ProgressLearnPreviewSection(onOpenLesson: nil)
        XCTAssertNil(previewWithoutCallback.onOpenLesson)
        _ = previewWithoutCallback.body

        let firstLessonID = LearnCatalog.allLessons[0].id
        var openedFromPreview: UUID?
        let previewWithCallback = ProgressLearnPreviewSection { openedFromPreview = $0 }
        XCTAssertNotNil(previewWithCallback.onOpenLesson)
        previewWithCallback.onOpenLesson?(firstLessonID)
        XCTAssertEqual(openedFromPreview, firstLessonID)
        _ = previewWithCallback.body

        let learnHubWithoutCallback = LearnHubView(onSelectLesson: nil)
        XCTAssertNil(learnHubWithoutCallback.onSelectLesson)
        _ = learnHubWithoutCallback.body

        var openedFromLearnHub: UUID?
        let learnHubWithCallback = LearnHubView { openedFromLearnHub = $0 }
        XCTAssertNotNil(learnHubWithCallback.onSelectLesson)
        learnHubWithCallback.onSelectLesson?(firstLessonID)
        XCTAssertEqual(openedFromLearnHub, firstLessonID)
        _ = learnHubWithCallback.body

        let heroCard = ProgressStreakHeroCard(
            currentStreakDays: 3,
            longestStreakDays: 5,
            onOpenPaywall: {}
        )
        let weeklyCard = ProgressWeeklyBarsCard(
            stats: [],
            completedCount: 0,
            totalCount: 0,
            completionRate: 0
        )
        let summaryTile = ProgressSummaryTileCard(
            icon: "⏱️",
            badgeColor: .sky,
            title: "Focus time",
            valueText: "0m",
            detailText: "0 sessions"
        )
        let moodRow = ProgressMoodRowCard(
            reflection: MoodReflection(mood: .calm, energyLevel: 4, note: "Steady")
        )
        let trophiesSection = ProgressTrophiesSection(
            trophies: [],
            tasks: [],
            sessions: [],
            reflections: [],
            viewModel: injectedViewModel
        ) { _ in }

        _ = heroCard.body
        _ = weeklyCard.body
        _ = summaryTile.body
        _ = moodRow.body
        _ = trophiesSection.body
    }
}
