import Foundation
import SwiftData
import XCTest

@testable import LiviiApp

final class AICompanionViewModelTests: XCTestCase {
    private var suiteName: String = ""

    private var utcCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        return calendar
    }

    override func setUp() {
        super.setUp()
        suiteName = "group.com.livii.aicompaniontests.\(UUID().uuidString)"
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
        let defaults = LiviiSharedDefaults(suiteName: suiteName)
        let viewModel = AICompanionViewModel(
            voiceClient: MockTaskVoiceCaptureClient(),
            sharedDefaults: defaults,
            calendar: utcCalendar
        )

        XCTAssertEqual(viewModel.messages.count, 1)
        XCTAssertEqual(viewModel.messages.first?.role, .assistant)
        XCTAssertEqual(viewModel.orbMood, .waving)
        XCTAssertFalse(viewModel.canSendDraft)

        viewModel.draftText = "   \n "
        XCTAssertFalse(viewModel.canSendDraft)
        viewModel.sendDraft(existingTasks: [])
        XCTAssertEqual(viewModel.messages.count, 1)

        let anchor = try makeDate(hour: 10, minute: 0)
        viewModel.draftText = "Do laundry for 30 minutes, pay bills"
        XCTAssertTrue(viewModel.canSendDraft)
        viewModel.sendDraft(existingTasks: [], referenceDate: anchor)

        XCTAssertEqual(viewModel.draftText, "")
        XCTAssertFalse(viewModel.isThinking)
        XCTAssertEqual(viewModel.orbMood, .happy)
        XCTAssertEqual(viewModel.messages.count, 3)
        XCTAssertEqual(viewModel.messages[1].role, .user)
        XCTAssertEqual(viewModel.messages[2].role, .assistant)
        XCTAssertEqual(viewModel.messages[2].proposals.count, 2)

        let quickPrompt = try XCTUnwrap(viewModel.quickPrompts.first)
        viewModel.sendQuickPrompt(quickPrompt, existingTasks: [], referenceDate: anchor)
        XCTAssertEqual(viewModel.messages.count, 5)
        XCTAssertFalse(viewModel.messages[4].proposals.isEmpty)
    }

    @MainActor
    func testAcceptSingleAndAllProposalsPersistsTasksSubtasksAndWidgets() throws {
        let container = try LiviiModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let defaults = LiviiSharedDefaults(suiteName: suiteName)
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

        let savedTasks = try context.fetch(FetchDescriptor<LiviiTask>())
        XCTAssertEqual(savedTasks.count, 3)

        let snapshots = defaults.loadWidgetTasks()
        XCTAssertEqual(snapshots.count, 3)
        XCTAssertNotNil(viewModel.statusMessage)
    }

    @MainActor
    func testApplyReshuffleActionRepacksTasksAndMarksActionApplied() throws {
        let container = try LiviiModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let defaults = LiviiSharedDefaults(suiteName: suiteName)
        let viewModel = AICompanionViewModel(
            voiceClient: MockTaskVoiceCaptureClient(),
            sharedDefaults: defaults,
            calendar: utcCalendar
        )

        let anchor = try makeDate(hour: 14, minute: 0)
        let dayStart = utcCalendar.startOfDay(for: anchor)
        let task = LiviiTask(
            title: "Overdue report",
            section: .morning,
            scheduledDate: dayStart,
            startTime: try makeDate(hour: 9, minute: 0),
            durationMinutes: 30
        )
        context.insert(task)
        try context.save()

        XCTAssertEqual(viewModel.applyReshuffle(tasks: [], anchor: anchor, in: context), 0)
        XCTAssertEqual(viewModel.statusMessage, "Everything on your timeline is already settled")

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
    func testVoiceCaptureSuccessDeniedFailureEmptyAndCancellation() async throws {
        let defaults = LiviiSharedDefaults(suiteName: suiteName)

        let successClient = MockTaskVoiceCaptureClient(
            isAuthorized: true,
            sampleTranscript: "Vacuum kitchen for 20 minutes"
        )
        let successVM = AICompanionViewModel(voiceClient: successClient, sharedDefaults: defaults)
        await successVM.startVoiceCapture()
        XCTAssertFalse(successVM.isListeningVoice)
        XCTAssertNil(successVM.voiceErrorMessage)
        XCTAssertEqual(successVM.draftText, "Vacuum kitchen for 20 minutes")
        XCTAssertEqual(successVM.orbMood, .happy)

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
        slowVM.beginVoiceCapture()
        await Task.yield()
        XCTAssertTrue(slowVM.isListeningVoice)
        slowVM.cancelVoiceCapture()
        XCTAssertFalse(slowVM.isListeningVoice)
        XCTAssertNil(slowVM.voiceErrorMessage)
        XCTAssertEqual(slowVM.orbMood, .idle)
    }

    @MainActor
    func testClearConversationResetsStateToWelcome() throws {
        let viewModel = AICompanionViewModel(
            voiceClient: MockTaskVoiceCaptureClient(),
            sharedDefaults: LiviiSharedDefaults(suiteName: suiteName),
            calendar: utcCalendar
        )
        viewModel.draftText = "Pay bills"
        viewModel.sendDraft(existingTasks: [], referenceDate: try makeDate(hour: 10, minute: 0))
        viewModel.statusMessage = "Added task"
        XCTAssertEqual(viewModel.messages.count, 3)

        viewModel.clearConversation()
        XCTAssertEqual(viewModel.messages.count, 1)
        XCTAssertEqual(viewModel.draftText, "")
        XCTAssertNil(viewModel.statusMessage)
        XCTAssertNil(viewModel.voiceErrorMessage)
        XCTAssertEqual(viewModel.orbMood, .waving)
    }

    @MainActor
    func testDefaultAndNilOptionalDependenciesInitializeCleanlyAndPreserveInjectedIdentity() {
        let expectedTier = LiviiModelTierSelector.selectCurrentTier()
        let expectedURL = LiviiModelSpec.downloadURL(for: expectedTier)

        let defaultViewModel = AICompanionViewModel()
        XCTAssertEqual(defaultViewModel.messages.count, 1)
        XCTAssertFalse(defaultViewModel.companionService.hasPendingMedia)
        XCTAssertEqual(defaultViewModel.companionService.downloadManager.sourceURL, expectedURL)

        let nilServiceViewModel = AICompanionViewModel(companionService: nil)
        XCTAssertFalse(nilServiceViewModel.companionService.hasPendingMedia)
        XCTAssertEqual(nilServiceViewModel.companionService.downloadManager.sourceURL, expectedURL)
        XCTAssertFalse(nilServiceViewModel.companionService === defaultViewModel.companionService)

        let defaultService = LiviiCompanionService(downloadManager: nil)
        XCTAssertEqual(defaultService.downloadManager.sourceURL, expectedURL)

        let injectedViewModel = AICompanionViewModel(
            voiceClient: MockTaskVoiceCaptureClient(),
            sharedDefaults: LiviiSharedDefaults(suiteName: suiteName),
            calendar: utcCalendar,
            companionService: defaultService
        )
        XCTAssertTrue(injectedViewModel.companionService === defaultService)
    }

    @MainActor
    func testAcceptProposalFailureDoesNotMarkAcceptedAndSetsVoiceErrorMessage() throws {
        struct SimulatedSaveFailure: LocalizedError {
            var errorDescription: String? { "Disk full" }
        }
        let container = try LiviiModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let defaults = LiviiSharedDefaults(suiteName: suiteName)
        let viewModel = AICompanionViewModel(
            voiceClient: MockTaskVoiceCaptureClient(),
            sharedDefaults: defaults,
            calendar: utcCalendar
        )
        let anchor = try makeDate(hour: 10, minute: 0)
        viewModel.draftText = "Do laundry for 30 minutes, pay bills"
        viewModel.sendDraft(existingTasks: [], referenceDate: anchor)
        viewModel.orbMood = .idle
        viewModel.persistContext = { _ in throw SimulatedSaveFailure() }

        let message = try XCTUnwrap(viewModel.messages.last)
        let firstProposal = try XCTUnwrap(message.proposals.first)

        let singleResult = viewModel.acceptProposal(messageID: message.id, proposalID: firstProposal.id, in: context)
        XCTAssertNil(singleResult)
        XCTAssertFalse(viewModel.messages.last?.proposals.first?.isAccepted ?? true)
        XCTAssertNil(viewModel.statusMessage)
        XCTAssertEqual(viewModel.orbMood, .idle)
        XCTAssertTrue(viewModel.voiceErrorMessage?.contains("Disk full") ?? false)

        let allCount = viewModel.acceptAllProposals(in: message.id, in: context)
        XCTAssertEqual(allCount, 0)
        XCTAssertTrue(viewModel.messages.last?.proposals.allSatisfy { !$0.isAccepted } ?? false)
        XCTAssertNil(viewModel.statusMessage)
        XCTAssertTrue(viewModel.voiceErrorMessage?.contains("Disk full") ?? false)
        XCTAssertTrue(try context.fetch(FetchDescriptor<LiviiTask>()).isEmpty)
    }
}

private struct HangingVoiceCaptureClient: TaskVoiceCaptureClient {
    func requestAuthorization() async -> Bool { true }

    func captureSampleTranscript() async throws -> String {
        try await Task.sleep(nanoseconds: 5_000_000_000)
        return "Late transcript"
    }
}
