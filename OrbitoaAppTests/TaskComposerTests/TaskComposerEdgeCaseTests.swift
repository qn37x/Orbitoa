import Foundation
import SwiftData
import XCTest

@testable import OrbitoaApp

private enum StubCaptureOutcome: Sendable {
    case transcript(String)
    case captureError(TaskVoiceCaptureError)
    case cancellationError
    case unexpectedError
}

private enum StubUnexpectedError: Error, LocalizedError, Sendable {
    case audioSessionInterrupted

    var errorDescription: String? {
        "Audio session interrupted"
    }
}

private struct StubVoiceCaptureClient: TaskVoiceCaptureClient {
    let authorizedResult: Bool
    let outcome: StubCaptureOutcome

    func requestAuthorization() async -> Bool {
        authorizedResult
    }

    func captureSampleTranscript() async throws -> String {
        switch outcome {
        case .transcript(let text):
            return text
        case .captureError(let error):
            throw error
        case .cancellationError:
            throw CancellationError()
        case .unexpectedError:
            throw StubUnexpectedError.audioSessionInterrupted
        }
    }
}

private final class SuspendingVoiceCaptureClient: TaskVoiceCaptureClient, @unchecked Sendable {
    private let lock = NSLock()
    private var captureStartedContinuation: CheckedContinuation<Void, Never>?
    private var transcriptContinuation: CheckedContinuation<String, Error>?
    private var hasStarted = false
    private var hasFinished = false
    private var didCancelCapture = false

    var wasCancelled: Bool {
        lock.lock()
        defer { lock.unlock() }
        return didCancelCapture
    }

    func requestAuthorization() async -> Bool {
        true
    }

    func waitUntilCaptureStarts() async {
        await withCheckedContinuation { continuation in
            lock.lock()
            if hasStarted {
                lock.unlock()
                continuation.resume()
                return
            }
            captureStartedContinuation = continuation
            lock.unlock()
        }
    }

    func captureSampleTranscript() async throws -> String {
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                lock.lock()
                hasStarted = true
                let started = captureStartedContinuation
                captureStartedContinuation = nil
                if Task.isCancelled || hasFinished {
                    hasFinished = true
                    lock.unlock()
                    started?.resume()
                    continuation.resume(throwing: CancellationError())
                    return
                }
                transcriptContinuation = continuation
                lock.unlock()
                started?.resume()
            }
        } onCancel: {
            lock.lock()
            didCancelCapture = true
            hasFinished = true
            let activeContinuation = transcriptContinuation
            transcriptContinuation = nil
            lock.unlock()
            activeContinuation?.resume(throwing: CancellationError())
        }
    }
}

final class TaskComposerEdgeCaseTests: XCTestCase {
    func testVoiceCaptureAndComposerErrorDescriptionsAndPresets() {
        XCTAssertFalse(TaskVoiceCaptureError.notAuthorized.errorDescription?.isEmpty ?? true)
        XCTAssertFalse(TaskVoiceCaptureError.recognizerUnavailable.errorDescription?.isEmpty ?? true)
        XCTAssertFalse(TaskVoiceCaptureError.emptyTranscript.errorDescription?.isEmpty ?? true)
        XCTAssertEqual(
            TaskVoiceCaptureError.captureFailed("Mic offline").errorDescription,
            "Mic offline"
        )
        XCTAssertFalse(TaskComposerError.emptyTitle.errorDescription?.isEmpty ?? true)

        XCTAssertEqual(TaskComposerViewModel.presetLabel(for: 15), "15m")
        XCTAssertEqual(TaskComposerViewModel.presetLabel(for: 30), "30m")
        XCTAssertEqual(TaskComposerViewModel.presetLabel(for: 45), "45m")
        XCTAssertEqual(TaskComposerViewModel.presetLabel(for: 60), "1h")
        XCTAssertEqual(TaskComposerViewModel.presetLabel(for: 90), "90m")
    }

    @MainActor
    func testMockClientNotAuthorizedPrecedenceAndLiveClientInit() async {
        let client = MockTaskVoiceCaptureClient(
            isAuthorized: false,
            sampleTranscript: "Ignored",
            failureMessage: "Should not trigger"
        )
        do {
            _ = try await client.captureSampleTranscript()
            XCTFail("Expected notAuthorized before failureMessage")
        } catch let error as TaskVoiceCaptureError {
            XCTAssertEqual(error, .notAuthorized)
        } catch {
            XCTFail("Unexpected error type: \(error)")
        }

        let defaultClient = MockTaskVoiceCaptureClient()
        XCTAssertTrue(defaultClient.isAuthorized)
        XCTAssertFalse(defaultClient.sampleTranscript.isEmpty)
        XCTAssertNil(defaultClient.failureMessage)
        _ = LiveTaskVoiceCaptureClient()
    }

    @MainActor
    func testStartVoiceCaptureListeningGuardAndErrorBranches() async {
        let listeningVM = TaskComposerViewModel(
            voiceClient: StubVoiceCaptureClient(authorizedResult: false, outcome: .transcript("Never"))
        )
        listeningVM.voiceState = .listening
        await listeningVM.startVoiceCapture()
        XCTAssertEqual(listeningVM.voiceState, .listening)
        XCTAssertEqual(listeningVM.title, "")

        let thrownDeniedVM = TaskComposerViewModel(
            voiceClient: StubVoiceCaptureClient(
                authorizedResult: true,
                outcome: .captureError(.notAuthorized)
            )
        )
        await thrownDeniedVM.startVoiceCapture()
        XCTAssertEqual(thrownDeniedVM.voiceState, .denied)

        let unavailableVM = TaskComposerViewModel(
            voiceClient: StubVoiceCaptureClient(
                authorizedResult: true,
                outcome: .captureError(.recognizerUnavailable)
            )
        )
        await unavailableVM.startVoiceCapture()
        XCTAssertEqual(
            unavailableVM.voiceState,
            .failed(TaskVoiceCaptureError.recognizerUnavailable.localizedDescription)
        )

        let unexpectedVM = TaskComposerViewModel(
            voiceClient: StubVoiceCaptureClient(authorizedResult: true, outcome: .unexpectedError)
        )
        await unexpectedVM.startVoiceCapture()
        XCTAssertEqual(unexpectedVM.voiceState, .failed("Audio session interrupted"))

        let cancelledVM = TaskComposerViewModel(
            voiceClient: StubVoiceCaptureClient(authorizedResult: true, outcome: .cancellationError)
        )
        await cancelledVM.startVoiceCapture()
        XCTAssertEqual(cancelledVM.voiceState, .idle)
    }

    @MainActor
    func testCancelVoiceCaptureResetsStateCleanlyWithoutError() async {
        let suspendingClient = SuspendingVoiceCaptureClient()
        let viewModel = TaskComposerViewModel(voiceClient: suspendingClient)
        viewModel.title = "Keep existing title"

        let captureTask = Task {
            await viewModel.startVoiceCapture()
        }
        await suspendingClient.waitUntilCaptureStarts()
        XCTAssertEqual(viewModel.voiceState, .listening)

        viewModel.cancelVoiceCapture()
        await captureTask.value

        XCTAssertTrue(suspendingClient.wasCancelled)
        XCTAssertEqual(viewModel.voiceState, .idle)
        XCTAssertEqual(viewModel.title, "Keep existing title")

        let beginClient = SuspendingVoiceCaptureClient()
        let beginVM = TaskComposerViewModel(voiceClient: beginClient)
        beginVM.beginVoiceCapture()
        await beginClient.waitUntilCaptureStarts()
        XCTAssertEqual(beginVM.voiceState, .listening)

        beginVM.cancelVoiceCapture()
        await Task.yield()
        XCTAssertTrue(beginClient.wasCancelled)
        XCTAssertEqual(beginVM.voiceState, .idle)
    }

    @MainActor
    func testInitDefaultsComputedPropertiesStyleAndTranscriptBranches() async {
        let calendar = Calendar.current
        let anytimeVM = TaskComposerViewModel(
            defaultSection: .anytime,
            voiceClient: MockTaskVoiceCaptureClient()
        )
        XCTAssertNil(anytimeVM.scheduledDate)
        XCTAssertFalse(anytimeVM.includeStartTime)
        XCTAssertEqual(calendar.component(.hour, from: anytimeVM.startTime), 9)
        XCTAssertEqual(anytimeVM.categoryText, "")
        anytimeVM.categoryText = "   "
        XCTAssertNil(anytimeVM.categoryName)
        anytimeVM.categoryText = "Focus"
        XCTAssertEqual(anytimeVM.categoryName, "Focus")
        XCTAssertEqual(anytimeVM.scheduledDateValue, calendar.startOfDay(for: Date()))

        let dayVM = TaskComposerViewModel(defaultSection: .day, voiceClient: MockTaskVoiceCaptureClient())
        XCTAssertNotNil(dayVM.scheduledDate)
        XCTAssertEqual(calendar.component(.hour, from: dayVM.startTime), 12)

        let customDay = calendar.date(byAdding: .day, value: 2, to: calendar.startOfDay(for: Date()))
        let datedAnytimeVM = TaskComposerViewModel(
            defaultSection: .anytime,
            defaultDate: customDay,
            voiceClient: MockTaskVoiceCaptureClient()
        )
        XCTAssertEqual(datedAnytimeVM.scheduledDate, customDay)

        anytimeVM.title = "Pay bills"
        anytimeVM.applyInferredVisualStyle()
        XCTAssertEqual(anytimeVM.emoji, "💳")
        XCTAssertEqual(anytimeVM.badgeColor, .butter)

        anytimeVM.applyVoiceTranscript("for 45 minutes in the evening")
        XCTAssertEqual(anytimeVM.title, "Pay bills")
        XCTAssertEqual(anytimeVM.section, .evening)
        XCTAssertEqual(anytimeVM.durationMinutes, 45)
        XCTAssertNotNil(anytimeVM.scheduledDate)
        XCTAssertFalse(anytimeVM.includeStartTime)

        datedAnytimeVM.applyVoiceTranscript("Call Alex at 2:15 pm")
        XCTAssertEqual(datedAnytimeVM.scheduledDate, customDay)
        XCTAssertTrue(datedAnytimeVM.includeStartTime)
        XCTAssertEqual(calendar.component(.hour, from: datedAnytimeVM.startTime), 14)
        XCTAssertEqual(calendar.component(.minute, from: datedAnytimeVM.startTime), 15)
    }

    @MainActor
    func testBreakdownDeduplicationEditInitSortingAndRemoveOverload() async {
        let vm = TaskComposerViewModel(voiceClient: MockTaskVoiceCaptureClient())
        vm.title = "Do laundry"
        vm.addCustomSubtask("  gather clothes and sort lights from darks  ")
        vm.generateBreakdownSuggestions()
        XCTAssertEqual(vm.draftSubtasks.count, 4)

        if let first = vm.draftSubtasks.first {
            vm.removeDraftSubtask(first)
            XCTAssertEqual(vm.draftSubtasks.count, 3)
        }

        let existing = OrbitoaTask(title: "Old", durationMinutes: 0, subtasks: [
            SubTask(title: "Second", sortOrder: 1),
            SubTask(title: "First", sortOrder: 0)
        ])
        let editVM = TaskComposerViewModel(editingTask: existing, voiceClient: MockTaskVoiceCaptureClient())
        XCTAssertEqual(editVM.durationMinutes, 1)
        XCTAssertFalse(editVM.includeStartTime)
        XCTAssertEqual(editVM.draftSubtasks.map(\.title), ["First", "Second"])
    }

    @MainActor
    func testSaveTaskClampingScheduleResolutionAndToggleOffOrphanDeletion() async throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let calendar = Calendar.current

        let vm = TaskComposerViewModel(defaultSection: .anytime, voiceClient: MockTaskVoiceCaptureClient())
        vm.title = "   "
        XCTAssertThrowsError(try vm.saveTask(in: context)) { error in
            XCTAssertEqual(error as? TaskComposerError, .emptyTitle)
        }
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<OrbitoaTask>()), 0)

        vm.title = "Deep focus"
        vm.notes = "   "
        vm.categoryName = "   "
        vm.durationMinutes = -5
        vm.includeStartTime = true
        vm.startTime = calendar.date(bySettingHour: 14, minute: 30, second: 0, of: Date()) ?? Date()
        vm.addCustomSubtask("Valid step")
        vm.draftSubtasks.append(TaskDraftSubtask(title: "   ", isIncluded: true))

        let saved = try vm.saveTask(in: context)
        XCTAssertEqual(saved.notes, "")
        XCTAssertNil(saved.categoryName)
        XCTAssertEqual(saved.durationMinutes, 1)
        XCTAssertEqual(saved.section, .day)
        XCTAssertNotNil(saved.scheduledDate)
        XCTAssertNotNil(saved.startTime)
        XCTAssertEqual(saved.subtasks.count, 1)

        let unscheduledVM = TaskComposerViewModel(
            defaultSection: .anytime,
            voiceClient: MockTaskVoiceCaptureClient()
        )
        unscheduledVM.title = "Anytime task"
        let savedUnscheduled = try unscheduledVM.saveTask(in: context)
        XCTAssertNil(savedUnscheduled.scheduledDate)
        XCTAssertNil(savedUnscheduled.startTime)

        let editable = OrbitoaTask(title: "Routine", section: .morning)
        context.insert(editable)
        let subA = SubTask(title: "Step A", isCompleted: true, sortOrder: 0)
        let subB = SubTask(title: "Step B", isCompleted: false, sortOrder: 1)
        context.insert(subA)
        context.insert(subB)
        editable.subtasks.append(subA)
        editable.subtasks.append(subB)
        try context.save()

        let editVM = TaskComposerViewModel(editingTask: editable, voiceClient: MockTaskVoiceCaptureClient())
        editVM.includeStartTime = true
        editVM.startTime = calendar.date(bySettingHour: 19, minute: 0, second: 0, of: Date()) ?? Date()
        editVM.toggleDraftSubtask(subA.id)
        editVM.draftSubtasks[1].title = "  Updated Step B  "
        editVM.addCustomSubtask("Step C")

        let updated = try editVM.saveTask(editing: editable, in: context)
        XCTAssertEqual(updated.section, .morning)
        let sorted = updated.subtasks.sorted { $0.sortOrder < $1.sortOrder }
        XCTAssertEqual(sorted.map(\.title), ["Updated Step B", "Step C"])
        XCTAssertEqual(sorted.map(\.sortOrder), [0, 1])
        XCTAssertFalse(sorted[0].isCompleted)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<SubTask>()), 3)
    }
}
