import Foundation
import SwiftData

/// Persisted log of a completed or stopped focus timer session.
@Model
public final class FocusSessionRecord {
    public var id: UUID
    public var taskID: UUID?
    public var taskTitle: String
    public var taskEmoji: String
    public var plannedMinutes: Int
    public var elapsedSeconds: Int
    public var soundscapeRaw: String
    public var startedAt: Date
    public var completedAt: Date?
    public var didComplete: Bool

    public var soundscape: SoundscapeKind {
        get { SoundscapeKind(rawValue: soundscapeRaw) ?? .silence }
        set { soundscapeRaw = newValue.rawValue }
    }

    public var completionRatio: Double {
        let plannedSeconds = Double(max(1, plannedMinutes) * 60)
        let ratio = Double(max(0, elapsedSeconds)) / plannedSeconds
        return min(max(ratio, 0.0), 1.0)
    }

    public init(
        id: UUID = UUID(),
        taskID: UUID? = nil,
        taskTitle: String,
        taskEmoji: String = "⏱️",
        plannedMinutes: Int = 25,
        elapsedSeconds: Int = 0,
        soundscape: SoundscapeKind = .silence,
        startedAt: Date = Date(),
        completedAt: Date? = nil,
        didComplete: Bool = false
    ) {
        self.id = id
        self.taskID = taskID
        self.taskTitle = taskTitle
        self.taskEmoji = taskEmoji
        self.plannedMinutes = max(1, plannedMinutes)
        self.elapsedSeconds = max(0, elapsedSeconds)
        self.soundscapeRaw = soundscape.rawValue
        self.startedAt = startedAt
        self.completedAt = completedAt
        self.didComplete = didComplete
    }
}

/// Emotional check-in reflection captured after a task, focus session, or day review.
@Model
public final class MoodReflection {
    public var id: UUID
    public var moodRaw: String
    public var energyLevel: Int
    public var note: String
    public var relatedTaskID: UUID?
    public var createdAt: Date

    public var mood: MoodKind {
        get { MoodKind(rawValue: moodRaw) ?? .calm }
        set { moodRaw = newValue.rawValue }
    }

    public init(
        id: UUID = UUID(),
        mood: MoodKind,
        energyLevel: Int? = nil,
        note: String = "",
        relatedTaskID: UUID? = nil,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.moodRaw = mood.rawValue
        self.energyLevel = min(max(energyLevel ?? mood.energyScore, 1), 5)
        self.note = note
        self.relatedTaskID = relatedTaskID
        self.createdAt = createdAt
    }
}

