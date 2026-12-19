import Foundation
import SwiftData
import SwiftUI
import XCTest

@testable import YolloaApp

final class AICompanionViewsTests: XCTestCase {
    @MainActor
    func testCompanionMainViewAndProposalCardsInstantiate() throws {
        _ = try YolloaModelContainerFactory.makeContainer(inMemory: true)

        let defaultView = AICompanionView()
        _ = defaultView.body

        let viewModel = AICompanionViewModel(voiceClient: MockTaskVoiceCaptureClient())
        viewModel.statusMessage = "Added 1 task to Today"
        let injectedView = AICompanionView(viewModel: viewModel, onDismiss: {})
        _ = injectedView.body

        viewModel.statusMessage = nil
        viewModel.voiceErrorMessage = "Microphone unavailable"
        viewModel.isListeningVoice = true
        _ = injectedView.body

        _ = AICompanionTopBar(onTapMenu: {}).body
        _ = AICompanionHeroView(copy: .idle).body
        _ = AICompanionHeroView(copy: .recording).body
        _ = AICompanionHeroView(copy: .draftReview, isCompact: true).body
        _ = AICompanionQuickPromptsStack(
            prompts: AICompanionQuickPrompt.defaultPrompts,
            onSelectPrompt: { _ in }
        ).body
        _ = AICompanionHistoryDrawerView(
            sessions: AICompanionMockData.sampleHistoryRecords,
            activeSessionID: nil,
            onNewChat: {},
            onSelectSession: { _ in },
            onDeleteSession: { _ in }
        ).body
        _ = YolloaFloatingTabDock(
            selectedTab: .today,
            isAICompanionActive: true,
            onSelectTab: { _ in },
            onTapAICompanion: {}
        ).body

        let proposalPending = AICompanionProposedTask(
            title: "Do laundry",
            emoji: "🧺",
            badgeColor: .sky,
            section: .evening,
            durationMinutes: 40,
            suggestedStartTime: Date(timeIntervalSince1970: 1_700_000_000),
            subtasks: ["Sort clothes", "Run wash cycle"],
            isAccepted: false
        )
        let proposalAccepted = AICompanionProposedTask(
            title: "Pay bills",
            emoji: "💳",
            badgeColor: .butter,
            section: .morning,
            durationMinutes: 15,
            suggestedStartTime: nil,
            subtasks: [],
            isAccepted: true
        )

        XCTAssertFalse(proposalPending.isAccepted)
        XCTAssertTrue(proposalAccepted.isAccepted)

        _ = AICompanionProposalCard(proposal: proposalPending, use24Hour: false, onAccept: {}).body
        _ = AICompanionProposalCard(proposal: proposalAccepted, use24Hour: true, onAccept: {}).body
    }

    @MainActor
    func testCompanionMessageRowsAndInputBarInstantiate() {
        let proposalPending = AICompanionProposedTask(
            title: "Do laundry",
            emoji: "🧺",
            badgeColor: .sky,
            section: .evening,
            durationMinutes: 40,
            subtasks: ["Sort clothes"]
        )
        let proposalAccepted = AICompanionProposedTask(
            title: "Pay bills",
            emoji: "💳",
            badgeColor: .butter,
            section: .morning,
            durationMinutes: 15,
            isAccepted: true
        )

        let userMsg = AICompanionMessage(role: .user, text: "Do laundry and pay bills")
        let assistantProposalsMsg = AICompanionMessage(
            role: .assistant,
            text: "Here is your gentle plan.",
            proposals: [proposalPending, proposalAccepted]
        )
        let slot = TodayReshuffleSlot(
            taskID: UUID(),
            newStartTime: Date(timeIntervalSince1970: 1_700_010_000),
            newSection: .day,
            movedToNextDay: true
        )
        let reshuffleMsg = AICompanionMessage(
            role: .assistant,
            text: "I can repack your day.",
            suggestedAction: .reshuffleDay(slots: [slot], isApplied: false)
        )
        let appliedReshuffleMsg = AICompanionMessage(
            role: .assistant,
            text: "All repacked.",
            suggestedAction: .reshuffleDay(slots: [slot], isApplied: true)
        )

        _ = AICompanionMessageRow(message: userMsg).body
        _ = AICompanionMessageRow(message: assistantProposalsMsg).body
        _ = AICompanionMessageRow(message: reshuffleMsg).body
        _ = AICompanionMessageRow(message: appliedReshuffleMsg).body

        var draft = "Test input"
        let binding = Binding<String>(get: { draft }, set: { draft = $0 })
        for mode in [
            AICompanionComposerMode.collapsed,
            .typing,
            .recording,
            .draftReview
        ] {
            let bar = AICompanionInputBar(
                draftText: binding,
                isListeningVoice: mode == .recording,
                isThinking: false,
                canSend: mode == .draftReview,
                onToggleVoice: {},
                onSend: {},
                composerMode: mode
            )
            _ = bar.body
        }
    }

    func testCompanionModelsClampDurationAndReportReshuffleCounts() {
        let zeroDuration = AICompanionProposedTask(
            title: "Quick sip",
            emoji: "💧",
            badgeColor: .sky,
            section: .morning,
            durationMinutes: 0
        )
        let negativeDuration = AICompanionProposedTask(
            title: "Negative test",
            emoji: "✅",
            badgeColor: .cream,
            section: .day,
            durationMinutes: -12
        )
        let exactOneDuration = AICompanionProposedTask(
            title: "One min",
            emoji: "✅",
            badgeColor: .mint,
            section: .evening,
            durationMinutes: 1
        )
        XCTAssertEqual(zeroDuration.durationMinutes, 1)
        XCTAssertEqual(negativeDuration.durationMinutes, 1)
        XCTAssertEqual(exactOneDuration.durationMinutes, 1)

        let emptyAction = AICompanionSuggestedAction.reshuffleDay(slots: [])
        XCTAssertEqual(emptyAction.slotCount, 0)
        XCTAssertEqual(emptyAction.movedToNextDayCount, 0)
        XCTAssertFalse(emptyAction.isApplied)

        let slotNextOne = TodayReshuffleSlot(
            taskID: UUID(),
            newStartTime: Date(timeIntervalSince1970: 1_700_020_000),
            newSection: .morning,
            movedToNextDay: true
        )
        let slotToday = TodayReshuffleSlot(
            taskID: UUID(),
            newStartTime: Date(timeIntervalSince1970: 1_700_005_000),
            newSection: .day,
            movedToNextDay: false
        )
        let slotNextTwo = TodayReshuffleSlot(
            taskID: UUID(),
            newStartTime: Date(timeIntervalSince1970: 1_700_025_000),
            newSection: .morning,
            movedToNextDay: true
        )
        let multiAction = AICompanionSuggestedAction.reshuffleDay(
            slots: [slotNextOne, slotToday, slotNextTwo],
            isApplied: true
        )
        XCTAssertEqual(multiAction.slotCount, 3)
        XCTAssertEqual(multiAction.movedToNextDayCount, 2)
        XCTAssertTrue(multiAction.isApplied)

        let promptIDs = AICompanionQuickPrompt.defaultPrompts.map(\.id)
        XCTAssertEqual(
            promptIDs,
            ["organize-thoughts", "prioritize-todos", "plan-my-day"]
        )
    }

    @MainActor
    func testProposalCardAndMessageRowCoverAllProposalCounts() {
        let manySubtasksProposal = AICompanionProposedTask(
            title: "Clean studio",
            emoji: "🧹",
            badgeColor: .mint,
            section: .day,
            durationMinutes: 45,
            suggestedStartTime: Date(timeIntervalSince1970: 1_700_000_000),
            subtasks: ["Step 1", "Step 2", "Step 3", "Step 4", "Step 5", "Step 6"],
            isAccepted: false
        )
        let acceptedA = AICompanionProposedTask(
            title: "Pay bills",
            emoji: "💳",
            badgeColor: .butter,
            section: .morning,
            durationMinutes: 15,
            isAccepted: true
        )
        let acceptedB = AICompanionProposedTask(
            title: "Call dentist",
            emoji: "📞",
            badgeColor: .peach,
            section: .day,
            durationMinutes: 10,
            isAccepted: true
        )

        _ = AICompanionProposalCard(proposal: manySubtasksProposal, use24Hour: false, onAccept: {}).body
        _ = AICompanionMessageRow(
            message: AICompanionMessage(
                role: .assistant,
                text: "Single proposal",
                proposals: [manySubtasksProposal]
            )
        ).body
        _ = AICompanionMessageRow(
            message: AICompanionMessage(
                role: .assistant,
                text: "All accepted",
                proposals: [acceptedA, acceptedB]
            )
        ).body
    }

    @MainActor
    func testMessageRowReshuffleVariantsAndPlanResultDefaults() {
        let todaySlotA = TodayReshuffleSlot(
            taskID: UUID(),
            newStartTime: Date(timeIntervalSince1970: 1_700_001_000),
            newSection: .day,
            movedToNextDay: false
        )
        let todaySlotB = TodayReshuffleSlot(
            taskID: UUID(),
            newStartTime: Date(timeIntervalSince1970: 1_700_003_000),
            newSection: .evening,
            movedToNextDay: false
        )
        let nextDaySlot = TodayReshuffleSlot(
            taskID: UUID(),
            newStartTime: Date(timeIntervalSince1970: 1_700_020_000),
            newSection: .morning,
            movedToNextDay: true
        )

        _ = AICompanionMessageRow(
            message: AICompanionMessage(
                role: .assistant,
                text: "Two today",
                suggestedAction: .reshuffleDay(slots: [todaySlotA, todaySlotB], isApplied: false)
            )
        ).body
        _ = AICompanionMessageRow(
            message: AICompanionMessage(
                role: .assistant,
                text: "Mixed rollover",
                suggestedAction: .reshuffleDay(
                    slots: [todaySlotA, nextDaySlot, nextDaySlot],
                    isApplied: false
                )
            )
        ).body

        let planDefault = AICompanionPlanResult(replyText: "Ready")
        XCTAssertTrue(planDefault.proposals.isEmpty)
        XCTAssertNil(planDefault.suggestedAction)
        XCTAssertEqual(planDefault.orbMood, .idle)
    }
}
