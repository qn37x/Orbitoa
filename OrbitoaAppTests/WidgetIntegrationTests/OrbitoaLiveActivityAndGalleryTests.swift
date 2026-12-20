import Foundation
import SwiftUI
import XCTest

@testable import OrbitoaApp

private enum MockActivityError: LocalizedError {
    case missingEntitlement

    var errorDescription: String? {
        "ActivityKit entitlement unavailable in test simulator."
    }
}

private final class MockLiveActivityController: OrbitoaLiveActivityControlling, @unchecked Sendable {
    private let lock = NSLock()
    var areActivitiesEnabled = true
    var activeActivityCount = 0
    var startError: Error?
    var startedCount = 0
    var updatedStates: [OrbitoaFocusActivityAttributes.ContentState] = []
    var endCallCount = 0

    func startActivity(
        attributes: OrbitoaFocusActivityAttributes,
        state: OrbitoaFocusActivityAttributes.ContentState
    ) throws -> String? {
        lock.lock()
        defer { lock.unlock() }
        if let startError {
            throw startError
        }
        startedCount += 1
        activeActivityCount = 1
        return "mock-activity-\(startedCount)"
    }

    func updateActiveActivities(state: OrbitoaFocusActivityAttributes.ContentState) async {
        lock.withLock {
            updatedStates.append(state)
        }
    }

    func endActiveActivities(finalState: OrbitoaFocusActivityAttributes.ContentState?) async {
        lock.withLock {
            endCallCount += 1
            activeActivityCount = 0
            if let finalState {
                updatedStates.append(finalState)
            }
        }
    }
}

private final class MockWidgetReloader: OrbitoaWidgetReloading, @unchecked Sendable {
    private let lock = NSLock()
    var reloadAllCount = 0
    var reloadedKinds: [String] = []

    func reloadAllTimelines() {
        lock.lock()
        reloadAllCount += 1
        lock.unlock()
    }

    func reloadTimelines(ofKind kind: String) {
        lock.lock()
        reloadedKinds.append(kind)
        lock.unlock()
    }
}

final class OrbitoaLiveActivityAndGalleryTests: XCTestCase {
    private static func makeSuiteName() -> String {
        "group.com.orbitoa.liveactivitytests.\(UUID().uuidString)"
    }

    @MainActor
    func testLiveActivityManagerStartUpdateAndCompletionLifecycle() async {
        let suiteName = Self.makeSuiteName()
        defer { UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName) }
        let store = OrbitoaSharedDefaults(suiteName: suiteName)
        let controller = MockLiveActivityController()
        let reloader = MockWidgetReloader()
        let manager = OrbitoaLiveActivityManager(
            sharedDefaults: store,
            activityController: controller,
            widgetReloader: reloader
        )

        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let running = FocusActivitySnapshot(
            taskID: UUID(),
            taskTitle: "Write architecture doc",
            taskEmoji: "📝",
            totalSeconds: 1_500,
            remainingSeconds: 1_500,
            isRunning: true,
            soundscape: .lofiBeats,
            updatedAt: now
        )
        await manager.publishFocusSnapshot(running, referenceDate: now)
        XCTAssertEqual(controller.startedCount, 1)
        XCTAssertEqual(manager.activeActivityID, "mock-activity-1")
        XCTAssertEqual(manager.reloadCount, 1)
        XCTAssertEqual(reloader.reloadAllCount, 1)
        XCTAssertNil(manager.lastErrorMessage)
        XCTAssertEqual(store.loadFocusSnapshot(), running)

        let midpoint = FocusActivitySnapshot(
            taskID: running.taskID,
            taskTitle: running.taskTitle,
            taskEmoji: running.taskEmoji,
            totalSeconds: 1_500,
            remainingSeconds: 750,
            isRunning: true,
            soundscape: .lofiBeats,
            updatedAt: now
        )
        await manager.syncFocusSnapshot(midpoint, referenceDate: now)
        XCTAssertEqual(controller.startedCount, 1)
        XCTAssertEqual(controller.updatedStates.count, 1)
        XCTAssertEqual(manager.lastSyncedState?.formattedRemaining, "12:30")

        let completed = FocusActivitySnapshot(
            taskID: running.taskID,
            taskTitle: running.taskTitle,
            taskEmoji: running.taskEmoji,
            totalSeconds: 1_500,
            remainingSeconds: 0,
            isRunning: false,
            soundscape: .lofiBeats,
            updatedAt: now
        )
        await manager.syncFocusSnapshot(completed, referenceDate: now)
        XCTAssertEqual(controller.endCallCount, 1)
        XCTAssertNil(manager.activeActivityID)

        await manager.publishFocusSnapshot(nil, referenceDate: now)
        XCTAssertNil(store.loadFocusSnapshot())
        XCTAssertEqual(controller.endCallCount, 2)
        XCTAssertNil(manager.lastSyncedState)
    }

    @MainActor
    func testLiveActivityManagerHandlesDisabledAndSimulatorEntitlementErrors() async {
        let suiteName = Self.makeSuiteName()
        defer { UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName) }
        let store = OrbitoaSharedDefaults(suiteName: suiteName)
        let controller = MockLiveActivityController()
        controller.areActivitiesEnabled = false
        let reloader = MockWidgetReloader()
        let manager = OrbitoaLiveActivityManager(
            sharedDefaults: store,
            activityController: controller,
            widgetReloader: reloader
        )

        let focus = FocusActivitySnapshot(
            taskID: nil, taskTitle: "Reading", taskEmoji: "📖",
            totalSeconds: 900, remainingSeconds: 900, isRunning: true, soundscape: .softPiano
        )
        await manager.syncFocusSnapshot(focus)
        XCTAssertNil(manager.activeActivityID)
        XCTAssertNotNil(manager.lastErrorMessage)
        XCTAssertEqual(controller.startedCount, 0)

        controller.areActivitiesEnabled = true
        controller.startError = MockActivityError.missingEntitlement
        await manager.syncFocusSnapshot(focus)
        XCTAssertNil(manager.activeActivityID)
        XCTAssertEqual(
            manager.lastErrorMessage,
            "ActivityKit entitlement unavailable in test simulator."
        )

        controller.startError = nil
        let sampleTask = WidgetTaskSnapshot(
            id: UUID(), title: "Stretch", emoji: "🧘", badgeColorHex: "#D7F5EE",
            section: .morning, startTime: nil, durationMinutes: 10, isCompleted: false
        )
        manager.publishWidgetTasks([sampleTask])
        XCTAssertEqual(store.loadWidgetTasks(), [sampleTask])
        XCTAssertEqual(reloader.reloadAllCount, 1)

        store.saveFocusSnapshot(focus)
        await manager.syncFromSharedDefaults()
        XCTAssertEqual(controller.startedCount, 1)
        XCTAssertEqual(reloader.reloadAllCount, 2)
    }

    @MainActor
    func testWidgetGallerySnapshotModelGuideViewAndIntentsSmoke() {
        let suiteName = Self.makeSuiteName()
        defer { UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName) }
        let store = OrbitoaSharedDefaults(suiteName: suiteName)

        let fallbackModel = WidgetGallerySnapshotModel.load(from: store)
        XCTAssertTrue(fallbackModel.isShowingSamplePreview)
        XCTAssertEqual(fallbackModel.totalCount, 3)
        XCTAssertEqual(fallbackModel.completedCount, 1)
        XCTAssertEqual(fallbackModel.nextIncompleteTask?.title, "Deep work")

        let customTasks = [
            WidgetTaskSnapshot(
                id: UUID(), title: "Plan sprint", emoji: "🗓️", badgeColorHex: "#E8E2FF",
                section: .morning, startTime: nil, durationMinutes: 20, isCompleted: true
            ),
            WidgetTaskSnapshot(
                id: UUID(), title: "Ship widgets", emoji: "🧩", badgeColorHex: "#D7F5EE",
                section: .day, startTime: nil, durationMinutes: 60, isCompleted: false
            )
        ]
        store.saveWidgetTasks(customTasks)
        let liveModel = WidgetGallerySnapshotModel.load(from: store)
        XCTAssertFalse(liveModel.isShowingSamplePreview)
        XCTAssertEqual(liveModel.totalCount, 2)
        XCTAssertEqual(liveModel.completedCount, 1)
        XCTAssertEqual(liveModel.progressFraction, 0.5, accuracy: 0.0001)
        XCTAssertEqual(liveModel.nextIncompleteTask?.title, "Ship widgets")

        let reloader = MockWidgetReloader()
        let manager = OrbitoaLiveActivityManager(
            sharedDefaults: store,
            activityController: MockLiveActivityController(),
            widgetReloader: reloader
        )
        let guideView = WidgetGalleryGuideView(
            sharedDefaults: store,
            liveActivityManager: manager,
            onDismiss: {}
        )
        XCTAssertNotNil(guideView.body)
        XCTAssertEqual(WidgetPreviewFamily.allCases.count, 4)

        #if canImport(AppIntents)
        let completeIntent = OrbitoaCompleteNextTaskIntent()
        let focusIntent = OrbitoaStartQuickFocusIntent(minutes: 25, focusTitle: "Calm sprint")
        let openIntent = OrbitoaOpenTodayIntent()
        XCTAssertEqual(focusIntent.minutes, 25)
        XCTAssertEqual(focusIntent.focusTitle, "Calm sprint")
        XCTAssertTrue(OrbitoaOpenTodayIntent.openAppWhenRun)
        XCTAssertFalse(OrbitoaCompleteNextTaskIntent.openAppWhenRun)
        XCTAssertEqual(OrbitoaAppShortcuts.appShortcuts.count, 3)
        _ = completeIntent
        _ = openIntent
        #endif
    }
}
