#if canImport(AppIntents)
import AppIntents
#endif
import Foundation
#if canImport(WidgetKit)
import WidgetKit
#endif

/// Result returned by `YolloaWidgetIntentEngine.completeNextTask(in:)`.
public struct YolloaCompleteTaskResult: Equatable, Sendable {
    public let completedTask: WidgetTaskSnapshot?
    public let remainingIncompleteCount: Int
    public let totalCount: Int
    public let dialogMessage: String

    public init(
        completedTask: WidgetTaskSnapshot?,
        remainingIncompleteCount: Int,
        totalCount: Int,
        dialogMessage: String
    ) {
        self.completedTask = completedTask
        self.remainingIncompleteCount = max(0, remainingIncompleteCount)
        self.totalCount = max(0, totalCount)
        self.dialogMessage = dialogMessage
    }
}

/// Deterministic App Group mutation engine backing Siri, Shortcuts, and interactive widgets.
public enum YolloaWidgetIntentEngine: Sendable {
    public static let minFocusMinutes = 1
    public static let maxFocusMinutes = 180

    /// Marks the first incomplete task snapshot as completed and persists the updated list.
    @discardableResult
    public static func completeNextTask(
        in defaults: YolloaSharedDefaults = YolloaSharedDefaults()
    ) -> YolloaCompleteTaskResult {
        var tasks = defaults.loadWidgetTasks()
        guard let index = tasks.firstIndex(where: { !$0.isCompleted }) else {
            let message = tasks.isEmpty
                ? "No tasks queued yet. Add one in Yolloa."
                : "All tasks are already completed."
            return YolloaCompleteTaskResult(
                completedTask: nil,
                remainingIncompleteCount: 0,
                totalCount: tasks.count,
                dialogMessage: message
            )
        }

        let source = tasks[index]
        let updated = WidgetTaskSnapshot(
            id: source.id,
            title: source.title,
            emoji: source.emoji,
            badgeColorHex: source.badgeColorHex,
            section: source.section,
            startTime: source.startTime,
            durationMinutes: source.durationMinutes,
            isCompleted: true
        )
        tasks[index] = updated
        defaults.saveWidgetTasks(tasks)

        let remaining = tasks.filter { !$0.isCompleted }.count
        let summary = remaining == 0
            ? "Completed \(updated.emoji) \(updated.title). All done for now!"
            : "Completed \(updated.emoji) \(updated.title). \(remaining) remaining."
        return YolloaCompleteTaskResult(
            completedTask: updated,
            remainingIncompleteCount: remaining,
            totalCount: tasks.count,
            dialogMessage: summary
        )
    }

    /// Toggles the completion flag for a specific task identifier in App Group defaults.
    @discardableResult
    public static func toggleTask(
        id: UUID,
        in defaults: YolloaSharedDefaults = YolloaSharedDefaults()
    ) -> WidgetTaskSnapshot? {
        var tasks = defaults.loadWidgetTasks()
        guard let index = tasks.firstIndex(where: { $0.id == id }) else {
            return nil
        }
        let source = tasks[index]
        let updated = WidgetTaskSnapshot(
            id: source.id,
            title: source.title,
            emoji: source.emoji,
            badgeColorHex: source.badgeColorHex,
            section: source.section,
            startTime: source.startTime,
            durationMinutes: source.durationMinutes,
            isCompleted: !source.isCompleted
        )
        tasks[index] = updated
        defaults.saveWidgetTasks(tasks)
        return updated
    }

    /// Starts and persists a clamped quick focus session snapshot in App Group defaults.
    @discardableResult
    public static func startQuickFocus(
        minutes: Int,
        title: String = "Quick Focus",
        soundscape: SoundscapeKind = .lofiBeats,
        in defaults: YolloaSharedDefaults = YolloaSharedDefaults(),
        referenceDate: Date = Date()
    ) -> FocusActivitySnapshot {
        let clampedMinutes = min(max(minutes, minFocusMinutes), maxFocusMinutes)
        let totalSeconds = clampedMinutes * 60
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedTitle = trimmedTitle.isEmpty ? "Quick Focus" : trimmedTitle

        let snapshot = FocusActivitySnapshot(
            taskID: nil,
            taskTitle: resolvedTitle,
            taskEmoji: "🎯",
            totalSeconds: totalSeconds,
            remainingSeconds: totalSeconds,
            isRunning: true,
            soundscape: soundscape,
            updatedAt: referenceDate
        )
        defaults.saveFocusSnapshot(snapshot)
        return snapshot
    }
}

#if canImport(AppIntents)
/// AppIntent that checks off the next incomplete task from Siri, Spotlight, or Shortcuts.
public struct YolloaCompleteNextTaskIntent: AppIntent {
    public static let title: LocalizedStringResource = "Complete Next Task"
    public static let description = IntentDescription(
        "Marks your next incomplete Yolloa task as complete."
    )
    public static let openAppWhenRun: Bool = false

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult & ProvidesDialog {
        let result = YolloaWidgetIntentEngine.completeNextTask()
        #if canImport(WidgetKit)
        WidgetCenter.shared.reloadAllTimelines()
        #endif
        return .result(dialog: IntentDialog(stringLiteral: result.dialogMessage))
    }
}

/// AppIntent that starts a parameterized quick focus timer session.
public struct YolloaStartQuickFocusIntent: AppIntent {
    public static let title: LocalizedStringResource = "Start Quick Focus"
    public static let description = IntentDescription(
        "Starts a calm Yolloa focus session for the chosen number of minutes."
    )
    public static let openAppWhenRun: Bool = false

    @Parameter(title: "Minutes", default: 25)
    public var minutes: Int

    @Parameter(title: "Focus Title", default: "Quick Focus")
    public var focusTitle: String

    public init() {}

    public init(minutes: Int, focusTitle: String = "Quick Focus") {
        self.minutes = minutes
        self.focusTitle = focusTitle
    }

    @MainActor
    public func perform() async throws -> some IntentResult & ProvidesDialog {
        let snapshot = YolloaWidgetIntentEngine.startQuickFocus(
            minutes: minutes,
            title: focusTitle
        )
        #if canImport(WidgetKit)
        WidgetCenter.shared.reloadAllTimelines()
        #endif
        let sessionMinutes = snapshot.totalSeconds / 60
        let message = "Started \(sessionMinutes)-minute \(snapshot.taskTitle) session."
        return .result(dialog: IntentDialog(stringLiteral: message))
    }
}

/// AppIntent that opens the Today timeline directly in Yolloa.
public struct YolloaOpenTodayIntent: AppIntent {
    public static let title: LocalizedStringResource = "Open Today Timeline"
    public static let description = IntentDescription(
        "Opens your visual Today timeline in Yolloa."
    )
    public static let openAppWhenRun: Bool = true

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult {
        .result()
    }
}

/// Exposes Yolloa's core Siri and Spotlight App Shortcuts.
public struct YolloaAppShortcuts: AppShortcutsProvider {
    public static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: YolloaCompleteNextTaskIntent(),
            phrases: [
                "Complete next task in \(.applicationName)",
                "Finish next task in \(.applicationName)"
            ],
            shortTitle: "Complete Next Task",
            systemImageName: "checkmark.circle"
        )
        AppShortcut(
            intent: YolloaStartQuickFocusIntent(),
            phrases: [
                "Start focus in \(.applicationName)",
                "Start quick focus with \(.applicationName)"
            ],
            shortTitle: "Start Focus",
            systemImageName: "timer"
        )
        AppShortcut(
            intent: YolloaOpenTodayIntent(),
            phrases: [
                "Open today in \(.applicationName)",
                "Show my timeline in \(.applicationName)"
            ],
            shortTitle: "Open Today",
            systemImageName: "calendar"
        )
    }
}
#endif
