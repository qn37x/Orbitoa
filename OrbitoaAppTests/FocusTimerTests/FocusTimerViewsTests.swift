import Foundation
import SwiftData
import SwiftUI
import XCTest

@testable import OrbitoaApp

final class FocusTimerViewsTests: XCTestCase {
    private var suiteName: String = ""

    override func setUp() {
        super.setUp()
        suiteName = "group.com.orbitoa.focusviewtests.\(UUID().uuidString)"
    }

    override func tearDown() {
        if !suiteName.isEmpty {
            UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName)
        }
        suiteName = ""
        super.tearDown()
    }

    @MainActor
    func testFocusViewsInstantiateCleanlyAcrossStates() async throws {
        _ = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let defaults = OrbitoaSharedDefaults(suiteName: suiteName)
        let viewModel = FocusTimerViewModel(sharedDefaults: defaults)
        let task = OrbitoaTask(title: "Laundry", emoji: "🧺", badgeColor: .cream, durationMinutes: 30)

        let timerView = FocusTimerView(viewModel: viewModel, initialTask: task)
        XCTAssertEqual(viewModel.state.taskTitle, "Laundry")
        _ = timerView.body

        let defaultTimerView = FocusTimerView(initialTask: task)
        _ = defaultTimerView.body

        let ringIdle = FocusRingView(progress: 0.0, emoji: "🧺", badgeColor: .cream, isRunning: false)
        let ringMid = FocusRingView(progress: 0.72, emoji: "🧺", badgeColor: .lavender, isRunning: true)
        let ringNaN = FocusRingView(progress: .nan, emoji: "🎯", badgeColor: .mint, isRunning: false)
        XCTAssertEqual(ringIdle.normalizedProgress, 0.0, accuracy: 0.0001)
        XCTAssertEqual(ringMid.normalizedProgress, 0.72, accuracy: 0.0001)
        XCTAssertEqual(ringNaN.normalizedProgress, 0.0, accuracy: 0.0001)
        _ = ringIdle.body
        _ = ringMid.body
        _ = ringNaN.body

        _ = FocusEqualizerView(isAnimating: true).body
        _ = FocusEqualizerView(isAnimating: false).body
        _ = FocusSoundscapeSheet(selectedSoundscape: .lofiBeats) { _ in }.body

        let presetWithTasks = FocusPresetSheet(
            activeTasks: [task],
            selectedTaskID: task.id,
            selectedMinutes: 30,
            onSelectPreset: { _ in },
            onSelectTask: { _ in }
        )
        let presetEmpty = FocusPresetSheet(
            activeTasks: [],
            selectedTaskID: nil,
            selectedMinutes: 25,
            onSelectPreset: { _ in },
            onSelectTask: { _ in }
        )
        XCTAssertEqual(presetWithTasks.activeTasks.count, 1)
        XCTAssertTrue(presetEmpty.activeTasks.isEmpty)
        _ = presetWithTasks.body
        _ = presetEmpty.body

        let record = FocusSessionRecord(
            taskID: task.id,
            taskTitle: "Laundry",
            taskEmoji: "🧺",
            plannedMinutes: 30,
            elapsedSeconds: 1_510,
            soundscape: .lofiBeats,
            didComplete: true
        )
        let completionView = FocusCompletionView(
            record: record,
            badgeColor: .cream,
            didUnlockDeepDiver: true
        ) {}
        _ = completionView.body
    }

    @MainActor
    func testInitialTaskInitializerSetsStateImmediatelyWithoutClobberingPresets() {
        let defaults = OrbitoaSharedDefaults(suiteName: suiteName)
        let spy = FocusViewSoundscapeSpy()
        let startTime = Date(timeIntervalSince1970: 1_700_000_000)
        let task = OrbitoaTask(
            title: "Deep Study",
            emoji: "📚",
            badgeColor: .lavender,
            section: .day,
            scheduledDate: startTime,
            startTime: startTime,
            durationMinutes: 45
        )

        let viewModel = FocusTimerViewModel(
            initialTask: task,
            soundscapeService: spy,
            sharedDefaults: defaults
        )
        XCTAssertEqual(viewModel.state.taskID, task.id)
        XCTAssertEqual(viewModel.state.taskTitle, "Deep Study")
        XCTAssertEqual(viewModel.state.taskEmoji, "📚")
        XCTAssertEqual(viewModel.state.badgeColor, .lavender)
        XCTAssertEqual(viewModel.state.totalSeconds, 2_700)
        XCTAssertEqual(viewModel.state.remainingSeconds, 2_700)
        XCTAssertEqual(viewModel.state.phase, .idle)
        XCTAssertEqual(viewModel.linkedTask?.id, task.id)
        XCTAssertNotNil(viewModel.taskTimeRangeText)
        XCTAssertEqual(spy.stopCount, 0)
        XCTAssertNil(defaults.loadFocusSnapshot())

        viewModel.configureQuickSession(title: "Focus session", emoji: "🎯", minutes: 15)
        XCTAssertEqual(viewModel.state.plannedMinutes, 15)
        XCTAssertNil(viewModel.state.taskID)

        let redrawnView = FocusTimerView(viewModel: viewModel, initialTask: task)
        _ = redrawnView.body
        XCTAssertEqual(viewModel.state.plannedMinutes, 15)
        XCTAssertEqual(viewModel.state.taskTitle, "Focus session")
        XCTAssertNil(viewModel.state.taskID)
    }
}

private final class FocusViewSoundscapeSpy: FocusSoundscapePlaying, @unchecked Sendable {
    private let lock = NSLock()
    private var stops: Int = 0

    var stopCount: Int { lock.withLock { stops } }
    func start(soundscape: SoundscapeKind) {}
    func stop() { lock.withLock { stops += 1 } }
}
