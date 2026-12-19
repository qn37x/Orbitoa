import Foundation

/// Supported speech recognition locales selectable in the AI Companion composer.
public enum AICompanionSpeechLocale: String, CaseIterable, Codable, Equatable, Sendable, Identifiable {
    case english = "en-US"
    case spanish = "es-MX"

    public var id: String { rawValue }

    public var pillTitle: String {
        switch self {
        case .english:
            return "ENGLISH"
        case .spanish:
            return "ESPAÑOL"
        }
    }

    public var displayName: String {
        switch self {
        case .english:
            return "English (US)"
        case .spanish:
            return "Español (MX)"
        }
    }
}

/// Visual presentation mode for the AI Companion composer bar.
public enum AICompanionComposerMode: Equatable, Sendable {
    case collapsed
    case typing
    case recording
    case draftReview
}

/// Author role for a message in the AI companion conversation.
public enum AICompanionRole: String, Codable, Equatable, Sendable {
    case assistant
    case user
}

/// Interactive follow-up action suggested by the AI companion inside a chat turn.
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

/// Task card proposed by the AI companion from a natural-language brain dump.
public struct AICompanionProposedTask: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let title: String
    public let emoji: String
    public let badgeColor: YolloaBadgeColor
    public let section: TimeOfDaySection
    public let durationMinutes: Int
    public let suggestedStartTime: Date?
    public let subtasks: [String]
    public var isAccepted: Bool

    public init(
        id: UUID = UUID(),
        title: String,
        emoji: String,
        badgeColor: YolloaBadgeColor,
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

/// Single chat turn in the AI companion transcript.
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
    public let emoji: String

    public init(
        id: String,
        title: String,
        promptText: String,
        systemImage: String,
        emoji: String = "✨"
    ) {
        self.id = id
        self.title = title
        self.promptText = promptText
        self.systemImage = systemImage
        self.emoji = emoji
    }

    public static let defaultPrompts: [AICompanionQuickPrompt] = [
        AICompanionQuickPrompt(
            id: "organize-thoughts",
            title: "Organize my thoughts",
            promptText: "Ask what’s on my mind, then help turn it into actionable tasks and choose "
                + "one small next step. Ask one question at a time. Confirm before adding or changing tasks.",
            systemImage: "brain",
            emoji: "🧠"
        ),
        AICompanionQuickPrompt(
            id: "prioritize-todos",
            title: "Prioritize my to-dos",
            promptText: "Review my current to-dos, help me pick the top three priorities, "
                + "and suggest one gentle task to start with.",
            systemImage: "checkmark.square",
            emoji: "✅"
        ),
        AICompanionQuickPrompt(
            id: "plan-my-day",
            title: "Plan my day",
            promptText: "Help me structure today into calm time blocks with short breathers between tasks.",
            systemImage: "calendar",
            emoji: "📅"
        )
    ]
}

/// Output produced by `AICompanionPlannerEngine` for a single user prompt.
public struct AICompanionPlanResult: Equatable, Sendable {
    public let replyText: String
    public let proposals: [AICompanionProposedTask]
    public let suggestedAction: AICompanionSuggestedAction?
    public let orbMood: YolloaOrbMood

    public init(
        replyText: String,
        proposals: [AICompanionProposedTask] = [],
        suggestedAction: AICompanionSuggestedAction? = nil,
        orbMood: YolloaOrbMood = .idle
    ) {
        self.replyText = replyText
        self.proposals = proposals
        self.suggestedAction = suggestedAction
        self.orbMood = orbMood
    }
}
