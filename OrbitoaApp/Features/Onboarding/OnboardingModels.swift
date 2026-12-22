import Foundation
import UserNotifications

/// Ordered steps in Orbitoa's guided editorial onboarding experience.
public enum OnboardingStep: Int, CaseIterable, Codable, Sendable, Identifiable {
    case welcome = 0
    case planningStyle = 1
    case routinePicker = 2
    case notifications = 3
    case streakUnlock = 4
    case localName = 5

    public var id: Int { rawValue }

    /// Zero-based position in the onboarding sequence.
    public var stepIndex: Int { rawValue }

    /// Normalized `0...1` progress across the onboarding flow.
    public var progressFraction: Double {
        let total = max(1, Self.allCases.count)
        return Double(rawValue + 1) / Double(total)
    }

    /// Editorial serif headline shown on the step.
    public var headline: String {
        switch self {
        case .welcome:
            return "Planning that works with your brain"
        case .planningStyle:
            return "How do you like to plan your day?"
        case .routinePicker:
            return "Pick a few daily anchors"
        case .notifications:
            return "Never miss a task! Turn on notifications"
        case .streakUnlock:
            return "Routines sorted! Let's have some fun for a bit."
        case .localName:
            return "What should Orbitoa call you?"
        }
    }

    /// Supporting editorial subtitle beneath the headline.
    public var subtitle: String {
        switch self {
        case .welcome:
            return "Visual timelines, calm focus timers, and flexible lists designed without pressure."
        case .planningStyle:
            return "Choose the rhythm that feels easiest today. You can adjust this anytime in settings."
        case .routinePicker:
            return "Choose at least one to begin"
        case .notifications:
            return "Gentle nudges before transitions help you shift gears calmly."
        case .streakUnlock:
            return "Slide below to light your first spark and begin your gentle streak."
        case .localName:
            return "Optional and stored only on this device—used solely so Orbitoa knows how to address you."
        }
    }

    /// Label for the primary capsule CTA button.
    public var primaryActionTitle: String {
        switch self {
        case .welcome:
            return "Let's personalize"
        case .planningStyle, .routinePicker, .streakUnlock:
            return "Continue"
        case .notifications:
            return "Turn on notifications"
        case .localName:
            return "Start planning"
        }
    }

    /// Next step in sequence, or `nil` on the final step.
    public var next: OnboardingStep? {
        OnboardingStep(rawValue: rawValue + 1)
    }

    /// Previous step in sequence, or `nil` on the first step.
    public var previous: OnboardingStep? {
        OnboardingStep(rawValue: rawValue - 1)
    }

    /// Whether the top-right SKIP action is shown on this step.
    public var allowsSkip: Bool {
        self != .localName
    }
}

/// Selectable daytime routine chip displayed during onboarding personalization.
public struct OnboardingRoutineChip: Identifiable, Hashable, Codable, Sendable {
    public let id: String
    public let title: String
    public let emoji: String
    public let section: TimeOfDaySection
    public let durationMinutes: Int
    public let badgeColor: OrbitoaBadgeColor
    public let isRecommended: Bool

    public init(
        id: String,
        title: String,
        emoji: String,
        section: TimeOfDaySection,
        durationMinutes: Int,
        badgeColor: OrbitoaBadgeColor = .lavender,
        isRecommended: Bool = false
    ) {
        self.id = id
        self.title = title
        self.emoji = emoji
        self.section = section
        self.durationMinutes = max(1, durationMinutes)
        self.badgeColor = badgeColor
        self.isRecommended = isRecommended
    }

    /// Curated daytime routine chips inspired by Orbitoa's onboarding personalization.
    public static let defaultCatalog: [OnboardingRoutineChip] = [
        OnboardingRoutineChip(
            id: "morning-hydrate",
            title: "Drink water",
            emoji: "💧",
            section: .morning,
            durationMinutes: 5,
            badgeColor: .sky,
            isRecommended: true
        ),
        OnboardingRoutineChip(
            id: "morning-stretch",
            title: "Morning stretch",
            emoji: "☀️",
            section: .morning,
            durationMinutes: 15,
            badgeColor: .peach,
            isRecommended: true
        ),
        OnboardingRoutineChip(
            id: "morning-top-three",
            title: "Pick top 3 tasks",
            emoji: "📝",
            section: .morning,
            durationMinutes: 10,
            badgeColor: .butter,
            isRecommended: false
        ),
        OnboardingRoutineChip(
            id: "day-deep-focus",
            title: "Deep focus block",
            emoji: "🧠",
            section: .day,
            durationMinutes: 45,
            badgeColor: .lavender,
            isRecommended: true
        ),
        OnboardingRoutineChip(
            id: "day-lunch-break",
            title: "Lunch break",
            emoji: "🥗",
            section: .day,
            durationMinutes: 30,
            badgeColor: .sage,
            isRecommended: true
        ),
        OnboardingRoutineChip(
            id: "day-fresh-air",
            title: "Fresh air walk",
            emoji: "🌿",
            section: .day,
            durationMinutes: 20,
            badgeColor: .mint,
            isRecommended: false
        ),
        OnboardingRoutineChip(
            id: "evening-tidy",
            title: "Evening tidy",
            emoji: "🧺",
            section: .evening,
            durationMinutes: 15,
            badgeColor: .cream,
            isRecommended: false
        ),
        OnboardingRoutineChip(
            id: "evening-wind-down",
            title: "Screen-free unwind",
            emoji: "🌙",
            section: .evening,
            durationMinutes: 25,
            badgeColor: .blush,
            isRecommended: true
        )
    ]
}

/// Authorization states exposed to onboarding UI and tests.
public enum OnboardingNotificationStatus: String, Sendable, Equatable {
    case notDetermined
    case authorized
    case denied
}

/// Typed error for testable notification authorization failures.
public enum OnboardingNotificationError: Error, Equatable, Sendable {
    case systemUnavailable
}

/// Injectable notification permission boundary wrapping `UserNotifications`.
public protocol OnboardingNotificationClient: Sendable {
    func currentAuthorizationStatus() async -> OnboardingNotificationStatus
    func requestAuthorization() async throws -> Bool
}

/// Production `OnboardingNotificationClient` backed by `UNUserNotificationCenter`.
public struct LiveOnboardingNotificationClient: OnboardingNotificationClient {
    public init() {}

    public func currentAuthorizationStatus() async -> OnboardingNotificationStatus {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return .authorized
        case .denied:
            return .denied
        case .notDetermined:
            return .notDetermined
        @unknown default:
            return .notDetermined
        }
    }

    public func requestAuthorization() async throws -> Bool {
        try await UNUserNotificationCenter.current().requestAuthorization(
            options: [.alert, .sound, .badge]
        )
    }
}

/// Thread-safe mock `OnboardingNotificationClient` for deterministic XCTest execution.
public final class MockOnboardingNotificationClient: OnboardingNotificationClient, @unchecked Sendable {
    private let lock = NSLock()
    private var status: OnboardingNotificationStatus
    private let shouldGrant: Bool
    private let errorToThrow: Error?
    private var calls: Int = 0

    public var requestCallCount: Int {
        lock.withLock { calls }
    }

    public init(
        initialStatus: OnboardingNotificationStatus = .notDetermined,
        shouldGrant: Bool = true,
        errorToThrow: Error? = nil
    ) {
        self.status = initialStatus
        self.shouldGrant = shouldGrant
        self.errorToThrow = errorToThrow
    }

    public func currentAuthorizationStatus() async -> OnboardingNotificationStatus {
        lock.withLock { status }
    }

    public func requestAuthorization() async throws -> Bool {
        let error = lock.withLock { () -> Error? in
            calls += 1
            return errorToThrow
        }
        if let error {
            throw error
        }
        let granted = shouldGrant
        lock.withLock {
            status = granted ? .authorized : .denied
        }
        return granted
    }
}
