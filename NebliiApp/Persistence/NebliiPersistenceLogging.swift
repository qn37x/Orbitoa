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
        let allTasks: [NebliiTask]
        do {
            allTasks = try context.fetch(FetchDescriptor<NebliiTask>())
        } catch {
            NebliiPersistenceLog.error("Widget snapshot fetch failed: \(error.localizedDescription)")
            allTasks = []
        }
        syncWidgetSnapshots(from: allTasks, forDay: day, calendar: calendar)
    }
}

/// Thread-safe handle cancelling its active `Task` on replacement or `deinit` to prevent zombie async work.
public final class NebliiTaskBox<Success: Sendable, Failure: Error>: @unchecked Sendable {
    private let lock = NSLock()
    private var task: Task<Success, Failure>?

    public init() {}

    public var current: Task<Success, Failure>? {
        get { lock.withLock { task } }
        set { replace(with: newValue) }
    }

    public func replace(with newTask: Task<Success, Failure>?) {
        lock.withLock {
            task?.cancel()
            task = newTask
        }
    }

    public func clear(ifCurrent finished: Task<Success, Failure>) {
        lock.withLock {
            if task == finished { task = nil }
        }
    }

    public func cancel() {
        replace(with: nil)
    }

    deinit {
        lock.withLock {
            task?.cancel()
            task = nil
        }
    }
}
