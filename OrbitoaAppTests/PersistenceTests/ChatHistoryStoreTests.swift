import Foundation
import SwiftData
import XCTest

@testable import OrbitoaApp

final class ChatHistoryStoreTests: XCTestCase {
    @MainActor
    func testSessionCRUDAutoTitleOrderingAndCascadeDelete() async throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let store = ChatHistoryStore(modelContext: context)

        let base = Date(timeIntervalSince1970: 1_700_000_000)
        let first = store.createSession(at: base)
        XCTAssertEqual(first.title, ChatHistoryStore.defaultSessionTitle)

        let second = store.createSession(at: base.addingTimeInterval(60))
        XCTAssertEqual(store.fetchSessions().map(\.id), [second.id, first.id])

        let userMsg = AICompanionMessage(
            role: .user,
            text: "  Plan my morning deep work and errands  ",
            timestamp: base.addingTimeInterval(120)
        )
        store.appendMessage(userMsg, to: first)
        XCTAssertEqual(first.title, "Plan my morning deep work and errands")
        XCTAssertEqual(store.fetchSessions().map(\.id), [first.id, second.id])

        let secondUserMsg = AICompanionMessage(
            role: .user,
            text: "Follow up should not overwrite title",
            timestamp: base.addingTimeInterval(180)
        )
        store.appendMessage(secondUserMsg, to: first)
        XCTAssertEqual(first.title, "Plan my morning deep work and errands")
        XCTAssertEqual(first.orderedMessages.count, 2)

        store.clearMessages(in: first, at: base.addingTimeInterval(240))
        XCTAssertTrue(first.messages.isEmpty)
        XCTAssertEqual(first.title, ChatHistoryStore.defaultSessionTitle)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<OrbitoaChatMessage>()), 0)

        store.appendMessage(
            AICompanionMessage(role: .user, text: "Cascade check", timestamp: base.addingTimeInterval(300)),
            to: second
        )
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<OrbitoaChatMessage>()), 1)

        store.deleteSession(second)
        XCTAssertEqual(store.fetchSessions().map(\.id), [first.id])
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<OrbitoaChatMessage>()), 0)
    }

    @MainActor
    func testAutoTitleTruncationAndBlankFallback() {
        XCTAssertEqual(ChatHistoryStore.autoTitle(from: "   \n\t  "), ChatHistoryStore.defaultSessionTitle)
        let longText = "Organize my entire product launch roadmap, investor deck, and team standup agenda"
        let title = ChatHistoryStore.autoTitle(from: longText)
        XCTAssertLessThanOrEqual(title.count, ChatHistoryStore.maxAutoTitleLength)
        XCTAssertTrue(title.hasSuffix("…"))
    }

    func testMessageRoundTripMappingPreservesProposalsAndSuggestedAction() {
        let taskID = UUID()
        let start = Date(timeIntervalSince1970: 1_700_010_000)
        let proposal = AICompanionProposedTask(
            title: "Deep Work",
            emoji: "🧠",
            badgeColor: .sky,
            section: .morning,
            durationMinutes: 45,
            suggestedStartTime: start,
            subtasks: ["Open notes", "Draft outline"],
            isAccepted: true
        )
        let slot = TodayReshuffleSlot(
            taskID: taskID,
            newStartTime: start.addingTimeInterval(3600),
            newSection: .day,
            movedToNextDay: false
        )
        let original = AICompanionMessage(
            role: .assistant,
            text: "Here is your plan.",
            timestamp: start,
            proposals: [proposal],
            suggestedAction: .reshuffleDay(slots: [slot], isApplied: true)
        )

        let persisted = original.makePersistedMessage(sortOrder: 3)
        let restored = persisted.toCompanionMessage()

        XCTAssertEqual(restored.id, original.id)
        XCTAssertEqual(restored.role, .assistant)
        XCTAssertEqual(restored.text, original.text)
        XCTAssertEqual(restored.proposals, [proposal])
        XCTAssertEqual(restored.suggestedAction, .reshuffleDay(slots: [slot], isApplied: true))
    }
}
