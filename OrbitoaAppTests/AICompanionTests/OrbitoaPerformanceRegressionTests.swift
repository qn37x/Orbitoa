import Foundation
import SwiftData
import XCTest

@testable import OrbitoaApp

private actor CancellationProbeRuntime: GemmaInferenceRuntime {
    private(set) var sendCallCount = 0

    func initialize(configuration: GemmaRuntimeConfiguration, systemPrompt: String) async throws {}

    func send(parts: [GemmaMessagePart]) async throws -> String {
        sendCallCount += 1
        return "ok"
    }

    func resetConversation(systemPrompt: String) async throws {}
    func close() async {}
}

private struct NoopTaskStore: GemmaTaskStoreServing {
    func createTask(_ input: GemmaCreateTaskInput) async throws -> GemmaCreatedTaskResult {
        GemmaCreatedTaskResult(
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

    func addSubtasks(taskID: String, steps: [String]) async throws -> GemmaAddedSubtasksResult {
        GemmaAddedSubtasksResult(taskID: taskID, addedCount: steps.count, totalSubtaskCount: steps.count)
    }

    func listTodayTasks() async throws -> [GemmaTodayTaskSummary] { [] }
}

final class OrbitoaPerformanceRegressionTests: XCTestCase {
    func testZeroCopyWAVSliceMatchesFullDataAndComputesExactDuration() {
        let pcm = Data((0..<32_000).map { UInt8($0 & 0xFF) })
        let fullWAV = GemmaAudioWAVProcessor.makeWAVData(fromPCM16Data: pcm)
        let sliceWAV = GemmaAudioWAVProcessor.makeWAVData(fromPCM16Slice: pcm[...])
        XCTAssertEqual(fullWAV, sliceWAV)
        XCTAssertEqual(GemmaAudioWAVProcessor.durationSeconds(forWAVData: fullWAV), 1.0, accuracy: 0.001)

        let threeSecondPCM = Data(repeating: 0x11, count: 96_000)
        let threeSecondWAV = GemmaAudioWAVProcessor.makeWAVData(fromPCM16Data: threeSecondPCM)
        let chunks = GemmaAudioWAVProcessor.chunkWAVData(threeSecondWAV, maxDurationSeconds: 2, overlapSeconds: 0.5)
        XCTAssertEqual(chunks.count, 2)
        XCTAssertEqual(chunks[0].chunkIndex, 0)
        XCTAssertEqual(chunks[0].totalChunks, 2)
        XCTAssertEqual(chunks[0].durationSeconds, 2.0, accuracy: 0.01)
        XCTAssertEqual(chunks[1].durationSeconds, 1.5, accuracy: 0.01)
    }

    @MainActor
    func testFocusTimerThrottlesSnapshotWritesAndSyncsDisplayProperties() {
        let suite = "group.orbitoa.perf.focus.\(UUID().uuidString)"
        let defaults = OrbitoaSharedDefaults(suiteName: suite)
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

        // Ticks 1..14 should not write to UserDefaults on every second.
        for second in 1..<FocusTimerViewModel.snapshotPersistIntervalSeconds {
            currentTime = start.addingTimeInterval(TimeInterval(second))
            viewModel.tickOnce()
        }
        XCTAssertEqual(viewModel.state.remainingSeconds, 60 - (FocusTimerViewModel.snapshotPersistIntervalSeconds - 1))
        XCTAssertEqual(defaults.loadFocusSnapshot()?.remainingSeconds, 60)

        // Tick 15 hits the throttle boundary and persists the updated snapshot.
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

        let eveningTask = OrbitoaTask(
            title: "Evening stretch",
            section: .evening,
            scheduledDate: day,
            isCompleted: false
        )
        let morningDone = OrbitoaTask(
            title: "Morning run",
            section: .morning,
            scheduledDate: day,
            isCompleted: true
        )
        let morningOpen = OrbitoaTask(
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
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let viewModel = TodoInboxViewModel()

        let first = try XCTUnwrap(viewModel.createList(name: "Work", in: context))
        let second = try XCTUnwrap(viewModel.createList(name: "Home", in: context))
        XCTAssertEqual(first.sortOrder, 0)
        XCTAssertEqual(second.sortOrder, 1)

        let workTask = OrbitoaTask(title: "Ship PR", listID: first.id)
        let homeTask = OrbitoaTask(title: "Buy milk", listID: second.id)
        context.insert(workTask)
        context.insert(homeTask)
        try context.save()

        viewModel.deleteList(first, in: context, reassignTasksTo: second.id)
        XCTAssertEqual(workTask.listID, second.id)
        XCTAssertEqual(homeTask.listID, second.id)
    }

    func testGemmaPlannerEngineRespectsTaskCancellationBeforeRuntimeSend() async throws {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("orbitoa-cancel-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        let modelURL = dir.appendingPathComponent("test.litertlm")
        try Data([0x4C, 0x54, 0x52, 0x54]).write(to: modelURL)

        let runtime = CancellationProbeRuntime()
        let engine = GemmaPlannerEngine(
            runtime: runtime,
            capabilities: GemmaDeviceCapabilities(physicalMemoryBytes: 8 * 1024 * 1024 * 1024, isSimulator: false),
            taskToolRegistry: GemmaTaskToolRegistry(),
            observeMemoryWarnings: false,
            minimumModelBytes: 1
        )

        let cancelledTask = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try await engine.send(
                GemmaMultimodalRequest(text: "Plan my day"),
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
