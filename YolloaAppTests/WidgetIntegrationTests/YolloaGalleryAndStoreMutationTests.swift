import Foundation
import SwiftUI
import XCTest

@testable import YolloaApp

final class YolloaGalleryAndStoreMutationTests: XCTestCase {
    private static func makeSuiteName() -> String {
        "group.com.yolloa.gallerystore.\(UUID().uuidString)"
    }

    @MainActor
    func testGalleryModelMatrixPreviewCardsAndFamilyMetadata() {
        let suiteName = Self.makeSuiteName()
        defer { UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName) }
        let store = YolloaSharedDefaults(suiteName: suiteName)
        let emptyModel = WidgetGallerySnapshotModel(
            tasks: [],
            focus: WidgetGallerySnapshotModel.sampleFocus,
            isShowingSamplePreview: false
        )
        XCTAssertEqual(emptyModel.totalCount, 0)
        XCTAssertEqual(emptyModel.completedCount, 0)
        XCTAssertEqual(emptyModel.progressFraction, 0.0)
        XCTAssertNil(emptyModel.nextIncompleteTask)

        let customFocus = FocusActivitySnapshot(
            taskID: nil,
            taskTitle: "Custom session",
            taskEmoji: "🎧",
            totalSeconds: 600,
            remainingSeconds: 300,
            isRunning: false,
            soundscape: .rainOnWindow
        )
        store.saveFocusSnapshot(customFocus)
        let sampleWithCustomFocus = WidgetGallerySnapshotModel.load(from: store)
        XCTAssertTrue(sampleWithCustomFocus.isShowingSamplePreview)
        XCTAssertEqual(sampleWithCustomFocus.focus, customFocus)

        let allDoneTask = WidgetTaskSnapshot(
            id: UUID(),
            title: "All done",
            emoji: "✅",
            badgeColorHex: "#INVALID",
            section: .day,
            startTime: nil,
            durationMinutes: 15,
            isCompleted: true
        )
        store.saveWidgetTasks([allDoneTask])
        let allDoneModel = WidgetGallerySnapshotModel.load(from: store)
        XCTAssertFalse(allDoneModel.isShowingSamplePreview)
        XCTAssertEqual(allDoneModel.progressFraction, 1.0)
        XCTAssertNil(allDoneModel.nextIncompleteTask)
        XCTAssertEqual(allDoneModel.focus, customFocus)

        let titles = WidgetPreviewFamily.allCases.map(\.title)
        XCTAssertEqual(titles, ["Small", "Medium", "Lock Screen", "Live Activity"])
        for family in WidgetPreviewFamily.allCases {
            XCTAssertEqual(family.id, family.rawValue)
            XCTAssertFalse(family.subtitle.isEmpty)
        }

        XCTAssertNotNil(SmallTodayWidgetPreviewCard(model: emptyModel).body)
        XCTAssertNotNil(SmallTodayWidgetPreviewCard(model: allDoneModel).body)
        XCTAssertNotNil(MediumTimelineWidgetPreviewCard(model: emptyModel).body)
        XCTAssertNotNil(LockScreenWidgetPreviewCard(model: emptyModel).body)
        XCTAssertNotNil(LiveActivityWidgetPreviewCard(model: allDoneModel).body)

        let guideNoDismiss = WidgetGalleryGuideView(sharedDefaults: store, onDismiss: nil)
        XCTAssertNotNil(guideNoDismiss.body)
    }

    func testSharedDefaultsAllEnumsCorruptRecoveryAndDeepLinks() throws {
        let suiteName = Self.makeSuiteName()
        defer { UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName) }
        let store = YolloaSharedDefaults(suiteName: suiteName)
        let now = Date(timeIntervalSince1970: 1_700_006_000)

        let tasks = TimeOfDaySection.allCases.enumerated().map { index, section in
            WidgetTaskSnapshot(
                id: UUID(),
                title: "Task \(section.rawValue)",
                emoji: "✨",
                badgeColorHex: "#E8E2FF",
                section: section,
                startTime: index == 0 ? nil : now,
                durationMinutes: 10 + index,
                isCompleted: index.isMultiple(of: 2)
            )
        }
        store.saveWidgetTasks(tasks)
        XCTAssertEqual(store.loadWidgetTasks(), tasks)

        for soundscape in SoundscapeKind.allCases {
            let focus = FocusActivitySnapshot(
                taskID: soundscape == .silence ? nil : UUID(),
                taskTitle: soundscape.displayName,
                taskEmoji: "🎵",
                totalSeconds: 600,
                remainingSeconds: 300,
                isRunning: soundscape != .silence,
                soundscape: soundscape,
                updatedAt: now
            )
            store.saveFocusSnapshot(focus)
            XCTAssertEqual(store.loadFocusSnapshot(), focus)
        }

        let rawDefaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        let taskData = try XCTUnwrap(rawDefaults.data(forKey: YolloaAppGroup.snapshotKey))
        let taskArray = try XCTUnwrap(JSONSerialization.jsonObject(with: taskData) as? [[String: Any]])
        XCTAssertNil(taskArray.first?["startTime"])

        let nilTaskFocus = FocusActivitySnapshot(
            taskID: nil,
            taskTitle: "Nil task",
            taskEmoji: "🎯",
            totalSeconds: 600,
            remainingSeconds: 600,
            isRunning: true,
            soundscape: .silence,
            updatedAt: now
        )
        store.saveFocusSnapshot(nilTaskFocus)
        let focusData = try XCTUnwrap(rawDefaults.data(forKey: YolloaAppGroup.focusStateKey))
        let focusDict = try XCTUnwrap(JSONSerialization.jsonObject(with: focusData) as? [String: Any])
        XCTAssertNil(focusDict["taskID"])

        rawDefaults.set(Data("corrupt-json".utf8), forKey: YolloaAppGroup.snapshotKey)
        rawDefaults.set(Data("corrupt-json".utf8), forKey: YolloaAppGroup.focusStateKey)
        XCTAssertTrue(store.loadWidgetTasks().isEmpty)
        XCTAssertNil(store.loadFocusSnapshot())

        store.saveWidgetTasks(tasks)
        store.clearAll()
        XCTAssertTrue(store.loadWidgetTasks().isEmpty)
        XCTAssertNil(store.loadFocusSnapshot())

        let taskUUID = UUID()
        let taskURL = try XCTUnwrap(URL(string: "yolloa://task/\(taskUUID.uuidString)"))
        let invalidURL = try XCTUnwrap(URL(string: "https://yolloa.app/today"))
        XCTAssertEqual(YolloaDeepLink.parse(taskURL), .task(taskUUID))
        XCTAssertNil(YolloaDeepLink.parse(invalidURL))
    }
}
