import Foundation
#if canImport(os)
import os
#endif
import SwiftData

/// Structured logger for SwiftData persistence failures across features and stores.
public enum NebliiPersistenceLog {
    #if canImport(os)
    private static let logger = Logger(subsystem: "com.neblii.app", category: "Persistence")
    #endif

    public static func error(_ message: String) {
        #if canImport(os)
        logger.error("\(message, privacy: .public)")
        #endif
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
