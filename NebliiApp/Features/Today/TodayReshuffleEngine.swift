import Foundation

/// Thread-safe cache for POSIX time-range `DateFormatter`s to avoid per-cell heap allocations.
private final class TimeRangeFormatterCache: @unchecked Sendable {
    static let shared = TimeRangeFormatterCache()

    private let lock = NSLock()
    private let formatter24Hour: DateFormatter
    private let formatter12Hour: DateFormatter

    private init() {
        let posix = Locale(identifier: "en_US_POSIX")
        let f24 = DateFormatter()
        f24.locale = posix
        f24.dateFormat = "HH:mm"
        self.formatter24Hour = f24

        let f12 = DateFormatter()
        f12.locale = posix
        f12.dateFormat = "h.mm a"
        self.formatter12Hour = f12
    }

    func formatRange(start: Date, end: Date, use24Hour: Bool) -> String {
        lock.withLock {
            let formatter = use24Hour ? formatter24Hour : formatter12Hour
            return "\(formatter.string(from: start)) → \(formatter.string(from: end))"
        }
    }
}

/// Represents a single day cell in the interactive 7-day Today week strip.
public struct TodayWeekDay: Identifiable, Hashable, Sendable {
    public let date: Date
    public let weekdayLetter: String
    public let dayNumber: Int
    public let isToday: Bool
    public let isSelected: Bool

    public var id: Date { date }

    public init(
        date: Date,
        weekdayLetter: String,
        dayNumber: Int,
        isToday: Bool,
        isSelected: Bool
    ) {
        self.date = date
        self.weekdayLetter = weekdayLetter
        self.dayNumber = dayNumber
        self.isToday = isToday
        self.isSelected = isSelected
    }
}

/// Output slot computed by `TodayReshuffleEngine` when repacking remaining tasks.
public struct TodayReshuffleSlot: Equatable, Sendable {
    public let taskID: UUID
    public let newStartTime: Date
    public let newSection: TimeOfDaySection
    public let movedToNextDay: Bool

    public init(
        taskID: UUID,
        newStartTime: Date,
        newSection: TimeOfDaySection,
        movedToNextDay: Bool
    ) {
        self.taskID = taskID
        self.newStartTime = newStartTime
        self.newSection = newSection
        self.movedToNextDay = movedToNextDay
    }
}

/// Pure scheduling, sorting, filtering, and time-formatting engine for the Today planner.
public enum TodayReshuffleEngine {
    /// Generates the 7 consecutive days for the calendar week containing `selectedDate`.
    public static func weekDays(
        containing selectedDate: Date,
        today: Date = Date(),
        calendar: Calendar = .current
    ) -> [TodayWeekDay] {
        let weekStart = calendar.dateInterval(of: .weekOfYear, for: selectedDate)?.start
            ?? calendar.startOfDay(for: selectedDate)
        let symbols = calendar.veryShortWeekdaySymbols

        return (0..<7).compactMap { offset in
            guard let dayDate = calendar.date(byAdding: .day, value: offset, to: weekStart) else {
                return nil
            }
            let weekdayIndex = calendar.component(.weekday, from: dayDate) - 1
            let letter = symbols.indices.contains(weekdayIndex) ? symbols[weekdayIndex] : ""
            let dayNumber = calendar.component(.day, from: dayDate)
            return TodayWeekDay(
                date: dayDate,
                weekdayLetter: letter,
                dayNumber: dayNumber,
                isToday: calendar.isDate(dayDate, inSameDayAs: today),
                isSelected: calendar.isDate(dayDate, inSameDayAs: selectedDate)
            )
        }
    }

    /// Sorts tasks according to the selected `TaskSortOption` with deterministic tie-breakers.
    public static func sortTasks(_ tasks: [NebliiTask], by option: TaskSortOption) -> [NebliiTask] {
        tasks.sorted { lhs, rhs in
            switch option {
            case .manual:
                if lhs.sortOrder != rhs.sortOrder {
                    return lhs.sortOrder < rhs.sortOrder
                }
                return compareChronological(lhs, rhs)
            case .chronological:
                return compareChronological(lhs, rhs)
            case .priority:
                if lhs.priority.sortOrder != rhs.priority.sortOrder {
                    return lhs.priority.sortOrder > rhs.priority.sortOrder
                }
                return compareChronological(lhs, rhs)
            case .duration:
                if lhs.durationMinutes != rhs.durationMinutes {
                    return lhs.durationMinutes < rhs.durationMinutes
                }
                return compareChronological(lhs, rhs)
            case .alphabetical:
                let order = lhs.title.localizedCaseInsensitiveCompare(rhs.title)
                if order != .orderedSame {
                    return order == .orderedAscending
                }
                return compareChronological(lhs, rhs)
            }
        }
    }

    /// Filters tasks belonging to `day`, optionally including unscheduled and dated Anytime items.
    public static func filterTasks(
        _ tasks: [NebliiTask],
        forDay day: Date,
        includeAnytime: Bool = true,
        calendar: Calendar = .current
    ) -> [NebliiTask] {
        tasks.filter { task in
            if let referenceDate = task.scheduledDate ?? task.startTime {
                guard calendar.isDate(referenceDate, inSameDayAs: day) else {
                    return false
                }
                if !includeAnytime && task.section == .anytime {
                    return false
                }
                return true
            }
            return includeAnytime && task.section == .anytime
        }
    }

    /// Packs incomplete scheduled tasks from `anchor` forward with buffer spacing and next-day rollover.
    public static func computeReshuffleSlots(
        for tasks: [NebliiTask],
        startingAt anchor: Date,
        bufferMinutes: Int = 5,
        dayEndHour: Int = 22,
        calendar: Calendar = .current
    ) -> [TodayReshuffleSlot] {
        let safeBuffer = max(0, bufferMinutes)
        let clampedEndHour = min(max(dayEndHour, 1), 24)
        let eligible = eligibleReshuffleTasks(from: tasks, on: anchor, calendar: calendar)
        guard !eligible.isEmpty else {
            return []
        }

        var currentDayStart = calendar.startOfDay(for: anchor)
        var currentDayEnd = dayBoundary(for: currentDayStart, endHour: clampedEndHour, calendar: calendar)
        var cursor = anchor
        var movedToNextDay = false
        var slots: [TodayReshuffleSlot] = []
        slots.reserveCapacity(eligible.count)

        for task in eligible {
            let durationSeconds = TimeInterval(max(1, task.durationMinutes) * 60)
            var slotStart = cursor
            var slotEnd = slotStart.addingTimeInterval(durationSeconds)

            if slotEnd > currentDayEnd {
                let nextDay = calendar.date(byAdding: .day, value: 1, to: currentDayStart) ?? currentDayStart
                let morningHour = TimeOfDaySection.morning.defaultStartHour ?? 8
                currentDayStart = nextDay
                currentDayEnd = dayBoundary(for: currentDayStart, endHour: clampedEndHour, calendar: calendar)
                slotStart = calendar.date(byAdding: .hour, value: morningHour, to: nextDay) ?? nextDay
                slotEnd = slotStart.addingTimeInterval(durationSeconds)
                movedToNextDay = true
            }

            let hour = calendar.component(.hour, from: slotStart)
            slots.append(
                TodayReshuffleSlot(
                    taskID: task.id,
                    newStartTime: slotStart,
                    newSection: TimeOfDaySection.section(forHour: hour),
                    movedToNextDay: movedToNextDay
                )
            )
            cursor = slotEnd.addingTimeInterval(TimeInterval(safeBuffer * 60))
        }

        return slots
    }

    private static func eligibleReshuffleTasks(
        from tasks: [NebliiTask],
        on anchor: Date,
        calendar: Calendar
    ) -> [NebliiTask] {
        let filtered = tasks.filter { task in
            guard !task.isCompleted, task.section != .anytime else {
                return false
            }
            guard let referenceDate = task.scheduledDate ?? task.startTime else {
                return false
            }
            return calendar.isDate(referenceDate, inSameDayAs: anchor)
        }
        return sortTasks(filtered, by: .chronological)
    }

    private static func dayBoundary(for dayStart: Date, endHour: Int, calendar: Calendar) -> Date {
        calendar.date(byAdding: .hour, value: endHour, to: dayStart) ?? dayStart
    }

    /// Formats a task's time range (`10.00 AM → 11.30 AM` / `10:00 → 11:30`) or duration (`30m`).
    public static func formatTimeRange(
        startTime: Date?,
        durationMinutes: Int,
        use24Hour: Bool
    ) -> String {
        let clampedMinutes = max(1, durationMinutes)
        guard let startTime else {
            return formatDuration(minutes: clampedMinutes)
        }

        let endTime = startTime.addingTimeInterval(TimeInterval(clampedMinutes * 60))
        return TimeRangeFormatterCache.shared.formatRange(
            start: startTime,
            end: endTime,
            use24Hour: use24Hour
        )
    }

    private static func formatDuration(minutes: Int) -> String {
        let hours = minutes / 60
        let remainder = minutes % 60
        if hours == 0 {
            return "\(remainder)m"
        }
        if remainder == 0 {
            return "\(hours)h"
        }
        return "\(hours)h \(remainder)m"
    }

    private static func compareChronological(_ lhs: NebliiTask, _ rhs: NebliiTask) -> Bool {
        switch (lhs.startTime, rhs.startTime) {
        case let (left?, right?):
            if left != right {
                return left < right
            }
        case (.some, .none):
            return true
        case (.none, .some):
            return false
        case (.none, .none):
            break
        }

        if lhs.sortOrder != rhs.sortOrder {
            return lhs.sortOrder < rhs.sortOrder
        }
        if lhs.createdAt != rhs.createdAt {
            return lhs.createdAt < rhs.createdAt
        }
        let titleOrder = lhs.title.localizedCaseInsensitiveCompare(rhs.title)
        if titleOrder != .orderedSame {
            return titleOrder == .orderedAscending
        }
        return lhs.id.uuidString < rhs.id.uuidString
    }
}
