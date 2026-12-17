import Foundation

/// Curated neurodiversity-affirming learning categories in the Learn Hub.
public enum LearnTopicCategory: String, CaseIterable, Codable, Sendable, Identifiable {
    case timeBlocking
    case executiveFunction
    case focusHabits
    case emotionalCare

    public var id: String { rawValue }

    public var displayTitle: String {
        switch self {
        case .timeBlocking:
            return "Time Blocking"
        case .executiveFunction:
            return "Executive Function"
        case .focusHabits:
            return "Focus Habits"
        case .emotionalCare:
            return "Emotional Care"
        }
    }

    public var systemImage: String {
        switch self {
        case .timeBlocking:
            return "calendar.badge.clock"
        case .executiveFunction:
            return "brain.head.profile"
        case .focusHabits:
            return "headphones"
        case .emotionalCare:
            return "heart.text.square"
        }
    }

    public var badgeColor: OrbitoaBadgeColor {
        switch self {
        case .timeBlocking:
            return .lavender
        case .executiveFunction:
            return .sky
        case .focusHabits:
            return .mint
        case .emotionalCare:
            return .peach
        }
    }
}

/// Neuroinclusive micro-guide model displayed in the Learn Hub and detail reader.
public struct LearnLesson: Identifiable, Hashable, Sendable {
    public let id: UUID
    public let title: String
    public let subtitle: String
    public let emoji: String
    public let badgeColor: OrbitoaBadgeColor
    public let category: LearnTopicCategory
    public let readMinutes: Int
    public let takeaways: [String]
    public let bodyParagraphs: [String]

    public init(
        id: UUID,
        title: String,
        subtitle: String,
        emoji: String,
        badgeColor: OrbitoaBadgeColor,
        category: LearnTopicCategory,
        readMinutes: Int,
        takeaways: [String],
        bodyParagraphs: [String]
    ) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.emoji = emoji
        self.badgeColor = badgeColor
        self.category = category
        self.readMinutes = max(1, readMinutes)
        self.takeaways = takeaways
        self.bodyParagraphs = bodyParagraphs
    }
}

/// Deterministic serializer for read lesson IDs stored in `@AppStorage`.
public enum LearnReadProgressCodec {
    public static func decodeIDs(from raw: String) -> Set<UUID> {
        let parts = raw.split(separator: ",").map(String.init)
        return Set(parts.compactMap { UUID(uuidString: $0) })
    }

    public static func encodeIDs(_ ids: Set<UUID>) -> String {
        ids.map(\.uuidString).sorted().joined(separator: ",")
    }
}

/// Static catalog of 6 deterministic neuroinclusive micro-guides.
public enum LearnCatalog {
    public static let allLessons: [LearnLesson] = [
        LearnLesson(
            id: makeDeterministicID("11111111-1111-4111-8111-000000000001"),
            title: "Visual Time Blocking Without Rigidity",
            subtitle: "Shape your day with soft color blocks instead of stressful minute-by-minute clocks.",
            emoji: "⏳",
            badgeColor: .lavender,
            category: .timeBlocking,
            readMinutes: 3,
            takeaways: [
                "Visual blocks make invisible time concrete for time-blind brains.",
                "Leave breathing buffers between blocks so transitions feel calm.",
                "Moving a block later is adapting your plan, never failing."
            ],
            bodyParagraphs: [
                "Time blindness makes hours feel either far away or suddenly gone. Turning abstract times into "
                    + "pastel blocks helps your brain see the shape of your morning, day, and evening at a glance.",
                "Instead of packing blocks edge to edge, leave 10 to 15 minutes of cushion around big transitions. "
                    + "Buffer space gives your nervous system room to wrap up, sip water, and shift gears.",
                "When energy changes mid-day, slide blocks to Anytime or tomorrow without guilt. A good visual "
                    + "schedule serves your real energy rather than demanding perfection."
            ]
        ),
        LearnLesson(
            id: makeDeterministicID("11111111-1111-4111-8111-000000000002"),
            title: "Working With Executive Dysfunction",
            subtitle: "Lower the activation energy needed to cross the starting line.",
            emoji: "🧠",
            badgeColor: .sky,
            category: .executiveFunction,
            readMinutes: 4,
            takeaways: [
                "Stuckness is a friction problem, not a character flaw.",
                "Pair daunting starts with a warm sensory cue or 5-minute timer.",
                "Keep a low-pressure Anytime space for brain dumps."
            ],
            bodyParagraphs: [
                "Executive dysfunction often feels like pressing the gas pedal while the parking brake is still on. "
                    + "You care deeply about finishing, yet starting feels physically heavy.",
                "Lower the threshold by choosing the smallest possible opening move: open the document, lay out one "
                    + "tool, or set a gentle 5-minute visual timer with permission to stop afterward.",
                "Externalize everything floating in working memory into your Anytime list. Getting thoughts out of "
                    + "your head frees up precious focus for the single step right in front of you."
            ]
        ),
        LearnLesson(
            id: makeDeterministicID("11111111-1111-4111-8111-000000000003"),
            title: "Designing Gentle Anchor Routines",
            subtitle: "Build flexible morning and evening rituals that bend on low-energy days.",
            emoji: "🌅",
            badgeColor: .peach,
            category: .focusHabits,
            readMinutes: 3,
            takeaways: [
                "Anchor routines rely on predictable order, not rigid clock times.",
                "Create a three-step minimum version for tired days.",
                "Celebrate completed anchors gently with zero streak shame."
            ],
            bodyParagraphs: [
                "Rigid habits shatter the moment life runs late. Gentle anchor routines focus on a calm sequence of "
                    + "cues—hydrate, stretch, pick one intention—that you can run whenever your morning begins.",
                "Give each routine a cozy low-battery version with three tiny steps under 10 minutes. Keeping the "
                    + "rhythm alive gently protects momentum without burnout.",
                "Use visual checklists so your brain never has to remember what comes next while still waking up."
            ]
        ),
        LearnLesson(
            id: makeDeterministicID("11111111-1111-4111-8111-000000000004"),
            title: "Sensory-Friendly Focus Spaces",
            subtitle: "Tune audio, light, and visual timers to soothe an overstimulated mind.",
            emoji: "🎧",
            badgeColor: .mint,
            category: .focusHabits,
            readMinutes: 3,
            takeaways: [
                "Steady brown noise or rain softens jarring background distractions.",
                "A calm visual arc shows time passing without loud ticking.",
                "Reduce visual clutter to one active task at a time."
            ],
            bodyParagraphs: [
                "Neurodivergent focus thrives when sensory input feels intentional. Sudden notifications or room "
                    + "noise can pull attention away before deep flow even starts.",
                "Try pairing a focus session with brown noise, soft piano, or rain ambiance. Consistent sound creates "
                    + "a predictable acoustic blanket that helps your brain settle.",
                "Keep only the current task on screen while the visual ring counts down gently. Knowing you can "
                    + "check the arc at a glance removes clock-watching anxiety."
            ]
        ),
        LearnLesson(
            id: makeDeterministicID("11111111-1111-4111-8111-000000000005"),
            title: "Breaking Down Overwhelming Tasks",
            subtitle: "Turn vague mountains into concrete, bite-sized steps you can actually start.",
            emoji: "🧩",
            badgeColor: .butter,
            category: .executiveFunction,
            readMinutes: 4,
            takeaways: [
                "Vague verbs like 'organize' hide five separate decisions.",
                "Write subtasks as physical actions you can finish in 5 to 10 minutes.",
                "Checking off micro-steps supplies steady dopamine along the way."
            ],
            bodyParagraphs: [
                "Tasks feel paralyzing when they bundle planning, deciding, and doing into one label like 'Do taxes' "
                    + "or 'Clean kitchen'. Your brain stalls because it cannot picture the first movement.",
                "Split big tasks into concrete verbs: 'Find two folders', 'Clear sink counter', or 'Write three "
                    + "bullet points'. Specific physical actions bypass decision fatigue.",
                "Add subtasks directly inside your Orbitoa task card so every small win lights up your progress bar."
            ]
        ),
        LearnLesson(
            id: makeDeterministicID("11111111-1111-4111-8111-000000000006"),
            title: "Energy-Aware Rest & Mood Check-Ins",
            subtitle: "Use gentle 1-to-5 energy reflections to plan around your nervous system.",
            emoji: "🌿",
            badgeColor: .sage,
            category: .emotionalCare,
            readMinutes: 3,
            takeaways: [
                "Noticing fatigue early prevents crash-and-burn cycles.",
                "Match demanding work to 4-5 energy windows and light chores to 1-2.",
                "Rest scheduled intentionally is productive maintenance."
            ],
            bodyParagraphs: [
                "Productivity advice often treats every day as identical, ignoring sleep, sensory load, and mood. "
                    + "Checking in with a quick 1-to-5 energy score brings self-compassion back into planning.",
                "When your energy reads 1 or 2, swap heavy deep work for gentle admin, hydration, or a restorative "
                    + "break. Matching tasks to capacity builds sustainable consistency.",
                "Over a few weeks, mood reflections reveal patterns in what replenishes you—helping you design "
                    + "kinder days ahead."
            ]
        )
    ]

    /// Looks up a single lesson by its deterministic `UUID`.
    public static func lesson(for id: UUID) -> LearnLesson? {
        allLessons.first(where: { $0.id == id })
    }

    /// Returns all lessons when `category` is `nil`, or lessons matching the requested category.
    public static func lessons(in category: LearnTopicCategory?) -> [LearnLesson] {
        guard let category else {
            return allLessons
        }
        return allLessons.filter { $0.category == category }
    }

    private static func makeDeterministicID(_ uuidString: String) -> UUID {
        UUID(uuidString: uuidString) ?? UUID()
    }
}
