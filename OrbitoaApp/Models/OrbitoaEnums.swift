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

/// Priority level assigned to a `OrbitoaTask`.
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
    case chronological
    case priority
    case duration
    case alphabetical

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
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

    public var badgeColor: OrbitoaBadgeColor {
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

/// Milestone trophies unlocked through gentle consistency.
public enum TrophyKind: String, CaseIterable, Codable, Sendable, Identifiable {
    case ignition
    case earlyBird
    case deepDiver
    case routineMaster
    case mindfulWeek
    case brainDumper
    case calendarPro
    case steadyFlame

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .ignition:
            return "First Spark"
        case .earlyBird:
            return "Early Bird"
        case .deepDiver:
            return "Deep Diver"
        case .routineMaster:
            return "Routine Master"
        case .mindfulWeek:
            return "Mindful Week"
        case .brainDumper:
            return "Brain Dumper"
        case .calendarPro:
            return "Calendar Pro"
        case .steadyFlame:
            return "Steady Flame"
        }
    }

    public var subtitle: String {
        switch self {
        case .ignition:
            return "Complete your very first planned task"
        case .earlyBird:
            return "Finish 3 morning tasks before noon"
        case .deepDiver:
            return "Complete 5 guided focus sessions"
        case .routineMaster:
            return "Run 5 visual routines from start to finish"
        case .mindfulWeek:
            return "Log 7 gentle mood reflections"
        case .brainDumper:
            return "Capture 10 tasks into your anytime space"
        case .calendarPro:
            return "Connect an external calendar to your day"
        case .steadyFlame:
            return "Check in for 14 calm planning days"
        }
    }

    public var unlockRequirement: Int {
        switch self {
        case .ignition:
            return 1
        case .earlyBird:
            return 3
        case .deepDiver:
            return 5
        case .routineMaster:
            return 5
        case .mindfulWeek:
            return 7
        case .brainDumper:
            return 10
        case .calendarPro:
            return 1
        case .steadyFlame:
            return 14
        }
    }

    public var gradientHexStops: [String] {
        switch self {
        case .ignition:
            return ["#8B78FF", "#D5C8F8"]
        case .earlyBird:
            return ["#FFB36B", "#FFF2B2"]
        case .deepDiver:
            return ["#5B8CFF", "#D6ECFF"]
        case .routineMaster:
            return ["#47C983", "#D7F5EE"]
        case .mindfulWeek:
            return ["#E57399", "#FFE0E9"]
        case .brainDumper:
            return ["#9A89FF", "#EEECFB"]
        case .calendarPro:
            return ["#3AA89A", "#DCEFE0"]
        case .steadyFlame:
            return ["#FF7E5F", "#FFE6D4"]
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

/// Subscription entitlement tiers supported by Orbitoa.
public enum SubscriptionTier: String, CaseIterable, Codable, Sendable {
    case free
    case proMonthly
    case proAnnual
    case proLifetime

    public var isPro: Bool {
        self != .free
    }

    public var displayName: String {
        switch self {
        case .free:
            return "Free"
        case .proMonthly:
            return "Pro Monthly"
        case .proAnnual:
            return "Pro Annual"
        case .proLifetime:
            return "Pro Lifetime"
        }
    }
}
