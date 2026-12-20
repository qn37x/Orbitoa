import Foundation
import SwiftUI
import XCTest

@testable import OrbitoaApp

private enum MutationTestError: LocalizedError {
    case entitlementDenied

    var errorDescription: String? {
        "Entitlement denied for testing."
    }
}

private final class StubLiveActivityController: OrbitoaLiveActivityControlling, @unchecked Sendable {
    private let lock = NSLock()
    var areActivitiesEnabled = true
    var activeActivityCount = 0
    var startError: Error?
    var startedAttributes: [OrbitoaFocusActivityAttributes] = []
    var startedStates: [OrbitoaFocusActivityAttributes.ContentState] = []
    var updatedStates: [OrbitoaFocusActivityAttributes.ContentState] = []
    var endedFinalStates: [OrbitoaFocusActivityAttributes.ContentState?] = []

    func startActivity(
        attributes: OrbitoaFocusActivityAttributes,
        state: OrbitoaFocusActivityAttributes.ContentState
    ) throws -> String? {
        lock.lock()
        defer { lock.unlock() }
        if let startError {
            throw startError
        }
        startedAttributes.append(attributes)
        startedStates.append(state)
        activeActivityCount = 1
        return "stub-activity-\(startedAttributes.count)"
    }

    func updateActiveActivities(state: OrbitoaFocusActivityAttributes.ContentState) async {
        lock.withLock {
            updatedStates.append(state)
        }
    }

    func endActiveActivities(finalState: OrbitoaFocusActivityAttributes.ContentState?) async {
        lock.withLock {
            endedFinalStates.append(finalState)
            activeActivityCount = 0
        }
    }
}

private final class StubWidgetReloader: OrbitoaWidgetReloading, @unchecked Sendable {
    private let lock = NSLock()
    var reloadAllCount = 0

    func reloadAllTimelines() {
        lock.lock()
        reloadAllCount += 1
        lock.unlock()
    }

    func reloadTimelines(ofKind kind: String) {
        _ = kind
    }
}

final class OrbitoaLiveActivityAndStoreMutationTests: XCTestCase {
    private static func makeSuiteName() -> String {
        "group.com.orbitoa.livemutation.\(UUID().uuidString)"
    }

    @MainActor
    func testMakeAttributesContentStateAndEndWhenInactive() async {
        let suiteName = Self.makeSuiteName()
        defer { UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName) }
        let store = OrbitoaSharedDefaults(suiteName: suiteName)
        let controller = StubLiveActivityController()
        let reloader = StubWidgetReloader()
        let manager = OrbitoaLiveActivityManager(
            sharedDefaults: store,
            activityController: controller,
            widgetReloader: reloader
        )

        let now = Date(timeIntervalSince1970: 1_700_003_000)
        let snapshot = FocusActivitySnapshot(
            taskID: UUID(),
            taskTitle: "Design review",
            taskEmoji: "🎨",
            totalSeconds: 1_200,
            remainingSeconds: 400,
            isRunning: false,
            soundscape: .brownNoise,
            updatedAt: now
        )
        let customAttr = OrbitoaLiveActivityManager.makeAttributes(
            from: snapshot,
            badgeColorHex: OrbitoaBadgeColor.mint.hexValue
        )
        XCTAssertEqual(customAttr.taskID, snapshot.taskID)
        XCTAssertEqual(customAttr.badgeColorHex, OrbitoaBadgeColor.mint.hexValue)

        let defaultAttr = OrbitoaLiveActivityManager.makeAttributes(from: snapshot)
        XCTAssertEqual(defaultAttr.badgeColorHex, OrbitoaBadgeColor.lavender.hexValue)

        let pausedState = OrbitoaLiveActivityManager.makeContentState(from: snapshot, referenceDate: now)
        XCTAssertFalse(pausedState.isRunning)
        XCTAssertEqual(pausedState.soundscapeName, "Brown Noise")
        XCTAssertNil(pausedState.targetEndDate)

        await manager.endAllActivities()
        XCTAssertEqual(controller.endedFinalStates.count, 1)
        XCTAssertNil(controller.endedFinalStates.first ?? pausedState)
        XCTAssertNil(manager.activeActivityID)
        XCTAssertNil(manager.lastSyncedState)

        await manager.syncFromSharedDefaults(referenceDate: now)
        XCTAssertEqual(manager.reloadCount, 1)
        XCTAssertEqual(manager.lastReloadDate, now)
        XCTAssertEqual(controller.endedFinalStates.count, 2)
    }

    @MainActor
    func testLiveActivityPausedAndZeroRemainingRunningBranches() async {
        let suiteName = Self.makeSuiteName()
        defer { UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName) }
        let store = OrbitoaSharedDefaults(suiteName: suiteName)
        let controller = StubLiveActivityController()
        let manager = OrbitoaLiveActivityManager(
            sharedDefaults: store,
            activityController: controller,
            widgetReloader: StubWidgetReloader()
        )
        let now = Date(timeIntervalSince1970: 1_700_004_000)
        let pausedStart = FocusActivitySnapshot(
            taskID: nil,
            taskTitle: "Quiet reading",
            taskEmoji: "📚",
            totalSeconds: 1_000,
            remainingSeconds: 600,
            isRunning: false,
            soundscape: .softPiano,
            updatedAt: now
        )

        await manager.syncFocusSnapshot(
            pausedStart,
            badgeColorHex: OrbitoaBadgeColor.peach.hexValue,
            referenceDate: now
        )
        XCTAssertEqual(controller.startedAttributes.count, 1)
        XCTAssertEqual(controller.startedAttributes.first?.badgeColorHex, OrbitoaBadgeColor.peach.hexValue)
        XCTAssertTrue(controller.endedFinalStates.isEmpty)
        XCTAssertEqual(manager.lastSyncedState?.isRunning, false)
        XCTAssertNil(manager.lastSyncedState?.targetEndDate)

        let runningZero = FocusActivitySnapshot(
            taskID: nil,
            taskTitle: "Quiet reading",
            taskEmoji: "📚",
            totalSeconds: 1_000,
            remainingSeconds: 0,
            isRunning: true,
            soundscape: .softPiano,
            updatedAt: now
        )
        await manager.syncFocusSnapshot(runningZero, referenceDate: now)
        XCTAssertEqual(controller.updatedStates.count, 1)
        XCTAssertTrue(controller.endedFinalStates.isEmpty)

        let pausedFinish = FocusActivitySnapshot(
            taskID: nil,
            taskTitle: "Quiet reading",
            taskEmoji: "📚",
            totalSeconds: 1_000,
            remainingSeconds: 0,
            isRunning: false,
            soundscape: .softPiano,
            updatedAt: now
        )
        await manager.syncFocusSnapshot(pausedFinish, referenceDate: now)
        XCTAssertEqual(controller.endedFinalStates.count, 1)
        let finalState = controller.endedFinalStates.first ?? nil
        XCTAssertEqual(finalState?.remainingSeconds, 0)
        XCTAssertEqual(finalState?.progressFraction, 1.0)
        XCTAssertEqual(finalState?.formattedRemaining, "00:00")
        XCTAssertNil(manager.activeActivityID)
        XCTAssertEqual(manager.lastSyncedState, finalState)
    }

    @MainActor
    func testLiveActivityExistingCountOnlyAndErrorRecovery() async {
        let suiteName = Self.makeSuiteName()
        defer { UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName) }
        let store = OrbitoaSharedDefaults(suiteName: suiteName)
        let controller = StubLiveActivityController()
        let reloader = StubWidgetReloader()
        let manager = OrbitoaLiveActivityManager(
            sharedDefaults: store,
            activityController: controller,
            widgetReloader: reloader
        )
        let now = Date(timeIntervalSince1970: 1_700_005_000)
        let focus = FocusActivitySnapshot(
            taskID: nil,
            taskTitle: "Focus sprint",
            taskEmoji: "🎯",
            totalSeconds: 900,
            remainingSeconds: 450,
            isRunning: true,
            soundscape: .lofiBeats,
            updatedAt: now
        )

        controller.activeActivityCount = 1
        await manager.syncFocusSnapshot(focus, referenceDate: now)
        XCTAssertTrue(controller.startedAttributes.isEmpty)
        XCTAssertEqual(controller.updatedStates.count, 1)
        XCTAssertNil(manager.activeActivityID)

        controller.activeActivityCount = 0
        controller.areActivitiesEnabled = false
        await manager.syncFocusSnapshot(focus, referenceDate: now)
        XCTAssertEqual(manager.lastErrorMessage, "Live Activities are disabled on this device.")

        controller.areActivitiesEnabled = true
        controller.startError = MutationTestError.entitlementDenied
        await manager.syncFocusSnapshot(focus, referenceDate: now)
        XCTAssertEqual(manager.lastErrorMessage, "Entitlement denied for testing.")
        XCTAssertNil(manager.activeActivityID)

        controller.startError = nil
        await manager.publishFocusSnapshot(focus, referenceDate: now)
        XCTAssertNil(manager.lastErrorMessage)
        XCTAssertEqual(manager.activeActivityID, "stub-activity-1")
        XCTAssertEqual(manager.reloadCount, 1)
        XCTAssertEqual(manager.lastReloadDate, now)
        XCTAssertEqual(reloader.reloadAllCount, 1)

        controller.activeActivityCount = 0
        await manager.syncFocusSnapshot(focus, referenceDate: now)
        XCTAssertEqual(controller.startedAttributes.count, 1)
        XCTAssertEqual(controller.updatedStates.count, 2)
    }
}
