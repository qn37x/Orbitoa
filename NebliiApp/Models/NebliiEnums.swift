import Foundation

/// Sections of the day used to group tasks and routines on the timeline.
public enum TimeOfDaySection: String, CaseIterable, Codable, Sendable, Identifiable {
    case anytime
    case morning
    case day
    case evening

    public var id: String { rawValue }

    public var displayTitle: String {
        switch self {
        case .anytime:
            return "ANYTIME"
        case .morning:
            return "MORNING"
        case .day:
            return "DAY"
        case .evening:
            return "EVENING"
        }
    }

    /// Calendar section header label matching the Today planner (`NOON` for `.day`).
    public var calendarDisplayTitle: String {
        switch self {
        case .anytime:
            return "ANYTIME"
        case .morning:
            return "MORNING"
        case .day:
            return "NOON"
        case .evening:
            return "EVENING"
        }
    }

    /// Title-cased label used inside menus and pickers.
    public var menuTitle: String {
        switch self {
        case .anytime:
            return "Anytime"
        case .morning:
            return "Morning"
        case .day:
            return "Noon"
        case .evening:
            return "Evening"
        }
    }

    public var systemImage: String {
        switch self {
        case .anytime:
            return "clock"
        case .morning:
            return "sunrise"
        case .day:
            return "sun.max"
        case .evening:
            return "moon.stars"
        }
    }

    public var sortOrder: Int {
        switch self {
        case .anytime:
            return 0
        case .morning:
            return 1
        case .day:
            return 2
        case .evening:
            return 3
        }
    }

    public var defaultStartHour: Int? {
        switch self {
        case .anytime:
            return nil
        case .morning:
            return 8
        case .day:
            return 12
        case .evening:
            return 18
        }
    }

    /// Maps an optional 24-hour value into its corresponding `TimeOfDaySection`.
    public static func section(forHour hour: Int?) -> TimeOfDaySection {
        guard let hour else {
            return .anytime
        }
        if hour < 12 {
            return .morning
        }
        if hour < 17 {
            return .day
        }
        return .evening
    }
}

/// Grouping display layout for the Calendar (Today) planner.
public enum TodayGroupingMode: String, CaseIterable, Codable, Sendable, Identifiable {
    case list
    case timeline
    case dayRing

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .list:
            return "List"
        case .timeline:
            return "Timeline"
        case .dayRing:
            return "Day Ring"
        }
    }

    public var systemImage: String {
        switch self {
        case .list:
            return "checklist"
        case .timeline:
            return "rectangle.split.1x2"
        case .dayRing:
            return "clock"
        }
    }
}

/// Recurrence cadence for a scheduled `NebliiTask`.
public enum TaskRepeatRule: String, CaseIterable, Codable, Sendable, Identifiable {
    case none
    case daily
    case weekdays
    case weekends
    case weekly
    case biweekly
    case monthly
    case quarterly
    case yearly

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .none: return "Does not repeat"
        case .daily: return "Every day"
        case .weekdays: return "Every weekday"
        case .weekends: return "Every weekend"
        case .weekly: return "Every week"
        case .biweekly: return "Every 2 weeks"
        case .monthly: return "Every month"
        case .quarterly: return "Every 3 months"
        case .yearly: return "Every year"
        }
    }

    /// Compact uppercase pill label for the Quick-Add inline bar.
    public var quickAddLabel: String {
        switch self {
        case .none: return "NO"
        case .daily: return "DAILY"
        case .weekdays: return "WKDAYS"
        case .weekends: return "WKENDS"
        case .weekly: return "WEEKLY"
        case .biweekly: return "2 WKS"
        case .monthly: return "MONTHLY"
        case .quarterly: return "3 MOS"
        case .yearly: return "YEARLY"
        }
    }
}

/// Priority level assigned to a `NebliiTask`.
public enum TaskPriority: String, CaseIterable, Codable, Sendable, Identifiable {
    case low
    case medium
    case high

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .low:
            return "Low"
        case .medium:
            return "Medium"
        case .high:
            return "High"
        }
    }

    public var sortOrder: Int {
        switch self {
        case .low:
            return 0
        case .medium:
            return 1
        case .high:
            return 2
        }
    }
}

/// Supported sorting strategies for task collections.
public enum TaskSortOption: String, CaseIterable, Codable, Sendable, Identifiable {
    case manual
    case chronological
    case priority
    case duration
    case alphabetical

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .manual:
            return "Manual"
        case .chronological:
            return "Chronological"
        case .priority:
            return "Priority"
        case .duration:
            return "Duration"
        case .alphabetical:
            return "Alphabetical"
        }
    }
}

/// Ambient soundscapes available during focus sessions.
public enum SoundscapeKind: String, CaseIterable, Codable, Sendable, Identifiable {
    case silence
    case lofiBeats
    case rainOnWindow
    case brownNoise
    case forestBreeze
    case softPiano

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .silence:
            return "Silence"
        case .lofiBeats:
            return "Lo-Fi Beats"
        case .rainOnWindow:
            return "Rain on Window"
        case .brownNoise:
            return "Brown Noise"
        case .forestBreeze:
            return "Forest Breeze"
        case .softPiano:
            return "Soft Piano"
        }
    }

    public var systemImage: String {
        switch self {
        case .silence:
            return "speaker.slash"
        case .lofiBeats:
            return "headphones"
        case .rainOnWindow:
            return "cloud.rain"
        case .brownNoise:
            return "waveform"
        case .forestBreeze:
            return "leaf"
        case .softPiano:
            return "pianokeys"
        }
    }

    public var subtitle: String {
        switch self {
        case .silence:
            return "Quiet timer with gentle chime cues"
        case .lofiBeats:
            return "Warm mellow rhythms for steady flow"
        case .rainOnWindow:
            return "Soft steady rainfall ambiance"
        case .brownNoise:
            return "Deep low-frequency focus blanket"
        case .forestBreeze:
            return "Calm wind through pine canopies"
        case .softPiano:
            return "Minimalist acoustic notes"
        }
    }
}

/// Emotional check-in states recorded in mood reflections.
public enum MoodKind: String, CaseIterable, Codable, Sendable, Identifiable {
    case calm
    case focused
    case energized
    case overwhelmed
    case tired
    case grateful

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .calm:
            return "Calm"
        case .focused:
            return "Focused"
        case .energized:
            return "Energized"
        case .overwhelmed:
            return "Overwhelmed"
        case .tired:
            return "Tired"
        case .grateful:
            return "Grateful"
        }
    }

    public var emoji: String {
        switch self {
        case .calm:
            return "😌"
        case .focused:
            return "🎯"
        case .energized:
            return "⚡"
        case .overwhelmed:
            return "🌊"
        case .tired:
            return "🌙"
        case .grateful:
            return "💛"
        }
    }

    public var badgeColor: NebliiBadgeColor {
        switch self {
        case .calm:
            return .mint
        case .focused:
            return .lavender
        case .energized:
            return .butter
        case .overwhelmed:
            return .blush
        case .tired:
            return .sky
        case .grateful:
            return .peach
        }
    }

    public var energyScore: Int {
        switch self {
        case .tired:
            return 1
        case .overwhelmed:
            return 2
        case .calm:
            return 3
        case .grateful:
            return 4
        case .focused:
            return 4
        case .energized:
            return 5
        }
    }
}

/// Supported external calendar synchronization providers.
public enum CalendarProvider: String, CaseIterable, Codable, Sendable, Identifiable {
    case appleEventKit
    case googleCalendar

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .appleEventKit:
            return "Apple Calendar"
        case .googleCalendar:
            return "Google Calendar"
        }
    }

    public var systemImage: String {
        switch self {
        case .appleEventKit:
            return "calendar"
        case .googleCalendar:
            return "globe"
        }
    }
}

/// Onboarding preference representing how the user prefers to plan.
public enum PlanningStyle: String, CaseIterable, Codable, Sendable, Identifiable {
    case structuredRoutines
    case flexibleTodos
    case hybridVisual

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .structuredRoutines:
            return "Structured Routines"
        case .flexibleTodos:
            return "Flexible To-Dos"
        case .hybridVisual:
            return "Hybrid Visual Day"
        }
    }

    public var subtitle: String {
        switch self {
        case .structuredRoutines:
            return "Time-blocked anchors and predictable rituals"
        case .flexibleTodos:
            return "Low-pressure lists you tackle whenever ready"
        case .hybridVisual:
            return "Gentle timeline blocks paired with an anytime list"
        }
    }

    public var emoji: String {
        switch self {
        case .structuredRoutines:
            return "🗓️"
        case .flexibleTodos:
            return "📝"
        case .hybridVisual:
            return "✨"
        }
    }
}
