import Foundation

/// Editable draft representation of a single step within a routine.
public struct RoutineStepDraft: Identifiable, Equatable, Hashable, Sendable {
    public var id: UUID
    public var title: String
    public var emoji: String
    public var durationMinutes: Int

    public init(
        id: UUID = UUID(),
        title: String = "",
        emoji: String = "🔹",
        durationMinutes: Int = 5
    ) {
        self.id = id
        self.title = title
        self.emoji = emoji
        self.durationMinutes = durationMinutes
    }
}

/// Curated built-in routine blueprint users can explore and adopt into their library.
public struct RoutineLibraryTemplate: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let title: String
    public let summary: String
    public let emoji: String
    public let badgeColor: OrbitoaBadgeColor
    public let section: TimeOfDaySection
    public let weekdays: [Int]
    public let steps: [RoutineStepDraft]

    public var totalDurationMinutes: Int {
        RoutinesCatalogEngine.totalDurationMinutes(for: steps)
    }

    public var formattedWeekdays: String {
        RoutinesCatalogEngine.formatWeekdays(weekdays)
    }

    public init(
        id: UUID,
        title: String,
        summary: String,
        emoji: String,
        badgeColor: OrbitoaBadgeColor,
        section: TimeOfDaySection,
        weekdays: [Int],
        steps: [RoutineStepDraft]
    ) {
        self.id = id
        self.title = title
        self.summary = summary
        self.emoji = emoji
        self.badgeColor = badgeColor
        self.section = section
        self.weekdays = weekdays
        self.steps = steps
    }
}

/// Scheduled timeline slice computed for a single `RoutineStep`.
public struct RoutineScheduledStep: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let title: String
    public let emoji: String
    public let sortOrder: Int
    public let startTime: Date
    public let durationMinutes: Int
    public let section: TimeOfDaySection

    public var endTime: Date {
        startTime.addingTimeInterval(TimeInterval(max(1, durationMinutes) * 60))
    }

    public init(
        id: UUID,
        title: String,
        emoji: String,
        sortOrder: Int,
        startTime: Date,
        durationMinutes: Int,
        section: TimeOfDaySection
    ) {
        self.id = id
        self.title = title
        self.emoji = emoji
        self.sortOrder = sortOrder
        self.startTime = startTime
        self.durationMinutes = max(1, durationMinutes)
        self.section = section
    }
}

/// Mutable draft payload used by `RoutineEditorView` to create or update a `RoutineTemplate`.
public struct RoutineEditorDraft: Equatable, Sendable {
    public var title: String
    public var summary: String
    public var emoji: String
    public var badgeColor: OrbitoaBadgeColor
    public var section: TimeOfDaySection
    public var isActive: Bool
    public var weekdays: [Int]
    public var steps: [RoutineStepDraft]

    public var totalDurationMinutes: Int {
        RoutinesCatalogEngine.totalDurationMinutes(for: steps)
    }

    public init(
        title: String = "",
        summary: String = "",
        emoji: String = "✨",
        badgeColor: OrbitoaBadgeColor = .lavender,
        section: TimeOfDaySection = .morning,
        isActive: Bool = true,
        weekdays: [Int] = [2, 3, 4, 5, 6],
        steps: [RoutineStepDraft] = [RoutineStepDraft(title: "First step", emoji: "🔹", durationMinutes: 5)]
    ) {
        self.title = title
        self.summary = summary
        self.emoji = emoji
        self.badgeColor = badgeColor
        self.section = section
        self.isActive = isActive
        self.weekdays = weekdays
        self.steps = steps
    }

    public init(routine: RoutineTemplate) {
        let ordered = RoutinesCatalogEngine.orderedSteps(from: routine)
        self.title = routine.title
        self.summary = routine.summary
        self.emoji = routine.emoji
        self.badgeColor = routine.badgeColor
        self.section = routine.section
        self.isActive = routine.isActive
        self.weekdays = RoutinesCatalogEngine.sanitizeWeekdays(routine.weekdays)
        self.steps = ordered.map { step in
            RoutineStepDraft(
                id: step.id,
                title: step.title,
                emoji: step.emoji,
                durationMinutes: max(1, step.durationMinutes)
            )
        }
    }
}

/// Specific validation issues detected in a `RoutineEditorDraft`.
public enum RoutineDraftValidationIssue: String, Equatable, Hashable, Sendable {
    case emptyTitle
    case noSteps
    case emptyStepTitle
    case invalidStepDuration
    case invalidWeekdays
}

/// Validation outcome for a routine editor draft.
public struct RoutineDraftValidationResult: Equatable, Sendable {
    public let isValid: Bool
    public let issues: [RoutineDraftValidationIssue]
    public let errorMessage: String?

    public init(
        isValid: Bool,
        issues: [RoutineDraftValidationIssue],
        errorMessage: String?
    ) {
        self.isValid = isValid
        self.issues = issues
        self.errorMessage = errorMessage
    }
}

public extension RoutinesCatalogEngine {
    static let curatedEmojis: [String] = [
        "✨", "🌅", "🌱", "🎧", "📚", "🌙", "☕️", "🧘", "🧹", "📝", "🏃", "💧"
    ]

    static let builtInBlueprints: [RoutineLibraryTemplate] = [
        RoutineLibraryTemplate(
            id: UUID(uuidString: "22222222-2222-4222-8222-000000000001") ?? UUID(),
            title: "Morning Launch",
            summary: "Gentle sequence to begin the morning grounded and hydrated.",
            emoji: "🌅",
            badgeColor: .peach,
            section: .morning,
            weekdays: [2, 3, 4, 5, 6],
            steps: [
                RoutineStepDraft(title: "Hydrate & breathe", emoji: "💧", durationMinutes: 5),
                RoutineStepDraft(title: "Light movement", emoji: "🧘", durationMinutes: 10),
                RoutineStepDraft(title: "Pick top 3 intentions", emoji: "📝", durationMinutes: 10)
            ]
        ),
        RoutineLibraryTemplate(
            id: UUID(uuidString: "22222222-2222-4222-8222-000000000002") ?? UUID(),
            title: "ADHD Gentle Start",
            summary: "Low-friction sensory warm-up to ease out of morning inertia.",
            emoji: "🌱",
            badgeColor: .mint,
            section: .morning,
            weekdays: [1, 2, 3, 4, 5, 6, 7],
            steps: [
                RoutineStepDraft(title: "Open blinds & warm drink", emoji: "☕️", durationMinutes: 5),
                RoutineStepDraft(title: "Check one anchor task", emoji: "✨", durationMinutes: 5),
                RoutineStepDraft(title: "Two-minute tidy", emoji: "🧹", durationMinutes: 5)
            ]
        ),
        RoutineLibraryTemplate(
            id: UUID(uuidString: "22222222-2222-4222-8222-000000000003") ?? UUID(),
            title: "Deep Focus Reset",
            summary: "Transition cleanly into protected studio time with fewer distractions.",
            emoji: "🎧",
            badgeColor: .lavender,
            section: .day,
            weekdays: [2, 3, 4, 5, 6],
            steps: [
                RoutineStepDraft(title: "Clear desk surface", emoji: "🧹", durationMinutes: 5),
                RoutineStepDraft(title: "Set ambient soundscape", emoji: "🎵", durationMinutes: 5),
                RoutineStepDraft(title: "Single-task sprint", emoji: "⏱️", durationMinutes: 25)
            ]
        ),
        RoutineLibraryTemplate(
            id: UUID(uuidString: "22222222-2222-4222-8222-000000000004") ?? UUID(),
            title: "Study Sprint",
            summary: "Structured active-recall sprint followed by a brief brain rest.",
            emoji: "📚",
            badgeColor: .sky,
            section: .day,
            weekdays: [2, 3, 4, 5, 6],
            steps: [
                RoutineStepDraft(title: "Gather study notes", emoji: "📝", durationMinutes: 5),
                RoutineStepDraft(title: "Focused study block", emoji: "🧠", durationMinutes: 25),
                RoutineStepDraft(title: "Stretch & water break", emoji: "💧", durationMinutes: 5)
            ]
        ),
        RoutineLibraryTemplate(
            id: UUID(uuidString: "22222222-2222-4222-8222-000000000005") ?? UUID(),
            title: "Evening Wind-Down",
            summary: "Close the day peacefully and set tomorrow up smoothly.",
            emoji: "🌙",
            badgeColor: .sky,
            section: .evening,
            weekdays: [1, 2, 3, 4, 5, 6, 7],
            steps: [
                RoutineStepDraft(title: "Tidy living space", emoji: "🪴", durationMinutes: 10),
                RoutineStepDraft(title: "Preview tomorrow", emoji: "📅", durationMinutes: 10),
                RoutineStepDraft(title: "Screen-free reading", emoji: "📖", durationMinutes: 20)
            ]
        ),
        RoutineLibraryTemplate(
            id: UUID(uuidString: "22222222-2222-4222-8222-000000000006") ?? UUID(),
            title: "Sunday Reset",
            summary: "Flexible weekly check-in to clear clutter and choose gentle priorities.",
            emoji: "🧺",
            badgeColor: .butter,
            section: .anytime,
            weekdays: [1],
            steps: [
                RoutineStepDraft(title: "Refresh laundry & desk", emoji: "🧺", durationMinutes: 15),
                RoutineStepDraft(title: "Brain dump inbox", emoji: "🗒️", durationMinutes: 10),
                RoutineStepDraft(title: "Map key anchors", emoji: "🗓️", durationMinutes: 10)
            ]
        )
    ]
}
