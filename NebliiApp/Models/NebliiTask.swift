import Foundation
import SwiftData

/// Primary visual task entity persisted in SwiftData for both Anytime and Timeline views.
@Model
public final class NebliiTask {
    public var id: UUID
    public var title: String
    public var notes: String
    public var emoji: String
    public var badgeColorRaw: String
    public var sectionRaw: String
    public var priorityRaw: String
    public var scheduledDate: Date?
    public var startTime: Date?
    public var durationMinutes: Int
    public var actualDurationMinutes: Int?
    public var isCompleted: Bool
    public var completedAt: Date?
    public var sortOrder: Int
    public var listID: UUID?
    public var categoryName: String?
    public var calendarEventIdentifier: String?
    public var repeatRuleRaw: String = TaskRepeatRule.none.rawValue
    public var hasAlarm: Bool = false
    public var travelTimeMinutes: Int = 0
    public var createdAt: Date

    @Relationship(deleteRule: .cascade, inverse: \SubTask.parentTask)
    public var subtasks: [SubTask] = []

    public var badgeColor: NebliiBadgeColor {
        get { NebliiBadgeColor(rawValue: badgeColorRaw) ?? .lavender }
        set { badgeColorRaw = newValue.rawValue }
    }

    public var section: TimeOfDaySection {
        get { TimeOfDaySection(rawValue: sectionRaw) ?? .anytime }
        set { sectionRaw = newValue.rawValue }
    }

    public var priority: TaskPriority {
        get { TaskPriority(rawValue: priorityRaw) ?? .medium }
        set { priorityRaw = newValue.rawValue }
    }

    public var repeatRule: TaskRepeatRule {
        get { TaskRepeatRule(rawValue: repeatRuleRaw) ?? .none }
        set { repeatRuleRaw = newValue.rawValue }
    }

    public var endTime: Date? {
        guard let startTime else {
            return nil
        }
        return startTime.addingTimeInterval(TimeInterval(max(1, durationMinutes) * 60))
    }

    public var isScheduled: Bool {
        scheduledDate != nil || startTime != nil
    }

    public var completedSubtaskCount: Int {
        subtasks.filter(\.isCompleted).count
    }

    public var formattedDuration: String {
        let clamped = max(1, durationMinutes)
        let hours = clamped / 60
        let minutes = clamped % 60
        if hours == 0 {
            return "\(minutes)m"
        }
        if minutes == 0 {
            return "\(hours)h"
        }
        return "\(hours)h \(minutes)m"
    }

    public init(
        id: UUID = UUID(),
        title: String,
        notes: String = "",
        emoji: String = "✅",
        badgeColor: NebliiBadgeColor = .lavender,
        section: TimeOfDaySection = .anytime,
        priority: TaskPriority = .medium,
        scheduledDate: Date? = nil,
        startTime: Date? = nil,
        durationMinutes: Int = 30,
        actualDurationMinutes: Int? = nil,
        isCompleted: Bool = false,
        completedAt: Date? = nil,
        sortOrder: Int = 0,
        listID: UUID? = nil,
        categoryName: String? = nil,
        calendarEventIdentifier: String? = nil,
        repeatRule: TaskRepeatRule = .none,
        hasAlarm: Bool = false,
        travelTimeMinutes: Int = 0,
        createdAt: Date = Date(),
        subtasks: [SubTask] = []
    ) {
        self.id = id
        self.title = title
        self.notes = notes
        self.emoji = emoji
        self.badgeColorRaw = badgeColor.rawValue
        self.sectionRaw = section.rawValue
        self.priorityRaw = priority.rawValue
        self.scheduledDate = scheduledDate
        self.startTime = startTime
        self.durationMinutes = max(1, durationMinutes)
        self.actualDurationMinutes = actualDurationMinutes.map { max(1, $0) }
        self.isCompleted = isCompleted
        self.completedAt = completedAt
        self.sortOrder = sortOrder
        self.listID = listID
        self.categoryName = categoryName
        self.calendarEventIdentifier = calendarEventIdentifier
        self.repeatRuleRaw = repeatRule.rawValue
        self.hasAlarm = hasAlarm
        self.travelTimeMinutes = max(0, travelTimeMinutes)
        self.createdAt = createdAt
        self.subtasks = subtasks
    }

    /// Accumulates real focused duration in whole minutes from a completed focus session.
    public func recordActualDuration(elapsedSeconds: Int) {
        guard elapsedSeconds >= 60 else { return }
        let recordedMinutes = max(1, Int((Double(elapsedSeconds) / 60.0).rounded()))
        actualDurationMinutes = (actualDurationMinutes ?? 0) + recordedMinutes
    }

    /// Toggles completion status and records or clears the completion timestamp.
    public func toggleCompleted(at date: Date = Date()) {
        isCompleted.toggle()
        completedAt = isCompleted ? date : nil
    }

    /// Updates schedule metadata and derives the time-of-day section when appropriate.
    public func reschedule(
        to date: Date?,
        startTime: Date? = nil,
        section: TimeOfDaySection? = nil
    ) {
        scheduledDate = date
        self.startTime = startTime
        if let section {
            self.section = section
        } else if let startTime {
            let hour = Calendar.current.component(.hour, from: startTime)
            self.section = TimeOfDaySection.section(forHour: hour)
        } else if date == nil {
            self.section = .anytime
        }
    }
}

/// Checklist item nested inside a `NebliiTask`.
@Model
public final class SubTask {
    public var id: UUID
    public var title: String
    public var isCompleted: Bool
    public var sortOrder: Int
    public var parentTask: NebliiTask?

    public init(
        id: UUID = UUID(),
        title: String,
        isCompleted: Bool = false,
        sortOrder: Int = 0,
        parentTask: NebliiTask? = nil
    ) {
        self.id = id
        self.title = title
        self.isCompleted = isCompleted
        self.sortOrder = sortOrder
        self.parentTask = parentTask
    }
}
