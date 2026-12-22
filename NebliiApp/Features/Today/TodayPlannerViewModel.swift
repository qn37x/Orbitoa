import Foundation
import Observation
#if canImport(os)
import os
#endif
import SwiftData

private enum TodayPlannerLog {
    #if canImport(os)
    private static let logger = Logger(subsystem: "com.neblii.app", category: "TodayPlannerViewModel")
    #endif
    static func error(_ message: String) {
        #if canImport(os)
        logger.error("\(message)")
        #endif
    }
}

/// Grouped section container rendered in the Today visual planner.
public struct TodaySectionGroup: Identifiable {
    public let section: TimeOfDaySection
    public let tasks: [NebliiTask]

    public var id: TimeOfDaySection { section }

    public init(section: TimeOfDaySection, tasks: [NebliiTask]) {
        self.section = section
        self.tasks = tasks
    }
}

/// Observable state and business actions for the Today visual planner.
@Observable
@MainActor
public final class TodayPlannerViewModel {
    private static let orderedSections: [TimeOfDaySection] = TimeOfDaySection.allCases.sorted {
        $0.sortOrder < $1.sortOrder
    }

    private static let dayTitleFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEEE"
        return formatter
    }()

    private static let monthYearFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMMM yyyy"
        return formatter
    }()

    private static let shortMonthYearFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM yyyy"
        return formatter
    }()

    public var selectedDate: Date
    public var sortOption: TaskSortOption
    public var groupingMode: TodayGroupingMode
    public var collapsedSections: Set<TimeOfDaySection>
    public var showCompleted: Bool
    public var calendar: Calendar
    public var statusMessage: String?

    public init(
        selectedDate: Date = Date(),
        sortOption: TaskSortOption = .chronological,
        groupingMode: TodayGroupingMode = .list,
        collapsedSections: Set<TimeOfDaySection> = [],
        showCompleted: Bool = true,
        calendar: Calendar = .current
    ) {
        self.selectedDate = calendar.startOfDay(for: selectedDate)
        self.sortOption = sortOption
        self.groupingMode = groupingMode
        self.collapsedSections = collapsedSections
        self.showCompleted = showCompleted
        self.calendar = calendar
    }

    public var selectedDayTitle: String {
        let formatter = Self.dayTitleFormatter
        configureFormatter(formatter)
        return formatter.string(from: selectedDate)
    }

    public var selectedMonthYearTitle: String {
        let formatter = Self.monthYearFormatter
        configureFormatter(formatter)
        return formatter.string(from: selectedDate).uppercased()
    }

    /// Abbreviated uppercase month-year title for the Calendar header button (e.g. `DEC 2026`).
    public var selectedShortMonthYearTitle: String {
        let formatter = Self.shortMonthYearFormatter
        configureFormatter(formatter)
        return formatter.string(from: selectedDate).uppercased()
    }

    /// Returns the 7 days of the week containing `selectedDate`.
    public func weekDays(today: Date = Date()) -> [TodayWeekDay] {
        TodayReshuffleEngine.weekDays(
            containing: selectedDate,
            today: today,
            calendar: calendar
        )
    }

    /// Selects a specific calendar day on the week strip.
    public func selectDate(_ date: Date) {
        selectedDate = calendar.startOfDay(for: date)
    }

    /// Advances the week strip backward by 7 days.
    public func goToPreviousWeek() {
        if let updated = calendar.date(byAdding: .day, value: -7, to: selectedDate) {
            selectedDate = calendar.startOfDay(for: updated)
        }
    }

    /// Advances the week strip forward by 7 days.
    public func goToNextWeek() {
        if let updated = calendar.date(byAdding: .day, value: 7, to: selectedDate) {
            selectedDate = calendar.startOfDay(for: updated)
        }
    }

    /// Jumps back to `today`.
    public func goToToday(today: Date = Date()) {
        selectedDate = calendar.startOfDay(for: today)
    }

    /// Returns whether a section is currently expanded.
    public func isSectionExpanded(_ section: TimeOfDaySection) -> Bool {
        !collapsedSections.contains(section)
    }

    /// Toggles collapsed state for a time-of-day section.
    public func toggleSection(_ section: TimeOfDaySection) {
        if collapsedSections.contains(section) {
            collapsedSections.remove(section)
        } else {
            collapsedSections.insert(section)
        }
    }

    /// Filters, sorts, and groups tasks into ordered non-empty `TodaySectionGroup`s in a single O(N) pass.
    public func groupedTasks(from tasks: [NebliiTask]) -> [TodaySectionGroup] {
        let buckets = bucketedTasks(from: tasks)
        var groups: [TodaySectionGroup] = []
        groups.reserveCapacity(buckets.count)
        for section in Self.orderedSections {
            guard let matching = buckets[section], !matching.isEmpty else {
                continue
            }
            let sorted = TodayReshuffleEngine.sortTasks(matching, by: sortOption)
            groups.append(TodaySectionGroup(section: section, tasks: sorted))
        }
        return groups
    }

    /// Returns ordered calendar sections (always including `ANYTIME`, plus all populated or timeline sections).
    public func calendarSections(from tasks: [NebliiTask]) -> [TodaySectionGroup] {
        let buckets = bucketedTasks(from: tasks)
        return Self.orderedSections.map { section in
            let matching = buckets[section] ?? []
            let sorted = TodayReshuffleEngine.sortTasks(matching, by: sortOption)
            return TodaySectionGroup(section: section, tasks: sorted)
        }
    }

    /// Toggles task completion and persists the updated state.
    public func toggleCompletion(for task: NebliiTask, in context: ModelContext) {
        task.toggleCompleted()
        _ = saveContext(context, operation: "toggleCompletion")
    }

    /// Reorders tasks vertically within `group` via drag-and-drop and persists updated `sortOrder`.
    @discardableResult
    public func reorderTasks(
        in group: TodaySectionGroup,
        fromOffsets source: IndexSet,
        toOffset destination: Int,
        allTasks: [NebliiTask],
        in context: ModelContext
    ) -> Bool {
        var reordered = group.tasks
        guard !reordered.isEmpty else { return false }
        let originalIDs = reordered.map(\.id)
        reordered.move(fromOffsets: source, toOffset: destination)
        guard reordered.map(\.id) != originalIDs else { return false }

        let groupIDSet = Set(originalIDs)
        var orderedAll = allTasks.sorted {
            if $0.sortOrder != $1.sortOrder { return $0.sortOrder < $1.sortOrder }
            return $0.createdAt < $1.createdAt
        }
        var replacementIndex = 0
        for index in orderedAll.indices where groupIDSet.contains(orderedAll[index].id) {
            if replacementIndex < reordered.count {
                orderedAll[index] = reordered[replacementIndex]
                replacementIndex += 1
            }
        }
        for (index, task) in orderedAll.enumerated() {
            task.sortOrder = index
        }
        sortOption = .manual
        return saveContext(context, operation: "reorderTasks")
    }

    /// Moves a task to another `TimeOfDaySection`, assigning or clearing schedule timestamps as needed.
    public func moveTask(
        _ task: NebliiTask,
        toSection section: TimeOfDaySection,
        in context: ModelContext
    ) {
        if section == .anytime {
            task.reschedule(to: nil, startTime: nil, section: .anytime)
            _ = saveContext(context, operation: "moveTask")
            return
        }

        let dayStart = calendar.startOfDay(for: task.scheduledDate ?? selectedDate)
        let updatedStartTime = resolvedStartTime(for: task, in: section, on: dayStart)
        task.reschedule(to: dayStart, startTime: updatedStartTime, section: section)
        _ = saveContext(context, operation: "moveTask")
    }

    /// Schedules a task onto `date` and optional `startTime`, deriving the matching section.
    public func scheduleTask(
        _ task: NebliiTask,
        on date: Date,
        startTime: Date?,
        in context: ModelContext
    ) {
        let dayStart = calendar.startOfDay(for: date)
        if let startTime {
            let hour = calendar.component(.hour, from: startTime)
            let minute = calendar.component(.minute, from: startTime)
            let combinedStart = calendar.date(
                bySettingHour: hour,
                minute: minute,
                second: 0,
                of: dayStart
            ) ?? startTime
            let section = TimeOfDaySection.section(forHour: hour)
            task.reschedule(to: dayStart, startTime: combinedStart, section: section)
        } else {
            let fallbackSection: TimeOfDaySection = task.section == .anytime ? .anytime : task.section
            task.reschedule(to: dayStart, startTime: nil, section: fallbackSection)
        }
        _ = saveContext(context, operation: "scheduleTask")
    }

    /// Moves a task to the following calendar day while preserving its time of day if set.
    public func moveToTomorrow(_ task: NebliiTask, in context: ModelContext) {
        let baseDay = calendar.startOfDay(for: task.scheduledDate ?? selectedDate)
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: baseDay) ?? baseDay
        scheduleTask(task, on: tomorrow, startTime: task.startTime, in: context)
    }

    /// Bulk-moves selected tasks to `date` and optional `section`, updating `statusMessage`.
    @discardableResult
    public func moveTasks(
        _ tasks: [NebliiTask],
        toDate date: Date,
        section: TimeOfDaySection? = nil,
        in context: ModelContext
    ) -> Int {
        guard !tasks.isEmpty else { return 0 }
        let dayStart = calendar.startOfDay(for: date)
        for task in tasks {
            let targetSection = section ?? task.section
            if let existingStart = task.startTime, targetSection != .anytime {
                let hour = calendar.component(.hour, from: existingStart)
                let minute = calendar.component(.minute, from: existingStart)
                let shiftedStart = calendar.date(
                    bySettingHour: hour,
                    minute: minute,
                    second: 0,
                    of: dayStart
                ) ?? existingStart
                task.reschedule(to: dayStart, startTime: shiftedStart, section: targetSection)
            } else {
                task.reschedule(to: dayStart, startTime: nil, section: targetSection)
            }
        }
        if saveContext(context, operation: "moveTasks") {
            let noun = tasks.count == 1 ? "task" : "tasks"
            statusMessage = "Moved \(tasks.count) \(noun)"
        }
        return tasks.count
    }

    /// Re-packs incomplete scheduled tasks from `anchor` forward and returns the count updated.
    @discardableResult
    public func reshuffleRemaining(
        tasks: [NebliiTask],
        from anchor: Date = Date(),
        in context: ModelContext
    ) -> Int {
        let slots = TodayReshuffleEngine.computeReshuffleSlots(
            for: tasks,
            startingAt: anchor,
            calendar: calendar
        )
        let taskByID = Dictionary(
            tasks.map { ($0.id, $0) },
            uniquingKeysWith: { first, _ in first }
        )

        for slot in slots {
            guard let task = taskByID[slot.taskID] else {
                continue
            }
            let dayStart = calendar.startOfDay(for: slot.newStartTime)
            task.reschedule(to: dayStart, startTime: slot.newStartTime, section: slot.newSection)
        }

        if !slots.isEmpty {
            if saveContext(context, operation: "reshuffleRemaining") {
                statusMessage = "Reshuffled \(slots.count) task\(slots.count == 1 ? "" : "s")"
            }
        } else {
            statusMessage = "No remaining timed tasks to reshuffle"
        }
        return slots.count
    }

    /// Writes the active day's task snapshots to shared App Group defaults for widgets.
    public func syncWidgetSnapshots(
        from tasks: [NebliiTask],
        defaults: NebliiSharedDefaults = NebliiSharedDefaults()
    ) {
        let filtered = TodayReshuffleEngine.filterTasks(
            tasks,
            forDay: selectedDate,
            includeAnytime: true,
            calendar: calendar
        )
        let sorted = TodayReshuffleEngine.sortTasks(filtered, by: .chronological)
        defaults.saveWidgetTasks(sorted.map { WidgetTaskSnapshot(task: $0) })
    }

    private func bucketedTasks(from tasks: [NebliiTask]) -> [TimeOfDaySection: [NebliiTask]] {
        let dayTasks = TodayReshuffleEngine.filterTasks(
            tasks,
            forDay: selectedDate,
            includeAnytime: true,
            calendar: calendar
        )
        var buckets: [TimeOfDaySection: [NebliiTask]] = [:]
        buckets.reserveCapacity(Self.orderedSections.count)

        for task in dayTasks {
            if !showCompleted && task.isCompleted {
                continue
            }
            buckets[task.section, default: []].append(task)
        }
        return buckets
    }

    private func configureFormatter(_ formatter: DateFormatter) {
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = calendar.locale ?? Locale(identifier: "en_US_POSIX")
    }

    private func resolvedStartTime(
        for task: NebliiTask,
        in section: TimeOfDaySection,
        on dayStart: Date
    ) -> Date? {
        if let existing = task.startTime {
            let existingHour = calendar.component(.hour, from: existing)
            if TimeOfDaySection.section(forHour: existingHour) == section {
                let minute = calendar.component(.minute, from: existing)
                return calendar.date(bySettingHour: existingHour, minute: minute, second: 0, of: dayStart)
            }
        }
        guard let defaultHour = section.defaultStartHour else {
            return nil
        }
        return calendar.date(bySettingHour: defaultHour, minute: 0, second: 0, of: dayStart)
    }

    @discardableResult
    private func saveContext(_ context: ModelContext, operation: String) -> Bool {
        do {
            try context.save()
            return true
        } catch {
            TodayPlannerLog.error("SwiftData save failed during \(operation): \(error.localizedDescription)")
            statusMessage = "Couldn't save changes: \(error.localizedDescription)"
            return false
        }
    }
}
