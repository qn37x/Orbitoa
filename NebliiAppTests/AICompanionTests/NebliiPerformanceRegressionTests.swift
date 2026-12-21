import Foundation
import SwiftData
import XCTest

@testable import NebliiApp

private actor CancellationProbeRuntime: NebliiInferenceRuntime {
    private(set) var sendCallCount = 0

    func initialize(configuration: NebliiRuntimeConfiguration, systemPrompt: String) async throws {}

    func send(parts: [NebliiMessagePart]) async throws -> String {
        sendCallCount += 1
        return "ok"
    }

    func resetConversation(systemPrompt: String) async throws {}
    func close() async {}
}

private struct NoopTaskStore: NebliiTaskStoreServing {
    func createTask(_ input: NebliiCreateTaskInput) async throws -> NebliiCreatedTaskResult {
        NebliiCreatedTaskResult(
            taskID: UUID().uuidString,
            title: input.title,
            emoji: input.emoji,
            badgeColorHex: "#E8E2F9",
            durationMinutes: input.durationMinutes,
            scheduledStartISO: nil,
            sectionRaw: "anytime",
            subtaskCount: 0
        )
    }

    func addSubtasks(taskID: String, steps: [String]) async throws -> NebliiAddedSubtasksResult {
        NebliiAddedSubtasksResult(taskID: taskID, addedCount: steps.count, totalSubtaskCount: steps.count)
    }

    func listTodayTasks() async throws -> [NebliiTodayTaskSummary] { [] }
}

final class NebliiPerformanceRegressionTests: XCTestCase {
    @MainActor
    func testFocusTimerThrottlesSnapshotWritesAndSyncsDisplayProperties() {
        let suite = "group.neblii.perf.focus.\(UUID().uuidString)"
        let defaults = NebliiSharedDefaults(suiteName: suite)
        let start = Date(timeIntervalSince1970: 1_750_000_000)
        var currentTime = start
        let viewModel = FocusTimerViewModel(
            initialState: FocusTimerState(
                taskTitle: "Deep Work",
                taskEmoji: "🧠",
                badgeColor: .lavender,
                totalSeconds: 60,
                soundscape: .rainOnWindow
            ),
            sharedDefaults: defaults,
            now: { currentTime }
        )

        XCTAssertEqual(viewModel.displayPhase, .idle)
        XCTAssertEqual(viewModel.displayTaskTitle, "Deep Work")
        XCTAssertEqual(viewModel.displaySoundscape, .rainOnWindow)
        XCTAssertEqual(viewModel.displayPlannedMinutes, 1)

        viewModel.togglePlayPause()
        XCTAssertEqual(viewModel.displayPhase, .running)
        let initialSnapshotRemaining = defaults.loadFocusSnapshot()?.remainingSeconds
        XCTAssertEqual(initialSnapshotRemaining, 60)

        for second in 1..<FocusTimerViewModel.snapshotPersistIntervalSeconds {
            currentTime = start.addingTimeInterval(TimeInterval(second))
            viewModel.tickOnce()
        }
        XCTAssertEqual(viewModel.state.remainingSeconds, 60 - (FocusTimerViewModel.snapshotPersistIntervalSeconds - 1))
        XCTAssertEqual(defaults.loadFocusSnapshot()?.remainingSeconds, 60)

        currentTime = start.addingTimeInterval(TimeInterval(FocusTimerViewModel.snapshotPersistIntervalSeconds))
        viewModel.tickOnce()
        XCTAssertEqual(
            defaults.loadFocusSnapshot()?.remainingSeconds,
            60 - FocusTimerViewModel.snapshotPersistIntervalSeconds
        )
    }

    @MainActor
    func testTodayPlannerCachedFormattersAndSinglePassGrouping() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        calendar.locale = Locale(identifier: "en_US_POSIX")
        let day = calendar.date(from: DateComponents(year: 2026, month: 12, day: 16)) ?? Date()

        let viewModel = TodayPlannerViewModel(selectedDate: day, calendar: calendar)
        XCTAssertEqual(viewModel.selectedDayTitle, "Wednesday")
        XCTAssertEqual(viewModel.selectedMonthYearTitle, "DECEMBER 2026")

        let eveningTask = NebliiTask(
            title: "Evening stretch",
            section: .evening,
            scheduledDate: day,
            isCompleted: false
        )
        let morningDone = NebliiTask(
            title: "Morning run",
            section: .morning,
            scheduledDate: day,
            isCompleted: true
        )
        let morningOpen = NebliiTask(
            title: "Plan sprint",
            section: .morning,
            scheduledDate: day,
            isCompleted: false
        )

        let allGroups = viewModel.groupedTasks(from: [eveningTask, morningDone, morningOpen])
        XCTAssertEqual(allGroups.map(\.section), [.morning, .evening])
        XCTAssertEqual(allGroups[0].tasks.count, 2)

        viewModel.showCompleted = false
        let openGroups = viewModel.groupedTasks(from: [eveningTask, morningDone, morningOpen])
        XCTAssertEqual(openGroups.map(\.section), [.morning, .evening])
        XCTAssertEqual(openGroups[0].tasks.map(\.title), ["Plan sprint"])
    }

    @MainActor
    func testTodoInboxBoundedSortOrderAndPredicateReassignment() throws {
        let container = try NebliiModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let viewModel = TodoInboxViewModel()

        let first = try XCTUnwrap(viewModel.createList(name: "Work", in: context))
        let second = try XCTUnwrap(viewModel.createList(name: "Home", in: context))
        XCTAssertEqual(first.sortOrder, 0)
        XCTAssertEqual(second.sortOrder, 1)

        let workTask = NebliiTask(title: "Ship PR", listID: first.id)
        let homeTask = NebliiTask(title: "Buy milk", listID: second.id)
        context.insert(workTask)
        context.insert(homeTask)
        try context.save()

        viewModel.deleteList(first, in: context, reassignTasksTo: second.id)
        XCTAssertEqual(workTask.listID, second.id)
        XCTAssertEqual(homeTask.listID, second.id)
    }

    func testNebliiPlannerEngineRespectsTaskCancellationBeforeRuntimeSend() async throws {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("neblii-cancel-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        let modelURL = dir.appendingPathComponent("test.safetensors")
        try Data([0x4E, 0x42, 0x4C, 0x49]).write(to: modelURL)

        let runtime = CancellationProbeRuntime()
        let engine = NebliiPlannerEngine(
            runtime: runtime,
            capabilities: NebliiDeviceCapabilities(physicalMemoryBytes: 8 * 1024 * 1024 * 1024, isSimulator: false),
            taskToolRegistry: NebliiTaskToolRegistry(),
            observeMemoryWarnings: false,
            minimumModelBytes: 1
        )

        let cancelledTask = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try await engine.send(
                NebliiMultimodalRequest(text: "Plan my day"),
                modelURL: modelURL,
                taskStore: NoopTaskStore()
            )
        }

        do {
            _ = try await cancelledTask.value
            XCTFail("Expected CancellationError")
        } catch is CancellationError {
            let calls = await runtime.sendCallCount
            XCTAssertEqual(calls, 0)
        }
    }
}
