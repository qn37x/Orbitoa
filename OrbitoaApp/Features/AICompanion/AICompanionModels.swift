import Foundation

/// Author role for a message in the Orbitoa AI companion conversation.
public enum AICompanionRole: String, Codable, Equatable, Sendable {
    case assistant
    case user
}

/// Interactive follow-up action suggested by Orbitoa AI inside a chat turn.
public enum AICompanionSuggestedAction: Equatable, Sendable {
    case reshuffleDay(slots: [TodayReshuffleSlot], isApplied: Bool = false)

    public var slotCount: Int {
        switch self {
        case .reshuffleDay(let slots, _):
            return slots.count
        }
    }

    public var movedToNextDayCount: Int {
        switch self {
        case .reshuffleDay(let slots, _):
            return slots.filter(\.movedToNextDay).count
        }
    }

    public var isApplied: Bool {
        switch self {
        case .reshuffleDay(_, let applied):
            return applied
        }
    }
}

/// Task card proposed by Orbitoa AI from a natural-language brain dump.
public struct AICompanionProposedTask: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let title: String
    public let emoji: String
    public let badgeColor: OrbitoaBadgeColor
    public let section: TimeOfDaySection
    public let durationMinutes: Int
    public let suggestedStartTime: Date?
    public let subtasks: [String]
    public var isAccepted: Bool

    public init(
        id: UUID = UUID(),
        title: String,
        emoji: String,
        badgeColor: OrbitoaBadgeColor,
        section: TimeOfDaySection,
        durationMinutes: Int,
        suggestedStartTime: Date? = nil,
        subtasks: [String] = [],
        isAccepted: Bool = false
    ) {
        self.id = id
        self.title = title
        self.emoji = emoji
        self.badgeColor = badgeColor
        self.section = section
        self.durationMinutes = max(1, durationMinutes)
        self.suggestedStartTime = suggestedStartTime
        self.subtasks = subtasks
        self.isAccepted = isAccepted
    }
}

/// Single chat turn in the Orbitoa AI companion transcript.
public struct AICompanionMessage: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let role: AICompanionRole
    public let text: String
    public let timestamp: Date
    public var proposals: [AICompanionProposedTask]
    public var suggestedAction: AICompanionSuggestedAction?

    public init(
        id: UUID = UUID(),
        role: AICompanionRole,
        text: String,
        timestamp: Date = Date(),
        proposals: [AICompanionProposedTask] = [],
        suggestedAction: AICompanionSuggestedAction? = nil
    ) {
        self.id = id
        self.role = role
        self.text = text
        self.timestamp = timestamp
        self.proposals = proposals
        self.suggestedAction = suggestedAction
    }
}

/// Quick-start prompt chip displayed above the AI companion composer.
public struct AICompanionQuickPrompt: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let promptText: String
    public let systemImage: String

    public init(
        id: String,
        title: String,
        promptText: String,
        systemImage: String
    ) {
        self.id = id
        self.title = title
        self.promptText = promptText
        self.systemImage = systemImage
    }

    public static let defaultPrompts: [AICompanionQuickPrompt] = [
        AICompanionQuickPrompt(
            id: "plan-afternoon",
            title: "Plan my afternoon",
            promptText: "Answer emails for 20 minutes, deep work sprint for 45 minutes, then take a 15 minute walk",
            systemImage: "sun.max"
        ),
        AICompanionQuickPrompt(
            id: "break-down-laundry",
            title: "Break down laundry",
            promptText: "Do laundry for 40 minutes",
            systemImage: "sparkles"
        ),
        AICompanionQuickPrompt(
            id: "reshuffle-day",
            title: "Reshuffle my day",
            promptText: "I'm behind schedule, please reshuffle my day",
            systemImage: "arrow.triangle.2.circlepath"
        ),
        AICompanionQuickPrompt(
            id: "brain-dump-errands",
            title: "Brain dump errands",
            promptText: "Buy groceries for 30 minutes, pay bills for 15 minutes, then call the dentist",
            systemImage: "tray.and.arrow.down"
        )
    ]
}

/// Output produced by `AICompanionPlannerEngine` for a single user prompt.
public struct AICompanionPlanResult: Equatable, Sendable {
    public let replyText: String
    public let proposals: [AICompanionProposedTask]
    public let suggestedAction: AICompanionSuggestedAction?
    public let orbMood: OrbitoaOrbMood

    public init(
        replyText: String,
        proposals: [AICompanionProposedTask] = [],
        suggestedAction: AICompanionSuggestedAction? = nil,
        orbMood: OrbitoaOrbMood = .idle
    ) {
        self.replyText = replyText
        self.proposals = proposals
        self.suggestedAction = suggestedAction
        self.orbMood = orbMood
    }
}
