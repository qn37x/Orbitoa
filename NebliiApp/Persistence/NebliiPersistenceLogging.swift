import Foundation
#if canImport(os)
import os
#endif
import SwiftData

/// Shared structured logger consolidating per-feature `os.Logger` boilerplate across Neblii.
public enum NebliiLog {
    private static let subsystem = "com.neblii.app"

    public static func error(category: String, _ message: String) {
        #if canImport(os)
        Logger(subsystem: subsystem, category: category).error("\(message, privacy: .public)")
        #endif
    }

    public static func warning(category: String, _ message: String) {
        #if canImport(os)
        Logger(subsystem: subsystem, category: category).warning("\(message, privacy: .public)")
        #endif
    }
}

/// Structured logger for SwiftData persistence failures across features and stores.
public enum NebliiPersistenceLog {
    public static func error(_ message: String) {
        NebliiLog.error(category: "Persistence", message)
    }
}

public extension ModelContext {
    /// Saves pending SwiftData changes and logs any error via `NebliiPersistenceLog` instead of failing silently.
    @discardableResult
    func nebliiSave(operation: String) -> Bool {
        do {
            try save()
            return true
        } catch {
            NebliiPersistenceLog.error(
                "SwiftData save failed during \(operation): \(error.localizedDescription)"
            )
            return false
        }
    }
}

public extension NebliiSharedDefaults {
    /// Filters and sorts tasks for the given day and writes widget snapshots to shared defaults.
    func syncWidgetSnapshots(
        from tasks: [NebliiTask],
        forDay day: Date,
        calendar: Calendar = .current
    ) {
        let filtered = TodayReshuffleEngine.filterTasks(
            tasks,
            forDay: day,
            includeAnytime: true,
            calendar: calendar
        )
        let sorted = TodayReshuffleEngine.sortTasks(filtered, by: .chronological)
        saveWidgetTasks(sorted.map { WidgetTaskSnapshot(task: $0) })
    }

    /// Fetches tasks from SwiftData for the given day and writes widget snapshots to shared defaults.
    func syncWidgetSnapshots(
        in context: ModelContext,
        forDay day: Date,
        calendar: Calendar = .current
    ) {
        let allTasks = (try? context.fetch(FetchDescriptor<NebliiTask>())) ?? []
        syncWidgetSnapshots(from: allTasks, forDay: day, calendar: calendar)
    }
}
