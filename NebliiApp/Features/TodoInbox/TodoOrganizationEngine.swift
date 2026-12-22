import Foundation

/// Grouping modes selectable from the To-Do `...` overflow menu (Screen 04).
public enum TodoGroupingOption: String, CaseIterable, Codable, Sendable, Identifiable {
    case none
    case priority
    case taskSize
    case eisenhowerMatrix

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .none:
            return "No grouping"
        case .priority:
            return "Priority"
        case .taskSize:
            return "Task size"
        case .eisenhowerMatrix:
            return "Eisenhower matrix"
        }
    }

    public var systemImage: String {
        switch self {
        case .none:
            return "line.3.horizontal"
        case .priority:
            return "flag"
        case .taskSize:
            return "clock"
        case .eisenhowerMatrix:
            return "square.grid.2x2"
        }
    }
}

/// Sort modes selectable from the To-Do `...` overflow menu (Screen 05).
public enum TodoSortOption: String, CaseIterable, Codable, Sendable, Identifiable {
    case manual
    case alphabetical
    case duration

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .manual:
            return "Manual order"
        case .alphabetical:
            return "Alphabetical"
        case .duration:
            return "Duration"
        }
    }

    public var systemImage: String {
        switch self {
        case .manual:
            return "arrow.up.and.down.text.horizontal"
        case .alphabetical:
            return "a.square"
        case .duration:
            return "clock"
        }
    }
}

/// Duration-based task size buckets used when `TodoGroupingOption.taskSize` is active.
public enum TodoTaskSizeBucket: String, CaseIterable, Sendable, Identifiable {
    case quick
    case medium
    case long

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .quick:
            return "QUICK (<15M)"
        case .medium:
            return "MEDIUM (15-45M)"
        case .long:
            return "LONG (>45M)"
        }
    }

    public var systemImage: String {
        switch self {
        case .quick:
            return "bolt.fill"
        case .medium:
            return "clock"
        case .long:
            return "hourglass"
        }
    }

    /// Canonical duration assigned when a task is dropped into this size bucket.
    public var defaultDurationMinutes: Int {
        switch self {
        case .quick:
            return 10
        case .medium:
            return 30
        case .long:
            return 60
        }
    }

    public var emptyPlaceholder: String {
        switch self {
        case .quick:
            return "Quick win under 15m"
        case .medium:
            return "Focused 15–45m block"
        case .long:
            return "Deep work over 45m"
        }
    }

    public static func bucket(for durationMinutes: Int) -> TodoTaskSizeBucket {
        if durationMinutes < 15 {
            return .quick
        }
        if durationMinutes <= 45 {
            return .medium
        }
        return .long
    }

    public static func bucket(for task: NebliiTask) -> TodoTaskSizeBucket {
        bucket(for: task.durationMinutes)
    }
}

/// Eisenhower matrix quadrants used when `TodoGroupingOption.eisenhowerMatrix` is active.
public enum TodoEisenhowerQuadrant: String, CaseIterable, Sendable, Identifiable {
    case doFirst
    case schedule
    case delegate
    case eliminate

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .doFirst:
            return "DO FIRST"
        case .schedule:
            return "SCHEDULE"
        case .delegate:
            return "DELEGATE"
        case .eliminate:
            return "ELIMINATE"
        }
    }

    public var systemImage: String {
        switch self {
        case .doFirst:
            return "flame.fill"
        case .schedule:
            return "calendar"
        case .delegate:
            return "person.2"
        case .eliminate:
            return "archivebox"
        }
    }

    public var emptyPlaceholder: String {
        switch self {
        case .doFirst:
            return "Urgent & important"
        case .schedule:
            return "Important, plan ahead"
        case .delegate:
            return "Hand off or batch"
        case .eliminate:
            return "Low priority or drop"
        }
    }

    public static func quadrant(for task: NebliiTask) -> TodoEisenhowerQuadrant {
        let isUrgent = task.scheduledDate != nil || task.startTime != nil
        switch (task.priority, isUrgent) {
        case (.high, true):
            return .doFirst
        case (.high, false), (.medium, true):
            return .schedule
        case (.medium, false):
            return .delegate
        case (.low, _):
            return .eliminate
        }
    }
}

/// Persisted visibility toggles exposed in the To-Do `View options` submenu (Screen 06).
public struct TodoViewOptions: Equatable, Sendable {
    public var showCompletedTasks: Bool
    public var showSuggestedTasks: Bool
    public var showTaskDuration: Bool

    public init(
        showCompletedTasks: Bool = true,
        showSuggestedTasks: Bool = true,
        showTaskDuration: Bool = true
    ) {
        self.showCompletedTasks = showCompletedTasks
        self.showSuggestedTasks = showSuggestedTasks
        self.showTaskDuration = showTaskDuration
    }
}

/// Filter and sort configuration applied to the To-Do inbox task list.
public struct TodoFilterCriteria: Equatable, Sendable {
    public var selectedListID: UUID?
    public var selectedCategory: String?
    public var searchQuery: String
    public var includeCompleted: Bool
    public var sortOption: TaskSortOption

    public init(
        selectedListID: UUID? = nil,
        selectedCategory: String? = nil,
        searchQuery: String = "",
        includeCompleted: Bool = false,
        sortOption: TaskSortOption = .chronological
    ) {
        self.selectedListID = selectedListID
        self.selectedCategory = selectedCategory
        self.searchQuery = searchQuery
        self.includeCompleted = includeCompleted
        self.sortOption = sortOption
    }
}

/// Pure domain engine for filtering, sorting, counting, and validating To-Do inbox items.
public enum TodoOrganizationEngine {
    /// Filters and sorts tasks according to the provided `TodoFilterCriteria`.
    public static func filterAndSort(
        _ tasks: [NebliiTask],
        criteria: TodoFilterCriteria
    ) -> [NebliiTask] {
        let filtered = filterTasks(tasks, criteria: criteria)
        return filtered.sorted { lhs, rhs in
            compare(lhs, rhs, using: criteria.sortOption)
        }
    }

    /// Filters tasks with `criteria` and sorts using Screen 05's `TodoSortOption`.
    public static func filterAndSort(
        _ tasks: [NebliiTask],
        criteria: TodoFilterCriteria,
        todoSortOption: TodoSortOption
    ) -> [NebliiTask] {
        let filtered = filterTasks(tasks, criteria: criteria)
        return filtered.sorted { lhs, rhs in
            compare(lhs, rhs, using: todoSortOption)
        }
    }

    /// Extracts sorted, unique, non-empty category names across tasks and task lists.
    public static func extractCategories(
        from tasks: [NebliiTask],
        lists: [TaskList]
    ) -> [String] {
        var seenLowercased: Set<String> = []
        var uniqueCategories: [String] = []

        let candidates = lists.map(\.category) + tasks.compactMap(\.categoryName)
        for raw in candidates {
            guard let trimmed = normalizedNonEmpty(raw) else {
                continue
            }
            let key = trimmed.lowercased()
            if seenLowercased.insert(key).inserted {
                uniqueCategories.append(trimmed)
            }
        }

        return uniqueCategories.sorted { lhs, rhs in
            lhs.localizedCaseInsensitiveCompare(rhs) == .orderedAscending
        }
    }

    /// Counts tasks belonging to a specific list, optionally including completed items.
    public static func taskCount(
        for listID: UUID,
        in tasks: [NebliiTask],
        includeCompleted: Bool = false
    ) -> Int {
        tasks.reduce(into: 0) { count, task in
            guard task.listID == listID else {
                return
            }
            if includeCompleted || !task.isCompleted {
                count += 1
            }
        }
    }

    /// Returns a trimmed list name when non-empty, or `nil` for blank input.
    public static func validateListName(_ name: String) -> String? {
        normalizedNonEmpty(name)
    }

    /// Returns a trimmed non-empty string, or `nil` when empty or whitespace-only.
    public static func normalizedNonEmpty(_ raw: String?) -> String? {
        guard let raw else {
            return nil
        }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    /// Orders task lists with pinned lists first, then by `sortOrder`, `createdAt`, and `name`.
    public static func sortLists(_ lists: [TaskList]) -> [TaskList] {
        lists.sorted { lhs, rhs in
            if lhs.isPinned != rhs.isPinned {
                return lhs.isPinned && !rhs.isPinned
            }
            if lhs.sortOrder != rhs.sortOrder {
                return lhs.sortOrder < rhs.sortOrder
            }
            if lhs.createdAt != rhs.createdAt {
                return lhs.createdAt < rhs.createdAt
            }
            let nameOrder = lhs.name.localizedCaseInsensitiveCompare(rhs.name)
            if nameOrder != .orderedSame {
                return nameOrder == .orderedAscending
            }
            return lhs.id.uuidString < rhs.id.uuidString
        }
    }
}

private extension TodoOrganizationEngine {
    static func filterTasks(_ tasks: [NebliiTask], criteria: TodoFilterCriteria) -> [NebliiTask] {
        let normalizedCategory = normalizedNonEmpty(criteria.selectedCategory)
        let normalizedQuery = criteria.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)

        return tasks.filter { task in
            if !criteria.includeCompleted && task.isCompleted {
                return false
            }
            if let listID = criteria.selectedListID, task.listID != listID {
                return false
            }
            if let category = normalizedCategory {
                guard let taskCategory = normalizedNonEmpty(task.categoryName),
                      taskCategory.localizedCaseInsensitiveCompare(category) == .orderedSame else {
                    return false
                }
            }
            if !normalizedQuery.isEmpty, !matchesSearch(task, query: normalizedQuery) {
                return false
            }
            return true
        }
    }

    static func matchesSearch(_ task: NebliiTask, query: String) -> Bool {
        if task.title.localizedCaseInsensitiveContains(query) {
            return true
        }
        if task.notes.localizedCaseInsensitiveContains(query) {
            return true
        }
        if let category = task.categoryName, category.localizedCaseInsensitiveContains(query) {
            return true
        }
        return task.subtasks.contains { $0.title.localizedCaseInsensitiveContains(query) }
    }

    static func compare(
        _ lhs: NebliiTask,
        _ rhs: NebliiTask,
        using sortOption: TodoSortOption
    ) -> Bool {
        switch sortOption {
        case .manual:
            if lhs.sortOrder != rhs.sortOrder {
                return lhs.sortOrder < rhs.sortOrder
            }
            return compareTieBreaker(lhs, rhs)
        case .alphabetical:
            return compare(lhs, rhs, using: TaskSortOption.alphabetical)
        case .duration:
            return compare(lhs, rhs, using: TaskSortOption.duration)
        }
    }

    static func compare(
        _ lhs: NebliiTask,
        _ rhs: NebliiTask,
        using sortOption: TaskSortOption
    ) -> Bool {
        switch sortOption {
        case .manual:
            if lhs.sortOrder != rhs.sortOrder {
                return lhs.sortOrder < rhs.sortOrder
            }
            return compareTieBreaker(lhs, rhs)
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
            let titleOrder = lhs.title.localizedCaseInsensitiveCompare(rhs.title)
            if titleOrder != .orderedSame {
                return titleOrder == .orderedAscending
            }
            return compareTieBreaker(lhs, rhs)
        }
    }

    static func compareChronological(_ lhs: NebliiTask, _ rhs: NebliiTask) -> Bool {
        let lhsSchedule = lhs.startTime ?? lhs.scheduledDate
        let rhsSchedule = rhs.startTime ?? rhs.scheduledDate

        switch (lhsSchedule, rhsSchedule) {
        case let (leftDate?, rightDate?) where leftDate != rightDate:
            return leftDate < rightDate
        case (_?, nil):
            return true
        case (nil, _?):
            return false
        default:
            return compareTieBreaker(lhs, rhs)
        }
    }

    static func compareTieBreaker(_ lhs: NebliiTask, _ rhs: NebliiTask) -> Bool {
        if lhs.createdAt != rhs.createdAt {
            return lhs.createdAt < rhs.createdAt
        }
        if lhs.sortOrder != rhs.sortOrder {
            return lhs.sortOrder < rhs.sortOrder
        }
        let titleOrder = lhs.title.localizedCaseInsensitiveCompare(rhs.title)
        if titleOrder != .orderedSame {
            return titleOrder == .orderedAscending
        }
        return lhs.id.uuidString < rhs.id.uuidString
    }
}
