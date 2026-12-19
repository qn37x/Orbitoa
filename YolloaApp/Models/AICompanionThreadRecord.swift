import Foundation
import SwiftData

/// Persisted AI Companion conversation thread stored locally in SwiftData.
@Model
public final class AICompanionThreadRecord {
    public var id: UUID
    public var title: String
    public var updatedAt: Date
    public var messagesData: Data

    public init(
        id: UUID = UUID(),
        title: String,
        updatedAt: Date = Date(),
        messages: [AICompanionMessage] = []
    ) {
        self.id = id
        self.title = title
        self.updatedAt = updatedAt
        self.messagesData = Self.encodeMessages(messages)
    }

    public func decodedMessages() -> [AICompanionMessage] {
        guard !messagesData.isEmpty,
              let stored = try? JSONDecoder().decode([StoredCompanionMessage].self, from: messagesData) else {
            return []
        }
        return stored.map { $0.toDomain() }
    }

    public func updateMessages(_ messages: [AICompanionMessage], title: String? = nil, updatedAt: Date = Date()) {
        self.messagesData = Self.encodeMessages(messages)
        if let title, !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            self.title = title
        }
        self.updatedAt = updatedAt
    }

    private static func encodeMessages(_ messages: [AICompanionMessage]) -> Data {
        let payload = messages.map(StoredCompanionMessage.init(from:))
        return (try? JSONEncoder().encode(payload)) ?? Data()
    }
}

private struct StoredCompanionMessage: Codable {
    let id: UUID
    let role: AICompanionRole
    let text: String
    let timestamp: Date
    let proposals: [StoredProposedTask]
    let suggestedAction: StoredSuggestedAction?

    init(from message: AICompanionMessage) {
        self.id = message.id
        self.role = message.role
        self.text = message.text
        self.timestamp = message.timestamp
        self.proposals = message.proposals.map(StoredProposedTask.init(from:))
        self.suggestedAction = message.suggestedAction.map(StoredSuggestedAction.init(from:))
    }

    func toDomain() -> AICompanionMessage {
        AICompanionMessage(
            id: id,
            role: role,
            text: text,
            timestamp: timestamp,
            proposals: proposals.map { $0.toDomain() },
            suggestedAction: suggestedAction?.toDomain()
        )
    }
}

private struct StoredProposedTask: Codable {
    let id: UUID
    let title: String
    let emoji: String
    let badgeColor: YolloaBadgeColor
    let section: TimeOfDaySection
    let durationMinutes: Int
    let suggestedStartTime: Date?
    let subtasks: [String]
    let isAccepted: Bool

    init(from proposal: AICompanionProposedTask) {
        self.id = proposal.id
        self.title = proposal.title
        self.emoji = proposal.emoji
        self.badgeColor = proposal.badgeColor
        self.section = proposal.section
        self.durationMinutes = proposal.durationMinutes
        self.suggestedStartTime = proposal.suggestedStartTime
        self.subtasks = proposal.subtasks
        self.isAccepted = proposal.isAccepted
    }

    func toDomain() -> AICompanionProposedTask {
        AICompanionProposedTask(
            id: id,
            title: title,
            emoji: emoji,
            badgeColor: badgeColor,
            section: section,
            durationMinutes: durationMinutes,
            suggestedStartTime: suggestedStartTime,
            subtasks: subtasks,
            isAccepted: isAccepted
        )
    }
}

private struct StoredReshuffleSlot: Codable {
    let taskID: UUID
    let newStartTime: Date
    let newSection: TimeOfDaySection
    let movedToNextDay: Bool

    init(from slot: TodayReshuffleSlot) {
        self.taskID = slot.taskID
        self.newStartTime = slot.newStartTime
        self.newSection = slot.newSection
        self.movedToNextDay = slot.movedToNextDay
    }

    func toDomain() -> TodayReshuffleSlot {
        TodayReshuffleSlot(
            taskID: taskID,
            newStartTime: newStartTime,
            newSection: newSection,
            movedToNextDay: movedToNextDay
        )
    }
}

private struct StoredSuggestedAction: Codable {
    let slots: [StoredReshuffleSlot]
    let isApplied: Bool

    init(from action: AICompanionSuggestedAction) {
        switch action {
        case .reshuffleDay(let slots, let isApplied):
            self.slots = slots.map(StoredReshuffleSlot.init(from:))
            self.isApplied = isApplied
        }
    }

    func toDomain() -> AICompanionSuggestedAction {
        .reshuffleDay(slots: slots.map { $0.toDomain() }, isApplied: isApplied)
    }
}
