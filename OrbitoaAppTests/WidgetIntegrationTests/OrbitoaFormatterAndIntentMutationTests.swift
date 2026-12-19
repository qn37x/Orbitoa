import Foundation
import SwiftUI
import XCTest

@testable import OrbitoaApp

final class OrbitoaFormatterAndIntentMutationTests: XCTestCase {
    private var suiteName: String = ""

    override func setUp() {
        super.setUp()
        suiteName = "group.com.orbitoa.formattermutation.\(UUID().uuidString)"
    }

    override func tearDown() {
        if !suiteName.isEmpty {
            UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName)
        }
        suiteName = ""
        super.tearDown()
    }

    func testFormatterProgressAndTwoDigitHourBoundaries() {
        XCTAssertEqual(OrbitoaFocusActivityFormatter.clampedProgress(remainingSeconds: 0, totalSeconds: 1), 1.0)
        XCTAssertEqual(OrbitoaFocusActivityFormatter.clampedProgress(remainingSeconds: 1, totalSeconds: 1), 0.0)
        XCTAssertEqual(
            OrbitoaFocusActivityFormatter.clampedProgress(remainingSeconds: 1, totalSeconds: 100),
            0.99,
            accuracy: 0.0001
        )
        XCTAssertEqual(
            OrbitoaFocusActivityFormatter.clampedProgress(remainingSeconds: 99, totalSeconds: 100),
            0.01,
            accuracy: 0.0001
        )

        XCTAssertEqual(OrbitoaFocusActivityFormatter.formattedRemaining(seconds: -1), "00:00")
        XCTAssertEqual(OrbitoaFocusActivityFormatter.formattedRemaining(seconds: 9), "00:09")
        XCTAssertEqual(OrbitoaFocusActivityFormatter.formattedRemaining(seconds: 10), "00:10")
        XCTAssertEqual(OrbitoaFocusActivityFormatter.formattedRemaining(seconds: 59), "00:59")
        XCTAssertEqual(OrbitoaFocusActivityFormatter.formattedRemaining(seconds: 60), "01:00")
        XCTAssertEqual(OrbitoaFocusActivityFormatter.formattedRemaining(seconds: 540), "09:00")
        XCTAssertEqual(OrbitoaFocusActivityFormatter.formattedRemaining(seconds: 600), "10:00")
        XCTAssertEqual(OrbitoaFocusActivityFormatter.formattedRemaining(seconds: 3_599), "59:59")
        XCTAssertEqual(OrbitoaFocusActivityFormatter.formattedRemaining(seconds: 3_600), "1:00:00")
        XCTAssertEqual(OrbitoaFocusActivityFormatter.formattedRemaining(seconds: 3_609), "1:00:09")
        XCTAssertEqual(OrbitoaFocusActivityFormatter.formattedRemaining(seconds: 3_610), "1:00:10")
        XCTAssertEqual(OrbitoaFocusActivityFormatter.formattedRemaining(seconds: 4_200), "1:10:00")
        XCTAssertEqual(OrbitoaFocusActivityFormatter.formattedRemaining(seconds: 36_000), "10:00:00")
    }

    func testFormatterTargetEndDateAndContentStateClamping() throws {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        XCTAssertNil(OrbitoaFocusActivityFormatter.targetEndDate(remainingSeconds: -5, isRunning: true, from: now))
        XCTAssertNil(OrbitoaFocusActivityFormatter.targetEndDate(remainingSeconds: 0, isRunning: false, from: now))
        XCTAssertNil(OrbitoaFocusActivityFormatter.targetEndDate(remainingSeconds: -5, isRunning: false, from: now))

        let oneSecondEnd = try XCTUnwrap(
            OrbitoaFocusActivityFormatter.targetEndDate(remainingSeconds: 1, isRunning: true, from: now)
        )
        XCTAssertEqual(oneSecondEnd.timeIntervalSince(now), 1.0, accuracy: 0.001)

        let lowClamped = OrbitoaFocusActivityAttributes.ContentState(
            remainingSeconds: -12,
            totalSeconds: 0,
            isRunning: false,
            soundscapeName: "Silence",
            progressFraction: -0.4,
            formattedRemaining: "00:00",
            targetEndDate: nil
        )
        XCTAssertEqual(lowClamped.remainingSeconds, 0)
        XCTAssertEqual(lowClamped.totalSeconds, 1)
        XCTAssertEqual(lowClamped.progressFraction, 0.0)

        let highClamped = OrbitoaFocusActivityAttributes.ContentState(
            remainingSeconds: 10,
            totalSeconds: -5,
            isRunning: true,
            soundscapeName: "Brown Noise",
            progressFraction: 1.8,
            formattedRemaining: "00:10",
            targetEndDate: now
        )
        XCTAssertEqual(highClamped.totalSeconds, 1)
        XCTAssertEqual(highClamped.progressFraction, 1.0)
    }

    func testContentStateFromPausedAndOverrunAndAttributesDefaults() {
        let now = Date(timeIntervalSince1970: 1_700_000_200)
        let paused = OrbitoaFocusActivityAttributes.ContentState.from(
            remainingSeconds: 300,
            totalSeconds: 600,
            isRunning: false,
            soundscapeName: "Soft Piano",
            referenceDate: now
        )
        XCTAssertFalse(paused.isRunning)
        XCTAssertEqual(paused.progressFraction, 0.5, accuracy: 0.0001)
        XCTAssertEqual(paused.formattedRemaining, "05:00")
        XCTAssertNil(paused.targetEndDate)

        let overrun = OrbitoaFocusActivityAttributes.ContentState.from(
            remainingSeconds: 900,
            totalSeconds: 600,
            isRunning: true,
            soundscapeName: "Forest Breeze",
            referenceDate: now
        )
        XCTAssertEqual(overrun.remainingSeconds, 900)
        XCTAssertEqual(overrun.totalSeconds, 600)
        XCTAssertEqual(overrun.progressFraction, 0.0)
        XCTAssertEqual(overrun.formattedRemaining, "15:00")
        XCTAssertEqual(overrun.targetEndDate, now.addingTimeInterval(900))

        let zeroTotal = OrbitoaFocusActivityAttributes.ContentState.from(
            remainingSeconds: -5,
            totalSeconds: 0,
            isRunning: true,
            soundscapeName: "Silence",
            referenceDate: now
        )
        XCTAssertEqual(zeroTotal.totalSeconds, 1)
        XCTAssertEqual(zeroTotal.remainingSeconds, 0)
        XCTAssertNil(zeroTotal.targetEndDate)

        let defaultAttr = OrbitoaFocusActivityAttributes(taskTitle: "Focus")
        XCTAssertNil(defaultAttr.taskID)
        XCTAssertEqual(defaultAttr.taskTitle, "Focus")
        XCTAssertEqual(defaultAttr.taskEmoji, "🎯")
        XCTAssertEqual(defaultAttr.badgeColorHex, "#E8E2FF")

        let taskID = UUID()
        let customAttr = OrbitoaFocusActivityAttributes(taskID: taskID, taskTitle: "Plan")
        XCTAssertEqual(customAttr.taskID, taskID)
    }

    func testIntentEngineFieldPreservationClampingAndErrorGuards() {
        let store = OrbitoaSharedDefaults(suiteName: suiteName)
        XCTAssertEqual(OrbitoaWidgetIntentEngine.minFocusMinutes, 1)
        XCTAssertEqual(OrbitoaWidgetIntentEngine.maxFocusMinutes, 180)

        let negativeResult = OrbitoaCompleteTaskResult(
            completedTask: nil,
            remainingIncompleteCount: -4,
            totalCount: -2,
            dialogMessage: "Test"
        )
        XCTAssertEqual(negativeResult.remainingIncompleteCount, 0)
        XCTAssertEqual(negativeResult.totalCount, 0)

        XCTAssertNil(OrbitoaWidgetIntentEngine.toggleTask(id: UUID(), in: store))

        let startDate = Date(timeIntervalSince1970: 1_700_001_000)
        let taskA = WidgetTaskSnapshot(
            id: UUID(), title: "Morning prep", emoji: "☕️", badgeColorHex: "#FFE6D4",
            section: .morning, startTime: startDate, durationMinutes: 25, isCompleted: false
        )
        let taskB = WidgetTaskSnapshot(
            id: UUID(), title: "Evening wind-down", emoji: "🌙", badgeColorHex: "#E8E2FF",
            section: .evening, startTime: nil, durationMinutes: 40, isCompleted: false
        )
        store.saveWidgetTasks([taskA, taskB])

        XCTAssertNil(OrbitoaWidgetIntentEngine.toggleTask(id: UUID(), in: store))
        XCTAssertEqual(store.loadWidgetTasks(), [taskA, taskB])

        let toggled = OrbitoaWidgetIntentEngine.toggleTask(id: taskA.id, in: store)
        XCTAssertEqual(toggled?.isCompleted, true)
        XCTAssertEqual(toggled?.startTime, startDate)
        XCTAssertEqual(toggled?.badgeColorHex, "#FFE6D4")
        XCTAssertEqual(toggled?.section, .morning)
        XCTAssertEqual(toggled?.durationMinutes, 25)
        XCTAssertEqual(store.loadWidgetTasks().last, taskB)

        let completed = OrbitoaWidgetIntentEngine.completeNextTask(in: store)
        XCTAssertEqual(completed.completedTask?.id, taskB.id)
        XCTAssertEqual(completed.remainingIncompleteCount, 0)
        XCTAssertEqual(completed.dialogMessage, "Completed 🌙 Evening wind-down. All done for now!")

        let alreadyDone = OrbitoaWidgetIntentEngine.completeNextTask(in: store)
        XCTAssertNil(alreadyDone.completedTask)
        XCTAssertEqual(alreadyDone.totalCount, 2)
        XCTAssertEqual(alreadyDone.dialogMessage, "All tasks are already completed.")
    }

    func testIntentEngineStartQuickFocusMinuteAndTitleBoundaries() {
        let store = OrbitoaSharedDefaults(suiteName: suiteName)
        let fixedDate = Date(timeIntervalSince1970: 1_700_002_000)

        let negativeMins = OrbitoaWidgetIntentEngine.startQuickFocus(
            minutes: -15,
            title: "",
            soundscape: .silence,
            in: store,
            referenceDate: fixedDate
        )
        XCTAssertEqual(negativeMins.totalSeconds, 60)
        XCTAssertEqual(negativeMins.remainingSeconds, 60)
        XCTAssertEqual(negativeMins.taskTitle, "Quick Focus")
        XCTAssertEqual(negativeMins.taskEmoji, "🎯")
        XCTAssertNil(negativeMins.taskID)
        XCTAssertTrue(negativeMins.isRunning)
        XCTAssertEqual(negativeMins.soundscape, .silence)
        XCTAssertEqual(negativeMins.updatedAt, fixedDate)

        let exactMin = OrbitoaWidgetIntentEngine.startQuickFocus(
            minutes: 1,
            title: "\n\t  ",
            soundscape: .brownNoise,
            in: store,
            referenceDate: fixedDate
        )
        XCTAssertEqual(exactMin.totalSeconds, 60)
        XCTAssertEqual(exactMin.taskTitle, "Quick Focus")

        let exactMax = OrbitoaWidgetIntentEngine.startQuickFocus(
            minutes: 180,
            title: "  Deep sprint  ",
            soundscape: .forestBreeze,
            in: store,
            referenceDate: fixedDate
        )
        XCTAssertEqual(exactMax.totalSeconds, 10_800)
        XCTAssertEqual(exactMax.taskTitle, "Deep sprint")

        let aboveMax = OrbitoaWidgetIntentEngine.startQuickFocus(
            minutes: 181,
            title: "Long",
            in: store,
            referenceDate: fixedDate
        )
        XCTAssertEqual(aboveMax.totalSeconds, 10_800)
        XCTAssertEqual(store.loadFocusSnapshot(), aboveMax)
    }
}
