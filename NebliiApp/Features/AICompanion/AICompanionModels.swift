import Foundation

/// Author role for a message in the Neblii AI companion conversation.
public enum AICompanionRole: String, Codable, Equatable, Sendable {
    case assistant
    case user
}

/// Interactive follow-up action suggested by Neblii AI inside a chat turn.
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

/// Task card proposed by Neblii AI from a natural-language brain dump.
public struct AICompanionProposedTask: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let title: String
    public let emoji: String
    public let badgeColor: NebliiBadgeColor
    public let section: TimeOfDaySection
    public let priority: TaskPriority
    public let categoryName: String?
    public let durationMinutes: Int
    public let suggestedStartTime: Date?
    public let subtasks: [String]
    public var isAccepted: Bool

    public init(
        id: UUID = UUID(),
        title: String,
        emoji: String,
        badgeColor: NebliiBadgeColor,
        section: TimeOfDaySection,
        priority: TaskPriority = .medium,
        categoryName: String? = nil,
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
        self.priority = priority
        self.categoryName = categoryName
        self.durationMinutes = max(1, durationMinutes)
        self.suggestedStartTime = suggestedStartTime
        self.subtasks = subtasks
        self.isAccepted = isAccepted
    }
}

/// Single chat turn in the Neblii AI companion transcript.
public struct AICompanionMessage: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let role: AICompanionRole
    public let text: String
    public let timestamp: Date
    public var planTitle: String?
    public var proposals: [AICompanionProposedTask]
    public var workspacePlan: NebliiProposedWorkspacePlan?
    public var suggestedAction: AICompanionSuggestedAction?
    public let attachedImageThumbnails: [Data]

    public init(
        id: UUID = UUID(),
        role: AICompanionRole,
        text: String,
        timestamp: Date = Date(),
        planTitle: String? = nil,
        proposals: [AICompanionProposedTask] = [],
        workspacePlan: NebliiProposedWorkspacePlan? = nil,
        suggestedAction: AICompanionSuggestedAction? = nil,
        attachedImageThumbnails: [Data] = []
    ) {
        self.id = id
        self.role = role
        self.text = text
        self.timestamp = timestamp
        self.planTitle = planTitle
        self.proposals = proposals
        self.workspacePlan = workspacePlan
        self.suggestedAction = suggestedAction
        self.attachedImageThumbnails = attachedImageThumbnails
    }
}

/// Quick-start prompt chip displayed above the AI companion composer.
public struct AICompanionQuickPrompt: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let promptText: String
    public let systemImage: String
    public let emoji: String?

    public init(
        id: String,
        title: String,
        promptText: String,
        systemImage: String,
        emoji: String? = nil
    ) {
        self.id = id
        self.title = title
        self.promptText = promptText
        self.systemImage = systemImage
        self.emoji = emoji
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

    public static let heroPrompts: [AICompanionQuickPrompt] = [
        AICompanionQuickPrompt(
            id: "organize-thoughts",
            title: "Organize my thoughts",
            promptText: "Ask what’s on my mind, then help turn it into actionable tasks and choose one small next step. "
                + "Ask one question at a time. Confirm before adding or changing tasks.",
            systemImage: "brain",
            emoji: "🧠"
        ),
        AICompanionQuickPrompt(
            id: "prioritize-todos",
            title: "Prioritize my to-dos",
            promptText: "Help me prioritize my to-dos by impact and urgency, and suggest what to tackle first.",
            systemImage: "checkmark.square.fill",
            emoji: "✅"
        ),
        AICompanionQuickPrompt(
            id: "plan-my-day",
            title: "Plan my day",
            promptText: "Help me plan my day into calm, focused blocks with short breaks.",
            systemImage: "calendar",
            emoji: "📅"
        )
    ]
}

/// Spoken/typed language preference shown in the focused AI composer pill.
public enum AICompanionLanguageOption: String, CaseIterable, Identifiable, Sendable {
    case english
    case spanish

    public var id: String { rawValue }

    public var pillLabel: String {
        switch self {
        case .english: return "ENGLISH"
        case .spanish: return "SPANISH"
        }
    }

    public var displayName: String {
        switch self {
        case .english: return "English"
        case .spanish: return "Spanish"
        }
    }

    public var localeIdentifier: String {
        switch self {
        case .english: return "en-US"
        case .spanish: return "es-MX"
        }
    }
}

/// Output produced by `AICompanionPlannerEngine` for a single user prompt.
public struct AICompanionPlanResult: Equatable, Sendable {
    public let replyText: String
    public let proposals: [AICompanionProposedTask]
    public let suggestedAction: AICompanionSuggestedAction?
    public let orbMood: NebliiOrbMood

    public init(
        replyText: String,
        proposals: [AICompanionProposedTask] = [],
        suggestedAction: AICompanionSuggestedAction? = nil,
        orbMood: NebliiOrbMood = .idle
    ) {
        self.replyText = replyText
        self.proposals = proposals
        self.suggestedAction = suggestedAction
        self.orbMood = orbMood
    }
}

private struct PersistedProposedTaskDTO: Codable {
    let id: UUID
    let title: String
    let emoji: String
    let badgeColorRaw: String
    let sectionRaw: String
    let priorityRaw: String?
    let categoryName: String?
    let durationMinutes: Int
    let suggestedStartTime: Date?
    let subtasks: [String]
    let isAccepted: Bool

    init(from proposal: AICompanionProposedTask) {
        self.id = proposal.id
        self.title = proposal.title
        self.emoji = proposal.emoji
        self.badgeColorRaw = proposal.badgeColor.rawValue
        self.sectionRaw = proposal.section.rawValue
        self.priorityRaw = proposal.priority.rawValue
        self.categoryName = proposal.categoryName
        self.durationMinutes = proposal.durationMinutes
        self.suggestedStartTime = proposal.suggestedStartTime
        self.subtasks = proposal.subtasks
        self.isAccepted = proposal.isAccepted
    }

    func toProposedTask() -> AICompanionProposedTask {
        AICompanionProposedTask(
            id: id,
            title: title,
            emoji: emoji,
            badgeColor: NebliiBadgeColor(rawValue: badgeColorRaw) ?? .lavender,
            section: TimeOfDaySection(rawValue: sectionRaw) ?? .anytime,
            priority: priorityRaw.flatMap(TaskPriority.init(rawValue:)) ?? .medium,
            categoryName: categoryName,
            durationMinutes: durationMinutes,
            suggestedStartTime: suggestedStartTime,
            subtasks: subtasks,
            isAccepted: isAccepted
        )
    }
}

private struct PersistedReshuffleSlotDTO: Codable {
    let taskID: UUID
    let newStartTime: Date
    let newSectionRaw: String
    let movedToNextDay: Bool

    init(from slot: TodayReshuffleSlot) {
        self.taskID = slot.taskID
        self.newStartTime = slot.newStartTime
        self.newSectionRaw = slot.newSection.rawValue
        self.movedToNextDay = slot.movedToNextDay
    }

    func toSlot() -> TodayReshuffleSlot {
        TodayReshuffleSlot(
            taskID: taskID,
            newStartTime: newStartTime,
            newSection: TimeOfDaySection(rawValue: newSectionRaw) ?? .anytime,
            movedToNextDay: movedToNextDay
        )
    }
}

private struct PersistedMessageMetadataDTO: Codable {
    let planTitle: String?
    let proposals: [PersistedProposedTaskDTO]
    let workspacePlan: NebliiProposedWorkspacePlan?
    let reshuffleSlots: [PersistedReshuffleSlotDTO]?
    let reshuffleApplied: Bool?
    let attachedImageThumbnails: [Data]?
}

public extension AICompanionMessage {
    /// Restores an `AICompanionMessage` from a persisted SwiftData `NebliiChatMessage`.
    init(persisted: NebliiChatMessage) {
        var decodedPlanTitle: String?
        var decodedProposals: [AICompanionProposedTask] = []
        var decodedWorkspacePlan: NebliiProposedWorkspacePlan?
        var decodedAction: AICompanionSuggestedAction?
        var decodedThumbnails: [Data] = []
        if let data = persisted.metadataJSON,
           let dto = try? JSONDecoder().decode(PersistedMessageMetadataDTO.self, from: data) {
            decodedPlanTitle = dto.planTitle
            decodedProposals = dto.proposals.map { $0.toProposedTask() }
            decodedWorkspacePlan = dto.workspacePlan
            decodedThumbnails = dto.attachedImageThumbnails ?? []
            if let slots = dto.reshuffleSlots {
                decodedAction = .reshuffleDay(
                    slots: slots.map { $0.toSlot() },
                    isApplied: dto.reshuffleApplied ?? false
                )
            }
        }
        self.init(
            id: persisted.id,
            role: persisted.role,
            text: persisted.content,
            timestamp: persisted.timestamp,
            planTitle: decodedPlanTitle,
            proposals: decodedProposals,
            workspacePlan: decodedWorkspacePlan,
            suggestedAction: decodedAction,
            attachedImageThumbnails: decodedThumbnails
        )
    }

    /// Encodes optional proposal cards, workspace change plans, suggested actions, and image thumbnails.
    func encodeMetadata() -> Data? {
        let hasImages = !attachedImageThumbnails.isEmpty
        guard !proposals.isEmpty || workspacePlan != nil || suggestedAction != nil || planTitle != nil || hasImages else {
            return nil
        }
        var slotsDTO: [PersistedReshuffleSlotDTO]?
        var applied: Bool?
        if case .reshuffleDay(let slots, let isApplied) = suggestedAction {
            slotsDTO = slots.map { PersistedReshuffleSlotDTO(from: $0) }
            applied = isApplied
        }
        let dto = PersistedMessageMetadataDTO(
            planTitle: planTitle,
            proposals: proposals.map { PersistedProposedTaskDTO(from: $0) },
            workspacePlan: workspacePlan,
            reshuffleSlots: slotsDTO,
            reshuffleApplied: applied,
            attachedImageThumbnails: hasImages ? attachedImageThumbnails : nil
        )
        return try? JSONEncoder().encode(dto)
    }

    /// Creates a SwiftData `NebliiChatMessage` representation for persistence.
    func makePersistedMessage(sortOrder: Int, session: NebliiChatSession? = nil) -> NebliiChatMessage {
        NebliiChatMessage(
            id: id,
            role: role,
            content: text,
            timestamp: timestamp,
            sortOrder: sortOrder,
            metadataJSON: encodeMetadata(),
            session: session
        )
    }
}

public extension NebliiChatMessage {
    /// Converts this persisted message into an `AICompanionMessage` value for the chat transcript.
    func toCompanionMessage() -> AICompanionMessage {
        AICompanionMessage(persisted: self)
    }
}
