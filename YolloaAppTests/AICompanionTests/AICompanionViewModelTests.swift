import Foundation
import SwiftData
import XCTest

@testable import YolloaApp

final class AICompanionViewModelTests: XCTestCase {
    private var suiteName: String = ""

    private var utcCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        return calendar
    }

    override func setUp() {
        super.setUp()
        suiteName = "group.com.yolloa.aicompaniontests.\(UUID().uuidString)"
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
    func testSendDraftAndQuickPromptUpdateTranscriptAndMood() throws {
        let defaults = YolloaSharedDefaults(suiteName: suiteName)
        let viewModel = AICompanionViewModel(
            voiceClient: MockTaskVoiceCaptureClient(),
            sharedDefaults: defaults,
            calendar: utcCalendar
        )

        XCTAssertTrue(viewModel.messages.isEmpty)
        XCTAssertEqual(viewModel.orbMood, .welcoming)
        XCTAssertFalse(viewModel.canSendDraft)

        viewModel.draftText = "   \n "
        XCTAssertFalse(viewModel.canSendDraft)
        viewModel.sendDraft(existingTasks: [])
        XCTAssertTrue(viewModel.messages.isEmpty)

        let anchor = try makeDate(hour: 10, minute: 0)
        viewModel.draftText = "Do laundry for 30 minutes, pay bills"
        XCTAssertTrue(viewModel.canSendDraft)
        viewModel.sendDraft(existingTasks: [], referenceDate: anchor)

        XCTAssertEqual(viewModel.draftText, "")
        XCTAssertFalse(viewModel.isThinking)
        XCTAssertEqual(viewModel.orbMood, .happy)
        XCTAssertEqual(viewModel.messages.count, 2)
        XCTAssertEqual(viewModel.messages[0].role, .user)
        XCTAssertEqual(viewModel.messages[1].role, .assistant)
        XCTAssertEqual(viewModel.messages[1].proposals.count, 2)

        let quickPrompt = try XCTUnwrap(viewModel.quickPrompts.first)
        viewModel.sendQuickPrompt(quickPrompt, existingTasks: [], referenceDate: anchor)
        XCTAssertEqual(viewModel.messages.count, 4)
        XCTAssertEqual(viewModel.messages[2].role, .user)
        XCTAssertEqual(viewModel.messages[3].role, .assistant)
    }

    @MainActor
    func testAcceptSingleAndAllProposalsPersistsTasksSubtasksTrophyAndWidgets() throws {
        let container = try YolloaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let defaults = YolloaSharedDefaults(suiteName: suiteName)
        let viewModel = AICompanionViewModel(
            voiceClient: MockTaskVoiceCaptureClient(),
            sharedDefaults: defaults,
            calendar: utcCalendar
        )

        let anchor = try makeDate(hour: 9, minute: 30)
        viewModel.draftText = "Do laundry for 30 minutes, pay bills for 15 minutes, buy groceries"
        viewModel.sendDraft(existingTasks: [], referenceDate: anchor)

        let assistantMessage = try XCTUnwrap(viewModel.messages.last)
        XCTAssertEqual(assistantMessage.proposals.count, 3)

        let firstProposal = assistantMessage.proposals[0]
        let inserted = viewModel.acceptProposal(
            messageID: assistantMessage.id,
            proposalID: firstProposal.id,
            in: context
        )
        XCTAssertNotNil(inserted)
        XCTAssertEqual(inserted?.title, firstProposal.title)
        XCTAssertEqual(inserted?.subtasks.count, firstProposal.subtasks.count)
        XCTAssertTrue(viewModel.messages.last?.proposals[0].isAccepted ?? false)

        let duplicateAttempt = viewModel.acceptProposal(
            messageID: assistantMessage.id,
            proposalID: firstProposal.id,
            in: context
        )
        XCTAssertNil(duplicateAttempt)

        let remainingCount = viewModel.acceptAllProposals(in: assistantMessage.id, in: context)
        XCTAssertEqual(remainingCount, 2)
        XCTAssertEqual(viewModel.acceptAllProposals(in: assistantMessage.id, in: context), 0)

        let savedTasks = try context.fetch(FetchDescriptor<YolloaTask>())
        XCTAssertEqual(savedTasks.count, 3)

        let trophies = try context.fetch(FetchDescriptor<TrophyRecord>())
        let brainDumper = try XCTUnwrap(trophies.first(where: { $0.kind == .brainDumper }))
        XCTAssertEqual(brainDumper.progressCount, 3)
        XCTAssertFalse(brainDumper.isUnlocked)

        let snapshots = defaults.loadWidgetTasks()
        XCTAssertEqual(snapshots.count, 3)
        XCTAssertNotNil(viewModel.statusMessage)
    }

    @MainActor
    func testApplyReshuffleActionRepacksTasksAndMarksActionApplied() throws {
        let container = try YolloaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let defaults = YolloaSharedDefaults(suiteName: suiteName)
        let viewModel = AICompanionViewModel(
            voiceClient: MockTaskVoiceCaptureClient(),
            sharedDefaults: defaults,
            calendar: utcCalendar
        )

        let anchor = try makeDate(hour: 14, minute: 0)
        let dayStart = utcCalendar.startOfDay(for: anchor)
        let task = YolloaTask(
            title: "Overdue report",
            section: .morning,
            scheduledDate: dayStart,
            startTime: try makeDate(hour: 9, minute: 0),
            durationMinutes: 30
        )
        context.insert(task)
        try context.save()

        XCTAssertEqual(viewModel.applyReshuffle(tasks: [], anchor: anchor, in: context), 0)
        XCTAssertEqual(viewModel.statusMessage, "No remaining timed tasks to reshuffle")

        viewModel.draftText = "I am behind schedule, reshuffle my day"
        viewModel.sendDraft(existingTasks: [task], referenceDate: anchor)

        let reshuffleMsg = try XCTUnwrap(viewModel.messages.last)
        XCTAssertEqual(reshuffleMsg.suggestedAction?.slotCount, 1)
        XCTAssertFalse(reshuffleMsg.suggestedAction?.isApplied ?? true)

        let updated = viewModel.applyReshuffleAction(
            messageID: reshuffleMsg.id,
            tasks: [task],
            anchor: anchor,
            in: context
        )
        XCTAssertEqual(updated, 1)
        XCTAssertEqual(task.startTime, anchor)
        XCTAssertEqual(task.section, .day)
        XCTAssertTrue(viewModel.messages.last?.suggestedAction?.isApplied ?? false)
        XCTAssertEqual(defaults.loadWidgetTasks().first?.startTime, anchor)
    }

    @MainActor
    func testVoiceCaptureStopKeepingDraftResetAndLocaleSwitching() async throws {
        let defaults = YolloaSharedDefaults(suiteName: suiteName)

        let successClient = MockTaskVoiceCaptureClient(
            isAuthorized: true,
            sampleTranscript: "Vacuum kitchen for 20 minutes"
        )
        let successVM = AICompanionViewModel(voiceClient: successClient, sharedDefaults: defaults)
        XCTAssertEqual(successVM.selectedSpeechLocale, .english)
        successVM.selectedSpeechLocale = .spanish
        XCTAssertEqual(successVM.selectedSpeechLocale.pillTitle, "ESPAÑOL")

        await successVM.startVoiceCapture()
        XCTAssertFalse(successVM.isListeningVoice)
        XCTAssertNil(successVM.voiceErrorMessage)
        XCTAssertEqual(successVM.draftText, "Vacuum kitchen for 20 minutes")
        XCTAssertEqual(successVM.orbMood, .happy)

        successVM.resetDraft()
        XCTAssertEqual(successVM.draftText, "")
        XCTAssertFalse(successVM.hasNonEmptyDraft)

        let deniedVM = AICompanionViewModel(
            voiceClient: MockTaskVoiceCaptureClient(isAuthorized: false),
            sharedDefaults: defaults
        )
        await deniedVM.startVoiceCapture()
        XCTAssertFalse(deniedVM.isListeningVoice)
        XCTAssertNotNil(deniedVM.voiceErrorMessage)
        XCTAssertEqual(deniedVM.orbMood, .idle)

        let errorVM = AICompanionViewModel(
            voiceClient: MockTaskVoiceCaptureClient(isAuthorized: true, failureMessage: "Mic busy"),
            sharedDefaults: defaults
        )
        await errorVM.startVoiceCapture()
        XCTAssertEqual(errorVM.voiceErrorMessage, "Mic busy")

        let emptyVM = AICompanionViewModel(
            voiceClient: MockTaskVoiceCaptureClient(isAuthorized: true, sampleTranscript: "   "),
            sharedDefaults: defaults
        )
        await emptyVM.startVoiceCapture()
        XCTAssertNotNil(emptyVM.voiceErrorMessage)

        let slowVM = AICompanionViewModel(
            voiceClient: HangingVoiceCaptureClient(),
            sharedDefaults: defaults
        )
        slowVM.draftText = "I want to"
        slowVM.beginVoiceCapture()
        await Task.yield()
        XCTAssertTrue(slowVM.isListeningVoice)
        slowVM.stopVoiceCaptureKeepingDraft()
        XCTAssertFalse(slowVM.isListeningVoice)
        XCTAssertEqual(slowVM.draftText, "I want to")
        XCTAssertEqual(slowVM.orbMood, .listening)
    }

    @MainActor
    func testSwiftDataChatHistorySaveLoadAndStartNewSession() throws {
        let container = try YolloaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let viewModel = AICompanionViewModel(
            voiceClient: MockTaskVoiceCaptureClient(),
            sharedDefaults: YolloaSharedDefaults(suiteName: suiteName),
            calendar: utcCalendar
        )

        XCTAssertNil(viewModel.saveCurrentSession(in: context))

        let anchor = try makeDate(hour: 10, minute: 0)
        viewModel.draftText = "Mind mapping steps for my project"
        viewModel.sendDraft(existingTasks: [], referenceDate: anchor)
        XCTAssertEqual(viewModel.messages.count, 2)

        viewModel.startNewSession(in: context, referenceDate: anchor)
        XCTAssertTrue(viewModel.messages.isEmpty)
        XCTAssertNil(viewModel.activeSessionID)
        XCTAssertEqual(viewModel.orbMood, .welcoming)

        let savedRecords = try context.fetch(FetchDescriptor<AICompanionThreadRecord>())
        XCTAssertEqual(savedRecords.count, 1)
        let firstRecord = try XCTUnwrap(savedRecords.first)
        XCTAssertEqual(firstRecord.title, "Mind mapping steps for my")
        XCTAssertEqual(firstRecord.decodedMessages().count, 2)

        viewModel.loadSession(firstRecord)
        XCTAssertEqual(viewModel.activeSessionID, firstRecord.id)
        XCTAssertEqual(viewModel.messages.count, 2)
        XCTAssertEqual(viewModel.orbMood, .idle)
    }

    @MainActor
    func testClearConversationResetsStateToIdleLanding() throws {
        let viewModel = AICompanionViewModel(
            voiceClient: MockTaskVoiceCaptureClient(),
            sharedDefaults: YolloaSharedDefaults(suiteName: suiteName),
            calendar: utcCalendar
        )
        viewModel.draftText = "Pay bills"
        viewModel.sendDraft(existingTasks: [], referenceDate: try makeDate(hour: 10, minute: 0))
        viewModel.statusMessage = "Added task"
        XCTAssertEqual(viewModel.messages.count, 2)

        viewModel.clearConversation()
        XCTAssertTrue(viewModel.messages.isEmpty)
        XCTAssertEqual(viewModel.draftText, "")
        XCTAssertNil(viewModel.statusMessage)
        XCTAssertNil(viewModel.voiceErrorMessage)
        XCTAssertEqual(viewModel.orbMood, .welcoming)
    }

    @MainActor
    func testDefaultAndNilOptionalDependenciesInitializeCleanlyAndPreserveInjectedIdentity() {
        let defaultViewModel = AICompanionViewModel()
        XCTAssertTrue(defaultViewModel.messages.isEmpty)
        XCTAssertFalse(defaultViewModel.gemmaService.hasPendingMedia)
        XCTAssertEqual(defaultViewModel.gemmaService.downloadManager.sourceURL, GemmaModelSpec.downloadURL)
        XCTAssertEqual(defaultViewModel.gemmaService.audioRecorder.state, .idle)
        XCTAssertNotNil(defaultViewModel.gemmaService.audioRecorder.onAutoStop)

        let nilServiceViewModel = AICompanionViewModel(gemmaService: nil)
        XCTAssertFalse(nilServiceViewModel.gemmaService.hasPendingMedia)
        XCTAssertEqual(nilServiceViewModel.gemmaService.downloadManager.sourceURL, GemmaModelSpec.downloadURL)
        XCTAssertEqual(nilServiceViewModel.gemmaService.audioRecorder.state, .idle)
        XCTAssertFalse(nilServiceViewModel.gemmaService === defaultViewModel.gemmaService)

        let defaultService = GemmaCompanionService(downloadManager: nil, audioRecorder: nil)
        XCTAssertEqual(defaultService.downloadManager.sourceURL, GemmaModelSpec.downloadURL)
        XCTAssertEqual(defaultService.audioRecorder.state, .idle)
        XCTAssertNotNil(defaultService.audioRecorder.onAutoStop)

        let injectedViewModel = AICompanionViewModel(
            voiceClient: MockTaskVoiceCaptureClient(),
            sharedDefaults: YolloaSharedDefaults(suiteName: suiteName),
            calendar: utcCalendar,
            gemmaService: defaultService
        )
        XCTAssertTrue(injectedViewModel.gemmaService === defaultService)
    }
}

private struct HangingVoiceCaptureClient: TaskVoiceCaptureClient {
    func requestAuthorization() async -> Bool { true }

    func captureSampleTranscript() async throws -> String {
        try await Task.sleep(nanoseconds: 5_000_000_000)
        return "Late transcript"
    }
}
