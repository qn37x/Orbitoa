import Foundation
import XCTest

@testable import OrbitoaApp

final class OrbitoaWidgetIntegrationTests: XCTestCase {
    private var suiteName: String = ""

    override func setUp() {
        super.setUp()
        suiteName = "group.com.orbitoa.widgettests.\(UUID().uuidString)"
    }

    override func tearDown() {
        if !suiteName.isEmpty {
            UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName)
        }
        suiteName = ""
        super.tearDown()
    }

    func testFocusActivityFormatterProgressAndCountdownBoundaries() {
        XCTAssertEqual(OrbitoaFocusActivityFormatter.clampedProgress(remainingSeconds: 100, totalSeconds: 0), 0.0)
        XCTAssertEqual(OrbitoaFocusActivityFormatter.clampedProgress(remainingSeconds: 100, totalSeconds: -5), 0.0)
        XCTAssertEqual(OrbitoaFocusActivityFormatter.clampedProgress(remainingSeconds: 1_500, totalSeconds: 1_500), 0.0)
        XCTAssertEqual(OrbitoaFocusActivityFormatter.clampedProgress(remainingSeconds: 2_000, totalSeconds: 1_500), 0.0)
        XCTAssertEqual(
            OrbitoaFocusActivityFormatter.clampedProgress(remainingSeconds: 750, totalSeconds: 1_500),
            0.5,
            accuracy: 0.0001
        )
        XCTAssertEqual(OrbitoaFocusActivityFormatter.clampedProgress(remainingSeconds: 0, totalSeconds: 1_500), 1.0)
        XCTAssertEqual(OrbitoaFocusActivityFormatter.clampedProgress(remainingSeconds: -20, totalSeconds: 1_500), 1.0)

        XCTAssertEqual(OrbitoaFocusActivityFormatter.formattedRemaining(seconds: -10), "00:00")
        XCTAssertEqual(OrbitoaFocusActivityFormatter.formattedRemaining(seconds: 0), "00:00")
        XCTAssertEqual(OrbitoaFocusActivityFormatter.formattedRemaining(seconds: 5), "00:05")
        XCTAssertEqual(OrbitoaFocusActivityFormatter.formattedRemaining(seconds: 65), "01:05")
        XCTAssertEqual(OrbitoaFocusActivityFormatter.formattedRemaining(seconds: 1_500), "25:00")
        XCTAssertEqual(OrbitoaFocusActivityFormatter.formattedRemaining(seconds: 3_661), "1:01:01")
    }

    func testFocusActivityAttributesTargetEndDateAndCodableRoundTrip() throws {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        XCTAssertNil(OrbitoaFocusActivityFormatter.targetEndDate(remainingSeconds: 300, isRunning: false, from: now))
        XCTAssertNil(OrbitoaFocusActivityFormatter.targetEndDate(remainingSeconds: 0, isRunning: true, from: now))

        let endDate = try XCTUnwrap(
            OrbitoaFocusActivityFormatter.targetEndDate(remainingSeconds: 300, isRunning: true, from: now)
        )
        XCTAssertEqual(endDate.timeIntervalSince(now), 300, accuracy: 0.001)

        let state = OrbitoaFocusActivityAttributes.ContentState.from(
            remainingSeconds: 600,
            totalSeconds: 1_200,
            isRunning: true,
            soundscapeName: "Lo-Fi Beats",
            referenceDate: now
        )
        XCTAssertEqual(state.progressFraction, 0.5, accuracy: 0.0001)
        XCTAssertEqual(state.formattedRemaining, "10:00")
        XCTAssertEqual(state.targetEndDate, now.addingTimeInterval(600))

        let data = try JSONEncoder().encode(state)
        let decoded = try JSONDecoder().decode(OrbitoaFocusActivityAttributes.ContentState.self, from: data)
        XCTAssertEqual(decoded, state)

        let attributes = OrbitoaFocusActivityAttributes(
            taskID: nil,
            taskTitle: "Deep work",
            taskEmoji: "🧠",
            badgeColorHex: "#E8E2FF"
        )
        XCTAssertEqual(attributes.taskTitle, "Deep work")
        XCTAssertEqual(attributes.taskEmoji, "🧠")
    }

    func testIntentEngineCompleteNextTaskHandlesEmptyMixedAndAllCompleted() {
        let store = OrbitoaSharedDefaults(suiteName: suiteName)

        let emptyResult = OrbitoaWidgetIntentEngine.completeNextTask(in: store)
        XCTAssertNil(emptyResult.completedTask)
        XCTAssertEqual(emptyResult.totalCount, 0)
        XCTAssertEqual(emptyResult.remainingIncompleteCount, 0)
        XCTAssertTrue(emptyResult.dialogMessage.contains("No tasks"))

        let first = WidgetTaskSnapshot(
            id: UUID(), title: "Hydrate", emoji: "💧", badgeColorHex: "#D6ECFF",
            section: .morning, startTime: nil, durationMinutes: 5, isCompleted: true
        )
        let second = WidgetTaskSnapshot(
            id: UUID(), title: "Focus sprint", emoji: "🧠", badgeColorHex: "#E8E2FF",
            section: .morning, startTime: nil, durationMinutes: 45, isCompleted: false
        )
        let third = WidgetTaskSnapshot(
            id: UUID(), title: "Walk", emoji: "🚶", badgeColorHex: "#DCEFE0",
            section: .day, startTime: nil, durationMinutes: 20, isCompleted: false
        )
        store.saveWidgetTasks([first, second, third])

        let firstCompletion = OrbitoaWidgetIntentEngine.completeNextTask(in: store)
        XCTAssertEqual(firstCompletion.completedTask?.id, second.id)
        XCTAssertEqual(firstCompletion.completedTask?.isCompleted, true)
        XCTAssertEqual(firstCompletion.remainingIncompleteCount, 1)
        XCTAssertEqual(firstCompletion.totalCount, 3)
        XCTAssertTrue(firstCompletion.dialogMessage.contains("Focus sprint"))

        let secondCompletion = OrbitoaWidgetIntentEngine.completeNextTask(in: store)
        XCTAssertEqual(secondCompletion.completedTask?.id, third.id)
        XCTAssertEqual(secondCompletion.remainingIncompleteCount, 0)
        XCTAssertTrue(secondCompletion.dialogMessage.contains("All done"))

        let allDoneResult = OrbitoaWidgetIntentEngine.completeNextTask(in: store)
        XCTAssertNil(allDoneResult.completedTask)
        XCTAssertEqual(allDoneResult.totalCount, 3)
        XCTAssertTrue(allDoneResult.dialogMessage.contains("already completed"))
    }

    func testIntentEngineToggleTaskAndStartQuickFocus() {
        let store = OrbitoaSharedDefaults(suiteName: suiteName)
        let taskID = UUID()
        let task = WidgetTaskSnapshot(
            id: taskID, title: "Review inbox", emoji: "📥", badgeColorHex: "#FFF2B2",
            section: .anytime, startTime: nil, durationMinutes: 15, isCompleted: false
        )
        store.saveWidgetTasks([task])

        XCTAssertNil(OrbitoaWidgetIntentEngine.toggleTask(id: UUID(), in: store))

        let toggledOn = OrbitoaWidgetIntentEngine.toggleTask(id: taskID, in: store)
        XCTAssertEqual(toggledOn?.isCompleted, true)
        XCTAssertEqual(store.loadWidgetTasks().first?.isCompleted, true)

        let toggledOff = OrbitoaWidgetIntentEngine.toggleTask(id: taskID, in: store)
        XCTAssertEqual(toggledOff?.isCompleted, false)

        let fixedDate = Date(timeIntervalSince1970: 1_700_000_500)
        let clampedLow = OrbitoaWidgetIntentEngine.startQuickFocus(
            minutes: 0,
            title: "   ",
            in: store,
            referenceDate: fixedDate
        )
        XCTAssertEqual(clampedLow.totalSeconds, 60)
        XCTAssertEqual(clampedLow.remainingSeconds, 60)
        XCTAssertEqual(clampedLow.taskTitle, "Quick Focus")
        XCTAssertTrue(clampedLow.isRunning)

        let clampedHigh = OrbitoaWidgetIntentEngine.startQuickFocus(
            minutes: 999,
            title: "Deep study",
            soundscape: .rainOnWindow,
            in: store,
            referenceDate: fixedDate
        )
        XCTAssertEqual(clampedHigh.totalSeconds, 10_800)
        XCTAssertEqual(clampedHigh.taskTitle, "Deep study")
        XCTAssertEqual(clampedHigh.soundscape, .rainOnWindow)
        XCTAssertEqual(store.loadFocusSnapshot(), clampedHigh)
    }

    func testAppGroupWireFormatCompatibilityAndDeepLinks() throws {
        let store = OrbitoaSharedDefaults(suiteName: suiteName)
        let sampleDate = Date(timeIntervalSince1970: 1_700_000_000)
        let task = WidgetTaskSnapshot(
            id: UUID(),
            title: "Morning routine",
            emoji: "☀️",
            badgeColorHex: "#FFE6D4",
            section: .morning,
            startTime: sampleDate,
            durationMinutes: 30,
            isCompleted: false
        )
        store.saveWidgetTasks([task])

        let rawDefaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        let tasksData = try XCTUnwrap(rawDefaults.data(forKey: OrbitoaAppGroup.snapshotKey))
        let taskJSONArray = try XCTUnwrap(JSONSerialization.jsonObject(with: tasksData) as? [[String: Any]])
        let firstJSON = try XCTUnwrap(taskJSONArray.first)

        XCTAssertEqual(firstJSON["id"] as? String, task.id.uuidString)
        XCTAssertEqual(firstJSON["title"] as? String, "Morning routine")
        XCTAssertEqual(firstJSON["emoji"] as? String, "☀️")
        XCTAssertEqual(firstJSON["badgeColorHex"] as? String, "#FFE6D4")
        XCTAssertEqual(firstJSON["section"] as? String, "morning")
        XCTAssertEqual(firstJSON["durationMinutes"] as? Int, 30)
        XCTAssertEqual(firstJSON["isCompleted"] as? Bool, false)
        XCTAssertNotNil(firstJSON["startTime"] as? String)

        let focus = FocusActivitySnapshot(
            taskID: task.id,
            taskTitle: "Morning routine",
            taskEmoji: "☀️",
            totalSeconds: 1_800,
            remainingSeconds: 900,
            isRunning: true,
            soundscape: .lofiBeats,
            updatedAt: sampleDate
        )
        store.saveFocusSnapshot(focus)

        let focusData = try XCTUnwrap(rawDefaults.data(forKey: OrbitoaAppGroup.focusStateKey))
        let focusJSON = try XCTUnwrap(JSONSerialization.jsonObject(with: focusData) as? [String: Any])
        XCTAssertEqual(focusJSON["taskID"] as? String, task.id.uuidString)
        XCTAssertEqual(focusJSON["taskTitle"] as? String, "Morning routine")
        XCTAssertEqual(focusJSON["taskEmoji"] as? String, "☀️")
        XCTAssertEqual(focusJSON["totalSeconds"] as? Int, 1_800)
        XCTAssertEqual(focusJSON["remainingSeconds"] as? Int, 900)
        XCTAssertEqual(focusJSON["isRunning"] as? Bool, true)
        XCTAssertEqual(focusJSON["soundscape"] as? String, "lofiBeats")
        XCTAssertNotNil(focusJSON["updatedAt"] as? String)

        let todayURL = try XCTUnwrap(URL(string: "orbitoa://today"))
        let focusURL = try XCTUnwrap(URL(string: "orbitoa://focus"))
        XCTAssertEqual(OrbitoaDeepLink.parse(todayURL), .tab(.today))
        XCTAssertEqual(OrbitoaDeepLink.parse(focusURL), .tab(.focus))
    }
}
