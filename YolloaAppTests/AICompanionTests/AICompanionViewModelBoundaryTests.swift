import Foundation
import SwiftData
import XCTest

@testable import YolloaApp

final class AICompanionViewModelBoundaryTests: XCTestCase {
    private var suiteName: String = ""

    private var utcCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        return calendar
    }

    override func setUp() {
        super.setUp()
        suiteName = "group.com.yolloa.aicompanionvmboundary.\(UUID().uuidString)"
    }

    override func tearDown() {
        if !suiteName.isEmpty {
            UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName)
        }
        suiteName = ""
        super.tearDown()
    }

    private func makeDate(hour: Int, minute: Int) throws -> Date {
        let components = DateComponents(year: 2026, month: 6, day: 15, hour: hour, minute: minute)
        return try XCTUnwrap(utcCalendar.date(from: components))
    }

    @MainActor
    func testGuardStatesUnknownIDsAndSingularPluralStatusMessages() throws {
        let container = try YolloaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let viewModel = AICompanionViewModel(
            voiceClient: MockTaskVoiceCaptureClient(),
            sharedDefaults: YolloaSharedDefaults(suiteName: suiteName),
            calendar: utcCalendar
        )
        let anchor = try makeDate(hour: 10, minute: 0)

        viewModel.isThinking = true
        viewModel.draftText = "Pay bills"
        XCTAssertFalse(viewModel.canSendDraft)
        viewModel.sendDraft(existingTasks: [], referenceDate: anchor)
        if let prompt = viewModel.quickPrompts.first {
            viewModel.sendQuickPrompt(prompt, existingTasks: [], referenceDate: anchor)
        }
        XCTAssertTrue(viewModel.messages.isEmpty)

        viewModel.isThinking = false
        viewModel.voiceErrorMessage = "Old error"
        viewModel.statusMessage = "Old status"
        viewModel.sendDraft(existingTasks: [], referenceDate: anchor)
        XCTAssertNil(viewModel.voiceErrorMessage)
        XCTAssertNil(viewModel.statusMessage)

        let assistantMsg = try XCTUnwrap(viewModel.messages.last)
        let proposal = try XCTUnwrap(assistantMsg.proposals.first)
        XCTAssertNil(viewModel.acceptProposal(messageID: UUID(), proposalID: proposal.id, in: context))
        XCTAssertNil(viewModel.acceptProposal(messageID: assistantMsg.id, proposalID: UUID(), in: context))
        XCTAssertEqual(viewModel.acceptAllProposals(in: UUID(), in: context), 0)

        let userMsgID = try XCTUnwrap(viewModel.messages.first?.id)
        XCTAssertEqual(viewModel.acceptAllProposals(in: userMsgID, in: context), 0)

        let addedSingle = viewModel.acceptAllProposals(in: assistantMsg.id, in: context)
        XCTAssertEqual(addedSingle, 1)
        XCTAssertEqual(viewModel.statusMessage, "Added 1 task to Today")

        viewModel.draftText = "Do laundry, call dentist"
        viewModel.sendDraft(existingTasks: [], referenceDate: anchor)
        let multiMsg = try XCTUnwrap(viewModel.messages.last)
        let addedMulti = viewModel.acceptAllProposals(in: multiMsg.id, in: context)
        XCTAssertEqual(addedMulti, 2)
        XCTAssertEqual(viewModel.statusMessage, "Added 2 tasks to Today")

        let savedTasks = try context.fetch(FetchDescriptor<YolloaTask>())
        XCTAssertEqual(savedTasks.count, 3)
        let laundryTask = try XCTUnwrap(savedTasks.first(where: { $0.title == "Do laundry" }))
        let sortedOrders = laundryTask.subtasks.map(\.sortOrder).sorted()
        XCTAssertEqual(sortedOrders, Array(0..<laundryTask.subtasks.count))
    }

    @MainActor
    func testBrainDumperTrophyUpdatesExistingRecordAndUnlocksAtTen() throws {
        let container = try YolloaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let existingTrophy = TrophyRecord(kind: .brainDumper, progressCount: 8, isUnlocked: false)
        context.insert(existingTrophy)
        try context.save()

        let viewModel = AICompanionViewModel(
            voiceClient: MockTaskVoiceCaptureClient(),
            sharedDefaults: YolloaSharedDefaults(suiteName: suiteName),
            calendar: utcCalendar
        )
        let anchor = try makeDate(hour: 10, minute: 0)

        viewModel.draftText = "Pay bills, Call dentist"
        viewModel.sendDraft(existingTasks: [], referenceDate: anchor)
        let assistantMsg = try XCTUnwrap(viewModel.messages.last)

        let first = viewModel.acceptProposal(
            messageID: assistantMsg.id,
            proposalID: assistantMsg.proposals[0].id,
            in: context
        )
        XCTAssertNotNil(first)
        XCTAssertEqual(viewModel.statusMessage, "Added \"\(assistantMsg.proposals[0].title)\" to your day")

        let afterNine = try context.fetch(FetchDescriptor<TrophyRecord>())
        XCTAssertEqual(afterNine.count, 1)
        XCTAssertEqual(afterNine.first?.progressCount, 9)
        XCTAssertFalse(afterNine.first?.isUnlocked ?? true)
        XCTAssertNil(afterNine.first?.unlockedAt)

        let second = viewModel.acceptProposal(
            messageID: assistantMsg.id,
            proposalID: assistantMsg.proposals[1].id,
            in: context
        )
        XCTAssertNotNil(second)

        let afterTen = try context.fetch(FetchDescriptor<TrophyRecord>())
        XCTAssertEqual(afterTen.count, 1)
        XCTAssertEqual(afterTen.first?.progressCount, 10)
        XCTAssertTrue(afterTen.first?.isUnlocked ?? false)
        XCTAssertNotNil(afterTen.first?.unlockedAt)
    }

    @MainActor
    func testReshufflePluralStatusDuplicateTasksAndUnknownMessageID() throws {
        let container = try YolloaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let viewModel = AICompanionViewModel(
            voiceClient: MockTaskVoiceCaptureClient(),
            sharedDefaults: YolloaSharedDefaults(suiteName: suiteName),
            calendar: utcCalendar
        )
        let anchor = try makeDate(hour: 14, minute: 0)
        let dayStart = utcCalendar.startOfDay(for: anchor)

        viewModel.orbMood = .idle
        XCTAssertEqual(viewModel.applyReshuffle(tasks: [], anchor: anchor, in: context), 0)
        XCTAssertEqual(viewModel.orbMood, .idle)

        let taskA = YolloaTask(
            title: "Morning email",
            section: .morning,
            scheduledDate: dayStart,
            startTime: try makeDate(hour: 9, minute: 0),
            durationMinutes: 20
        )
        let taskB = YolloaTask(
            title: "Write memo",
            section: .day,
            scheduledDate: dayStart,
            startTime: try makeDate(hour: 11, minute: 0),
            durationMinutes: 25
        )
        context.insert(taskA)
        context.insert(taskB)
        try context.save()

        let updated = viewModel.applyReshuffleAction(
            messageID: UUID(),
            tasks: [taskA, taskA, taskB],
            anchor: anchor,
            in: context
        )
        XCTAssertEqual(updated, 2)
        XCTAssertEqual(viewModel.statusMessage, "Reshuffled 2 tasks gently")
        XCTAssertEqual(viewModel.orbMood, .happy)

        viewModel.draftText = "Pay bills"
        viewModel.sendDraft(existingTasks: [], referenceDate: anchor)
        let userMsgID = try XCTUnwrap(viewModel.messages.first?.id)
        let noActionUpdated = viewModel.applyReshuffleAction(
            messageID: userMsgID,
            tasks: [],
            anchor: anchor,
            in: context
        )
        XCTAssertEqual(noActionUpdated, 0)
        XCTAssertNil(viewModel.messages.first?.suggestedAction)
    }

    @MainActor
    func testVoiceCaptureAppendInactiveCancelAndDirectCancellationError() async {
        let defaults = YolloaSharedDefaults(suiteName: suiteName)

        let appendVM = AICompanionViewModel(
            voiceClient: MockTaskVoiceCaptureClient(isAuthorized: true, sampleTranscript: "Call dentist"),
            sharedDefaults: defaults,
            calendar: utcCalendar
        )
        appendVM.draftText = "  Buy milk "
        appendVM.voiceErrorMessage = "Stale error"
        await appendVM.startVoiceCapture()
        XCTAssertEqual(appendVM.draftText, "Buy milk, Call dentist")
        XCTAssertNil(appendVM.voiceErrorMessage)
        XCTAssertEqual(appendVM.orbMood, .happy)

        appendVM.cancelVoiceCapture()
        XCTAssertEqual(appendVM.orbMood, .happy)

        let cancelErrorVM = AICompanionViewModel(
            voiceClient: ThrowingCancelVoiceCaptureClient(),
            sharedDefaults: defaults,
            calendar: utcCalendar
        )
        await cancelErrorVM.startVoiceCapture()
        XCTAssertFalse(cancelErrorVM.isListeningVoice)
        XCTAssertNil(cancelErrorVM.voiceErrorMessage)
        XCTAssertEqual(cancelErrorVM.orbMood, .idle)

        let busyVM = AICompanionViewModel(
            voiceClient: CountingSlowVoiceCaptureClient(),
            sharedDefaults: defaults,
            calendar: utcCalendar
        )
        busyVM.beginVoiceCapture()
        busyVM.beginVoiceCapture()
        await Task.yield()
        XCTAssertTrue(busyVM.isListeningVoice)
        await busyVM.startVoiceCapture()
        busyVM.cancelVoiceCapture()
        XCTAssertFalse(busyVM.isListeningVoice)

        let preCancelledTask = Task { @MainActor in
            await cancelErrorVM.startVoiceCapture()
        }
        preCancelledTask.cancel()
        await preCancelledTask.value
        XCTAssertFalse(cancelErrorVM.isListeningVoice)
        XCTAssertNil(cancelErrorVM.voiceErrorMessage)
    }
}

private struct ThrowingCancelVoiceCaptureClient: TaskVoiceCaptureClient {
    func requestAuthorization() async -> Bool { true }

    func captureSampleTranscript() async throws -> String {
        throw CancellationError()
    }
}

private struct CountingSlowVoiceCaptureClient: TaskVoiceCaptureClient {
    func requestAuthorization() async -> Bool { true }

    func captureSampleTranscript() async throws -> String {
        try await Task.sleep(nanoseconds: 5_000_000_000)
        return "Ignored"
    }
}
