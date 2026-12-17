import Foundation
import SwiftData
import SwiftUI
import XCTest

@testable import OrbitoaApp

final class FocusTimerViewModelTests: XCTestCase {
    private var suiteName: String = ""

    override func setUp() {
        super.setUp()
        suiteName = "group.com.orbitoa.focustests.\(UUID().uuidString)"
    }

    override func tearDown() {
        if !suiteName.isEmpty {
            UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName)
        }
        suiteName = ""
        super.tearDown()
    }

    private func makeDefaults() -> OrbitoaSharedDefaults {
        OrbitoaSharedDefaults(suiteName: suiteName)
    }

    @MainActor
    func testViewModelConfigureBoundsAndTimeControls() async {
        let defaults = makeDefaults()
        let viewModel = FocusTimerViewModel(soundscapeService: FocusSoundscapeSpy(), sharedDefaults: defaults)
        viewModel.configureQuickSession(title: "Focus Sprint", emoji: "🎯", minutes: 15)
        XCTAssertEqual(viewModel.state.taskTitle, "Focus Sprint")
        XCTAssertEqual(viewModel.state.totalSeconds, 900)
        XCTAssertEqual(viewModel.subtitleText, "15 min focus")
        XCTAssertNil(viewModel.linkedTask)

        viewModel.configureQuickSession(title: "Tiny", emoji: "⚡", minutes: 0)
        XCTAssertEqual(viewModel.state.totalSeconds, 60)
        XCTAssertFalse(viewModel.canDecreaseTime)
        XCTAssertTrue(viewModel.canIncreaseTime)

        viewModel.configureQuickSession(title: "Huge", emoji: "🏔️", minutes: 500)
        XCTAssertEqual(viewModel.state.totalSeconds, 10_800)
        XCTAssertTrue(viewModel.canDecreaseTime)
        XCTAssertFalse(viewModel.canIncreaseTime)

        let aboveMin = FocusTimerViewModel(initialState: FocusTimerState(totalSeconds: 61), sharedDefaults: defaults)
        XCTAssertTrue(aboveMin.canDecreaseTime)
        let belowMax = FocusTimerViewModel(
            initialState: FocusTimerState(totalSeconds: 10_799), sharedDefaults: defaults
        )
        XCTAssertTrue(belowMax.canIncreaseTime)
        belowMax.completeEarly()
        XCTAssertFalse(belowMax.canDecreaseTime)
        XCTAssertFalse(belowMax.canIncreaseTime)

        let unscheduled = OrbitoaTask(title: "Inbox zero", emoji: "📥", durationMinutes: 20)
        viewModel.configure(for: unscheduled)
        XCTAssertNil(viewModel.taskTimeRangeText)
        XCTAssertEqual(viewModel.subtitleText, "20 min focus")

        let taskStart = Date(timeIntervalSince1970: 1_700_000_000)
        let task = OrbitoaTask(
            title: "Laundry", emoji: "🧺", badgeColor: .cream, section: .morning,
            scheduledDate: taskStart, startTime: taskStart, durationMinutes: 30
        )
        viewModel.configure(for: task)
        XCTAssertEqual(viewModel.state.taskID, task.id)
        XCTAssertEqual(viewModel.state.taskTitle, "Laundry")
        XCTAssertEqual(viewModel.state.taskEmoji, "🧺")
        XCTAssertEqual(viewModel.state.totalSeconds, 1_800)
        XCTAssertNotNil(viewModel.taskTimeRangeText)
        XCTAssertTrue(viewModel.taskTimeRangeText?.contains("→") ?? false)
        XCTAssertEqual(viewModel.subtitleText, viewModel.taskTimeRangeText)
    }

    @MainActor
    func testViewModelPlayPauseSoundscapeTickAndSnapshot() async {
        let spy = FocusSoundscapeSpy()
        let defaults = makeDefaults()
        let fixedStart = Date(timeIntervalSince1970: 1_700_000_000)
        var currentNow = fixedStart
        let viewModel = FocusTimerViewModel(soundscapeService: spy, sharedDefaults: defaults, now: { currentNow })
        viewModel.selectSoundscape(.rainOnWindow)
        XCTAssertEqual(viewModel.state.soundscape, .rainOnWindow)
        XCTAssertTrue(spy.startedSoundscapes.isEmpty)
        XCTAssertFalse(viewModel.isSoundscapeActive)

        viewModel.togglePlayPause()
        XCTAssertEqual(viewModel.state.phase, .running)
        XCTAssertEqual(spy.startedSoundscapes, [.rainOnWindow])
        XCTAssertEqual(viewModel.sessionStartedAt, fixedStart)
        XCTAssertTrue(viewModel.isSoundscapeActive)
        let runningSnapshot = defaults.loadFocusSnapshot()
        XCTAssertEqual(runningSnapshot?.taskID, viewModel.state.taskID)
        XCTAssertEqual(runningSnapshot?.isRunning, true)
        XCTAssertEqual(runningSnapshot?.soundscape, .rainOnWindow)
        viewModel.selectSoundscape(.silence)
        XCTAssertFalse(viewModel.isSoundscapeActive)
        viewModel.selectSoundscape(.lofiBeats)
        XCTAssertEqual(spy.startedSoundscapes.last, .lofiBeats)
        XCTAssertTrue(viewModel.isSoundscapeActive)
        viewModel.adjustTime(minutes: 5)
        XCTAssertEqual(viewModel.state.totalSeconds, 2_100)
        XCTAssertEqual(defaults.loadFocusSnapshot()?.totalSeconds, 2_100)
        viewModel.tickOnce()
        XCTAssertEqual(viewModel.state.remainingSeconds, 2_099)
        XCTAssertFalse(viewModel.isShowingCompletionSummary)
        viewModel.togglePlayPause()
        XCTAssertEqual(viewModel.state.phase, .paused)
        XCTAssertEqual(spy.stopCount, 1)
        XCTAssertFalse(viewModel.isSoundscapeActive)
        XCTAssertEqual(defaults.loadFocusSnapshot()?.isRunning, false)
        currentNow = fixedStart.addingTimeInterval(30)
        viewModel.togglePlayPause()
        XCTAssertEqual(viewModel.state.phase, .running)
        XCTAssertEqual(viewModel.sessionStartedAt, fixedStart)
        viewModel.isSoundscapePickerPresented = true
        viewModel.isPresetPickerPresented = true
        viewModel.completeEarly()
        XCTAssertEqual(viewModel.state.phase, .completed)
        XCTAssertEqual(viewModel.state.remainingSeconds, 0)
        XCTAssertEqual(viewModel.state.elapsedSeconds, 1)
        XCTAssertFalse(viewModel.isSoundscapePickerPresented)
        XCTAssertFalse(viewModel.isPresetPickerPresented)
        XCTAssertTrue(viewModel.isShowingCompletionSummary)
        viewModel.togglePlayPause()
        XCTAssertEqual(viewModel.state.phase, .completed)
        viewModel.reset()
        XCTAssertEqual(viewModel.state.phase, .idle)
        XCTAssertEqual(viewModel.state.elapsedSeconds, 0)
        XCTAssertNil(viewModel.sessionStartedAt)
        XCTAssertFalse(viewModel.isShowingCompletionSummary)
    }

    @MainActor
    func testViewModelFinishSessionPersistsRecordMarksTaskAndTrophy() async throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let defaults = makeDefaults()
        let task = OrbitoaTask(title: "Laundry", emoji: "🧺", badgeColor: .cream, durationMinutes: 25)
        let deepDiver = TrophyRecord(kind: .deepDiver, progressCount: 4, isUnlocked: false)
        context.insert(task)
        context.insert(deepDiver)
        try context.save()

        let startDate = Date(timeIntervalSince1970: 1_700_050_000)
        let viewModel = FocusTimerViewModel(
            soundscapeService: FocusSoundscapeSpy(), sharedDefaults: defaults, now: { startDate }
        )
        viewModel.configure(for: task)
        viewModel.selectSoundscape(.lofiBeats)
        viewModel.togglePlayPause()
        viewModel.tickOnce()
        viewModel.tickOnce()

        let record = viewModel.finishSession(in: context, markTaskComplete: true)
        XCTAssertEqual(record.taskID, task.id)
        XCTAssertEqual(record.taskTitle, "Laundry")
        XCTAssertEqual(record.taskEmoji, "🧺")
        XCTAssertEqual(record.plannedMinutes, 25)
        XCTAssertEqual(record.elapsedSeconds, 2)
        XCTAssertEqual(record.soundscape, .lofiBeats)
        XCTAssertTrue(record.didComplete)
        XCTAssertEqual(record.startedAt, startDate)
        XCTAssertNotNil(record.completedAt)
        XCTAssertTrue(task.isCompleted)
        XCTAssertNotNil(task.completedAt)
        XCTAssertEqual(deepDiver.progressCount, 5)
        XCTAssertTrue(deepDiver.isUnlocked)
        XCTAssertTrue(viewModel.didNewlyUnlockDeepDiver)
        XCTAssertTrue(viewModel.isShowingCompletionSummary)
        let savedRecords = try context.fetch(FetchDescriptor<FocusSessionRecord>())
        XCTAssertEqual(savedRecords.count, 1)
        XCTAssertEqual(savedRecords.first?.id, record.id)
        XCTAssertEqual(defaults.loadFocusSnapshot()?.isRunning, false)
        XCTAssertEqual(defaults.loadFocusSnapshot()?.remainingSeconds, 0)

        let secondTask = OrbitoaTask(title: "Read book", emoji: "📖", durationMinutes: 15)
        context.insert(secondTask)
        try context.save()
        viewModel.configure(for: secondTask)
        let secondRecord = viewModel.finishSession(in: context, markTaskComplete: false)
        XCTAssertFalse(secondTask.isCompleted)
        XCTAssertFalse(viewModel.didNewlyUnlockDeepDiver)
        XCTAssertEqual(deepDiver.progressCount, 6)
        XCTAssertEqual(secondRecord.taskID, secondTask.id)
    }

    @MainActor
    func testViewModelFinishSessionResolvesTaskIDAndMissingTrophy() async throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let task = OrbitoaTask(title: "Write notes", emoji: "📝", durationMinutes: 10)
        context.insert(task)
        try context.save()
        let doneDate = Date(timeIntervalSince1970: 1_700_060_000)
        let state = FocusTimerState(
            taskID: task.id, taskTitle: task.title, taskEmoji: task.emoji, totalSeconds: 600,
            remainingSeconds: 580, elapsedSeconds: 20, phase: .running
        )
        let viewModel = FocusTimerViewModel(initialState: state, sharedDefaults: makeDefaults(), now: { doneDate })
        viewModel.isSoundscapePickerPresented = true
        viewModel.isPresetPickerPresented = true
        let record = viewModel.finishSession(in: context, markTaskComplete: true)
        XCTAssertTrue(task.isCompleted)
        XCTAssertFalse(viewModel.didNewlyUnlockDeepDiver)
        XCTAssertFalse(viewModel.isSoundscapePickerPresented)
        XCTAssertFalse(viewModel.isPresetPickerPresented)
        XCTAssertEqual(record.startedAt, doneDate.addingTimeInterval(-20))
        let repeatFinish = viewModel.finishSession(in: context, markTaskComplete: true)
        XCTAssertTrue(task.isCompleted)
        XCTAssertEqual(repeatFinish.taskID, task.id)
    }

    @MainActor
    func testViewModelTickOnceClearsPickersOnCompletion() async {
        let state = FocusTimerState(
            taskTitle: "Final second", totalSeconds: 60, remainingSeconds: 1, elapsedSeconds: 59, phase: .running
        )
        let viewModel = FocusTimerViewModel(initialState: state, sharedDefaults: makeDefaults())
        viewModel.isSoundscapePickerPresented = true
        viewModel.isPresetPickerPresented = true

        viewModel.tickOnce()
        XCTAssertEqual(viewModel.state.phase, .completed)
        XCTAssertFalse(viewModel.isSoundscapePickerPresented)
        XCTAssertFalse(viewModel.isPresetPickerPresented)
        XCTAssertTrue(viewModel.isShowingCompletionSummary)
    }

    @MainActor
    func testViewModelAsyncTimerLoopTicksToCompletion() async throws {
        let spy = FocusSoundscapeSpy()
        let shortState = FocusTimerState(
            taskTitle: "Micro sprint", taskEmoji: "✨", badgeColor: .lavender, totalSeconds: 3,
            remainingSeconds: 3, soundscape: .softPiano
        )
        let viewModel = FocusTimerViewModel(
            initialState: shortState, soundscapeService: spy,
            sharedDefaults: makeDefaults(), tickNanoseconds: 10_000_000
        )
        viewModel.togglePlayPause()
        XCTAssertEqual(viewModel.state.phase, .running)
        for _ in 0..<120 where viewModel.state.phase != .completed {
            try await Task.sleep(nanoseconds: 15_000_000)
        }
        XCTAssertEqual(viewModel.state.phase, .completed)
        XCTAssertEqual(viewModel.state.remainingSeconds, 0)
        XCTAssertEqual(viewModel.state.elapsedSeconds, 3)
        XCTAssertTrue(viewModel.isShowingCompletionSummary)
        XCTAssertGreaterThanOrEqual(spy.stopCount, 1)
    }
}

private final class FocusSoundscapeSpy: FocusSoundscapePlaying, @unchecked Sendable {
    private let lock = NSLock()
    private var started: [SoundscapeKind] = []
    private var stops: Int = 0

    var startedSoundscapes: [SoundscapeKind] { lock.withLock { started } }
    var stopCount: Int { lock.withLock { stops } }
    func start(soundscape: SoundscapeKind) { lock.withLock { started.append(soundscape) } }
    func stop() { lock.withLock { stops += 1 } }
}
