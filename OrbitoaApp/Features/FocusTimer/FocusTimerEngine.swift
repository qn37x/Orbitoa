import Foundation

/// Lifecycle phase for a visual focus countdown session.
public enum FocusTimerPhase: String, Equatable, Sendable {
    case idle
    case running
    case paused
    case completed
}

/// Immutable snapshot of the active focus timer configuration and countdown progress.
public struct FocusTimerState: Equatable, Sendable {
    public var taskID: UUID?
    public var taskTitle: String
    public var taskEmoji: String
    public var badgeColor: OrbitoaBadgeColor
    public var totalSeconds: Int
    public var remainingSeconds: Int
    public var elapsedSeconds: Int
    public var phase: FocusTimerPhase
    public var soundscape: SoundscapeKind

    public init(
        taskID: UUID? = nil,
        taskTitle: String = "Deep focus",
        taskEmoji: String = "🎯",
        badgeColor: OrbitoaBadgeColor = .cream,
        totalSeconds: Int = 1_500,
        remainingSeconds: Int? = nil,
        elapsedSeconds: Int = 0,
        phase: FocusTimerPhase = .idle,
        soundscape: SoundscapeKind = .lofiBeats
    ) {
        let clampedTotal = max(1, totalSeconds)
        let targetRemaining = remainingSeconds ?? clampedTotal
        self.taskID = taskID
        self.taskTitle = taskTitle
        self.taskEmoji = taskEmoji
        self.badgeColor = badgeColor
        self.totalSeconds = clampedTotal
        self.remainingSeconds = min(max(0, targetRemaining), clampedTotal)
        self.elapsedSeconds = max(0, elapsedSeconds)
        self.phase = phase
        self.soundscape = soundscape
    }

    /// Completion fraction in `0...1`, advancing from `0` at start to `1` on completion.
    public var progress: Double {
        guard totalSeconds > 0 else {
            return 0.0
        }
        if phase == .completed {
            return 1.0
        }
        let completed = max(0, totalSeconds - remainingSeconds)
        let ratio = Double(completed) / Double(totalSeconds)
        return min(max(ratio, 0.0), 1.0)
    }

    /// Formatted remaining time string (`"MM:SS"` or `"H:MM:SS"`).
    public var formattedCountdown: String {
        FocusTimerEngine.formatCountdown(seconds: remainingSeconds)
    }

    /// Planned focus duration rounded to whole minutes (minimum 1).
    public var plannedMinutes: Int {
        max(1, Int((Double(totalSeconds) / 60.0).rounded()))
    }
}

/// Pure deterministic state-transition engine for focus timer sessions.
public enum FocusTimerEngine {
    public static let minTotalSeconds = 60
    public static let maxTotalSeconds = 10_800
    public static let quickPresetMinutes: [Int] = [15, 25, 45]

    /// Transitions an idle or paused timer with remaining time into `.running`.
    public static func start(_ state: FocusTimerState) -> FocusTimerState {
        guard state.phase == .idle || state.phase == .paused, state.remainingSeconds > 0 else {
            return state
        }
        var updated = state
        updated.phase = .running
        return updated
    }

    /// Transitions a `.running` timer into `.paused`.
    public static func pause(_ state: FocusTimerState) -> FocusTimerState {
        guard state.phase == .running else {
            return state
        }
        var updated = state
        updated.phase = .paused
        return updated
    }

    /// Advances a `.running` timer by `seconds`, transitioning to `.completed` when remaining hits `0`.
    public static func tick(_ state: FocusTimerState, seconds: Int = 1) -> FocusTimerState {
        guard state.phase == .running, seconds > 0 else {
            return state
        }
        guard state.remainingSeconds > 0 else {
            var finished = state
            finished.remainingSeconds = 0
            finished.phase = .completed
            return finished
        }
        let step = min(state.remainingSeconds, seconds)
        let nextRemaining = state.remainingSeconds - step
        var updated = state
        updated.remainingSeconds = nextRemaining
        updated.elapsedSeconds += step
        updated.phase = nextRemaining == 0 ? .completed : .running
        return updated
    }

    /// Adjusts remaining and total duration by `deltaMinutes`, clamped safely within `[60, 10800]` seconds.
    public static func adjustMinutes(_ state: FocusTimerState, deltaMinutes: Int) -> FocusTimerState {
        guard state.phase != .completed, deltaMinutes != 0 else {
            return state
        }
        if deltaMinutes < 0, state.remainingSeconds <= FocusTimerEngine.minTotalSeconds {
            return state
        }
        let rawRemaining = state.remainingSeconds + (deltaMinutes * 60)
        let clampedRemaining = min(maxTotalSeconds, max(minTotalSeconds, rawRemaining))
        let appliedDelta = clampedRemaining - state.remainingSeconds
        let rawTotal = max(clampedRemaining, state.totalSeconds + appliedDelta)
        let clampedTotal = min(maxTotalSeconds, max(minTotalSeconds, rawTotal))

        var updated = state
        updated.remainingSeconds = clampedRemaining
        updated.totalSeconds = clampedTotal
        return updated
    }

    /// Marks the session `.completed` immediately while preserving `elapsedSeconds` focused so far.
    public static func completeEarly(_ state: FocusTimerState) -> FocusTimerState {
        guard state.phase != .completed else {
            return state
        }
        var updated = state
        updated.remainingSeconds = 0
        updated.phase = .completed
        return updated
    }

    /// Restores remaining time to `totalSeconds`, clears elapsed time, and returns phase to `.idle`.
    public static func reset(_ state: FocusTimerState) -> FocusTimerState {
        var updated = state
        updated.remainingSeconds = state.totalSeconds
        updated.elapsedSeconds = 0
        updated.phase = .idle
        return updated
    }

    /// Formats a non-negative second count as `"MM:SS"` under an hour or `"H:MM:SS"` at or above 1 hour.
    public static func formatCountdown(seconds: Int) -> String {
        let clamped = max(0, seconds)
        if clamped >= 3_600 {
            let hours = clamped / 3_600
            let minutes = (clamped % 3_600) / 60
            let secs = clamped % 60
            return "\(hours):\(twoDigits(minutes)):\(twoDigits(secs))"
        }
        let minutes = clamped / 60
        let secs = clamped % 60
        return "\(twoDigits(minutes)):\(twoDigits(secs))"
    }

    /// Clamps a minute count into `[minTotalSeconds, maxTotalSeconds]` seconds.
    public static func clampedSeconds(forMinutes minutes: Int) -> Int {
        min(maxTotalSeconds, max(minTotalSeconds, minutes * 60))
    }

    private static func twoDigits(_ value: Int) -> String {
        value < 10 ? "0\(value)" : "\(value)"
    }
}
