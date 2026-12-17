import Foundation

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
        _ tasks: [OrbitoaTask],
        criteria: TodoFilterCriteria
    ) -> [OrbitoaTask] {
        let normalizedCategory = normalizedNonEmpty(criteria.selectedCategory)
        let normalizedQuery = criteria.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)

        let filtered = tasks.filter { task in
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

        return filtered.sorted { lhs, rhs in
            compare(lhs, rhs, using: criteria.sortOption)
        }
    }

    /// Extracts sorted, unique, non-empty category names across tasks and task lists.
    public static func extractCategories(
        from tasks: [OrbitoaTask],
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
        in tasks: [OrbitoaTask],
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
    static func matchesSearch(_ task: OrbitoaTask, query: String) -> Bool {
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
        _ lhs: OrbitoaTask,
        _ rhs: OrbitoaTask,
        using sortOption: TaskSortOption
    ) -> Bool {
        switch sortOption {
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

    static func compareChronological(_ lhs: OrbitoaTask, _ rhs: OrbitoaTask) -> Bool {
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

    static func compareTieBreaker(_ lhs: OrbitoaTask, _ rhs: OrbitoaTask) -> Bool {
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
