import Foundation
import SwiftData

/// Reusable multi-step visual routine template scheduled across weekdays.
@Model
public final class RoutineTemplate {
    public var id: UUID
    public var title: String
    public var summary: String
    public var emoji: String
    public var badgeColorRaw: String
    public var sectionRaw: String
    public var isBuiltIn: Bool
    public var isActive: Bool
    public var weekdays: [Int]

    @Relationship(deleteRule: .cascade, inverse: \RoutineStep.routine)
    public var steps: [RoutineStep] = []

    public var badgeColor: OrbitoaBadgeColor {
        get { OrbitoaBadgeColor(rawValue: badgeColorRaw) ?? .lavender }
        set { badgeColorRaw = newValue.rawValue }
    }

    public var section: TimeOfDaySection {
        get { TimeOfDaySection(rawValue: sectionRaw) ?? .morning }
        set { sectionRaw = newValue.rawValue }
    }

    public var totalDurationMinutes: Int {
        steps.reduce(0) { partial, step in
            partial + max(1, step.durationMinutes)
        }
    }

    public init(
        id: UUID = UUID(),
        title: String,
        summary: String = "",
        emoji: String = "✨",
        badgeColor: OrbitoaBadgeColor = .lavender,
        section: TimeOfDaySection = .morning,
        isBuiltIn: Bool = false,
        isActive: Bool = true,
        weekdays: [Int] = [2, 3, 4, 5, 6],
        steps: [RoutineStep] = []
    ) {
        self.id = id
        self.title = title
        self.summary = summary
        self.emoji = emoji
        self.badgeColorRaw = badgeColor.rawValue
        self.sectionRaw = section.rawValue
        self.isBuiltIn = isBuiltIn
        self.isActive = isActive
        self.weekdays = weekdays
        self.steps = steps
    }
}

/// Individual timed step inside a `RoutineTemplate`.
@Model
public final class RoutineStep {
    public var id: UUID
    public var title: String
    public var emoji: String
    public var durationMinutes: Int
    public var sortOrder: Int
    public var routine: RoutineTemplate?

    public init(
        id: UUID = UUID(),
        title: String,
        emoji: String = "🔹",
        durationMinutes: Int = 5,
        sortOrder: Int = 0,
        routine: RoutineTemplate? = nil
    ) {
        self.id = id
        self.title = title
        self.emoji = emoji
        self.durationMinutes = max(1, durationMinutes)
        self.sortOrder = sortOrder
        self.routine = routine
    }
}
