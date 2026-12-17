#if canImport(ActivityKit)
import ActivityKit
#endif
import Foundation

/// Pure formatting and progress utilities shared between the main app and Live Activity views.
public enum OrbitoaFocusActivityFormatter: Sendable {
    /// Returns completion progress clamped within `0.0...1.0`.
    public static func clampedProgress(remainingSeconds: Int, totalSeconds: Int) -> Double {
        guard totalSeconds > 0 else {
            return 0.0
        }
        let clampedRemaining = min(max(remainingSeconds, 0), totalSeconds)
        let elapsed = totalSeconds - clampedRemaining
        let raw = Double(elapsed) / Double(totalSeconds)
        return min(max(raw, 0.0), 1.0)
    }

    /// Formats a second count into `"MM:SS"` (or `"H:MM:SS"` when an hour or longer).
    public static func formattedRemaining(seconds: Int) -> String {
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

    /// Computes the projected countdown end date while actively running.
    public static func targetEndDate(
        remainingSeconds: Int,
        isRunning: Bool,
        from referenceDate: Date = Date()
    ) -> Date? {
        guard isRunning, remainingSeconds > 0 else {
            return nil
        }
        return referenceDate.addingTimeInterval(TimeInterval(remainingSeconds))
    }

    private static func twoDigits(_ value: Int) -> String {
        value < 10 ? "0\(value)" : "\(value)"
    }
}

/// Shared ActivityKit attributes payload compiled into both `OrbitoaApp` and `OrbitoaWidgets`.
public struct OrbitoaFocusActivityAttributes: Sendable {
    /// Dynamic countdown state updated during an active focus session.
    public struct ContentState: Codable, Hashable, Sendable {
        public let remainingSeconds: Int
        public let totalSeconds: Int
        public let isRunning: Bool
        public let soundscapeName: String
        public let progressFraction: Double
        public let formattedRemaining: String
        public let targetEndDate: Date?

        public init(
            remainingSeconds: Int,
            totalSeconds: Int,
            isRunning: Bool,
            soundscapeName: String,
            progressFraction: Double,
            formattedRemaining: String,
            targetEndDate: Date?
        ) {
            let clampedTotal = max(1, totalSeconds)
            let clampedRemaining = max(0, remainingSeconds)
            self.remainingSeconds = clampedRemaining
            self.totalSeconds = clampedTotal
            self.isRunning = isRunning
            self.soundscapeName = soundscapeName
            self.progressFraction = min(max(progressFraction, 0.0), 1.0)
            self.formattedRemaining = formattedRemaining
            self.targetEndDate = targetEndDate
        }

        /// Builds a normalized `ContentState` using `OrbitoaFocusActivityFormatter`.
        public static func from(
            remainingSeconds: Int,
            totalSeconds: Int,
            isRunning: Bool,
            soundscapeName: String,
            referenceDate: Date = Date()
        ) -> ContentState {
            let clampedTotal = max(1, totalSeconds)
            let clampedRemaining = max(0, remainingSeconds)
            let progress = OrbitoaFocusActivityFormatter.clampedProgress(
                remainingSeconds: clampedRemaining,
                totalSeconds: clampedTotal
            )
            let formatted = OrbitoaFocusActivityFormatter.formattedRemaining(seconds: clampedRemaining)
            let endDate = OrbitoaFocusActivityFormatter.targetEndDate(
                remainingSeconds: clampedRemaining,
                isRunning: isRunning,
                from: referenceDate
            )
            return ContentState(
                remainingSeconds: clampedRemaining,
                totalSeconds: clampedTotal,
                isRunning: isRunning,
                soundscapeName: soundscapeName,
                progressFraction: progress,
                formattedRemaining: formatted,
                targetEndDate: endDate
            )
        }
    }

    public let taskID: UUID?
    public let taskTitle: String
    public let taskEmoji: String
    public let badgeColorHex: String

    public init(
        taskID: UUID? = nil,
        taskTitle: String,
        taskEmoji: String = "🎯",
        badgeColorHex: String = "#E8E2FF"
    ) {
        self.taskID = taskID
        self.taskTitle = taskTitle
        self.taskEmoji = taskEmoji
        self.badgeColorHex = badgeColorHex
    }
}

#if canImport(ActivityKit)
extension OrbitoaFocusActivityAttributes: ActivityAttributes {}
#endif
