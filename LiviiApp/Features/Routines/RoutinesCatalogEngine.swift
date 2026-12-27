import Foundation

/// Pure catalog, formatting, filtering, scheduling, and validation engine for routines.
public enum RoutinesCatalogEngine: Sendable {
    /// Finds a built-in blueprint matching `id`.
    public static func blueprint(for id: UUID) -> RoutineLibraryTemplate? {
        builtInBlueprints.first(where: { $0.id == id })
    }

    /// Removes out-of-range days outside `1...7`, deduplicates, and sorts ascending.
    public static func sanitizeWeekdays(_ weekdays: [Int]) -> [Int] {
        Array(Set(weekdays.filter { (1...7).contains($0) })).sorted()
    }

    /// Formats weekday integers (`1=Sun...7=Sat`) into a readable cadence summary.
    public static func formatWeekdays(_ weekdays: [Int]) -> String {
        let validDays = sanitizeWeekdays(weekdays)
        if validDays.isEmpty {
            return "No days"
        }
        if validDays == [1, 2, 3, 4, 5, 6, 7] {
            return "Every day"
        }
        if validDays == [2, 3, 4, 5, 6] {
            return "Weekdays"
        }
        if validDays == [1, 7] {
            return "Weekends"
        }
        return validDays.compactMap { weekdayShortName(for: $0) }.joined(separator: ", ")
    }

    /// Short three-letter weekday label for `1=Sun...7=Sat`.
    public static func weekdayShortName(for weekday: Int) -> String? {
        switch weekday {
        case 1: return "Sun"
        case 2: return "Mon"
        case 3: return "Tue"
        case 4: return "Wed"
        case 5: return "Thu"
        case 6: return "Fri"
        case 7: return "Sat"
        default: return nil
        }
    }

    /// Single-letter weekday symbol for `1=Sun...7=Sat`.
    public static func weekdayLetter(for weekday: Int) -> String {
        switch weekday {
        case 1: return "S"
        case 2: return "M"
        case 3: return "T"
        case 4: return "W"
        case 5: return "T"
        case 6: return "F"
        case 7: return "S"
        default: return ""
        }
    }

    /// Sums step durations, clamping each step to at least 1 minute.
    public static func totalDurationMinutes(for steps: [RoutineStepDraft]) -> Int {
        steps.reduce(0) { partial, step in
            partial + max(1, step.durationMinutes)
        }
    }

    /// Formats a minute total as `"25m"`, `"1h"`, or `"1h 15m"`.
    public static func formatDuration(_ minutes: Int) -> String {
        let clamped = max(1, minutes)
        let hours = clamped / 60
        let remainder = clamped % 60
        if hours == 0 {
            return "\(remainder)m"
        }
        if remainder == 0 {
            return "\(hours)h"
        }
        return "\(hours)h \(remainder)m"
    }

    /// Returns a routine's steps sorted deterministically by `sortOrder`, title, and ID.
    public static func orderedSteps(from routine: RoutineTemplate) -> [RoutineStep] {
        routine.steps.sorted { lhs, rhs in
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

    /// Filters and deterministically sorts routines by section order, active status, and title.
    public static func filterRoutines(
        _ routines: [RoutineTemplate],
        section: TimeOfDaySection?,
        query: String,
        onlyActive: Bool
    ) -> [RoutineTemplate] {
        let trimmedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return routines
            .filter {
                matchesFilter($0, section: section, query: trimmedQuery, onlyActive: onlyActive)
            }
            .sorted(by: compareRoutines)
    }

    private static func matchesFilter(
        _ routine: RoutineTemplate,
        section: TimeOfDaySection?,
        query: String,
        onlyActive: Bool
    ) -> Bool {
        if onlyActive && !routine.isActive {
            return false
        }
        if let section, routine.section != section {
            return false
        }
        guard !query.isEmpty else {
            return true
        }
        return routineMatchesQuery(routine, query: query)
    }

    private static func routineMatchesQuery(_ routine: RoutineTemplate, query: String) -> Bool {
        if routine.title.localizedCaseInsensitiveContains(query)
            || routine.summary.localizedCaseInsensitiveContains(query) {
            return true
        }
        return routine.steps.contains { $0.title.localizedCaseInsensitiveContains(query) }
    }

    private static func compareRoutines(_ lhs: RoutineTemplate, _ rhs: RoutineTemplate) -> Bool {
        if lhs.section.sortOrder != rhs.section.sortOrder {
            return lhs.section.sortOrder < rhs.section.sortOrder
        }
        if lhs.isActive != rhs.isActive {
            return lhs.isActive && !rhs.isActive
        }
        let titleOrder = lhs.title.localizedCaseInsensitiveCompare(rhs.title)
        if titleOrder != .orderedSame {
            return titleOrder == .orderedAscending
        }
        return lhs.id.uuidString < rhs.id.uuidString
    }

    /// Filters built-in blueprints by optional section and search query.
    public static func filterBlueprints(
        _ blueprints: [RoutineLibraryTemplate] = builtInBlueprints,
        section: TimeOfDaySection?,
        query: String
    ) -> [RoutineLibraryTemplate] {
        let trimmedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return blueprints.filter { blueprint in
            if let section, blueprint.section != section {
                return false
            }
            if !trimmedQuery.isEmpty {
                let matchesTitle = blueprint.title.localizedCaseInsensitiveContains(trimmedQuery)
                let matchesSummary = blueprint.summary.localizedCaseInsensitiveContains(trimmedQuery)
                let matchesSteps = blueprint.steps.contains {
                    $0.title.localizedCaseInsensitiveContains(trimmedQuery)
                }
                return matchesTitle || matchesSummary || matchesSteps
            }
            return true
        }
    }

    /// Computes sequential non-overlapping scheduled steps on `date` from `anchor` or section default.
    public static func scheduledSteps(
        for routine: RoutineTemplate,
        on date: Date,
        startingAt anchor: Date? = nil,
        calendar: Calendar = .current
    ) -> [RoutineScheduledStep] {
        let sortedSteps = orderedSteps(from: routine)
        guard !sortedSteps.isEmpty else {
            return []
        }

        let dayStart = calendar.startOfDay(for: date)
        var cursor = resolvedAnchorTime(for: routine, on: dayStart, anchor: anchor, calendar: calendar)
        var result: [RoutineScheduledStep] = []
        result.reserveCapacity(sortedSteps.count)

        for (index, step) in sortedSteps.enumerated() {
            let duration = max(1, step.durationMinutes)
            let hour = calendar.component(.hour, from: cursor)
            result.append(
                RoutineScheduledStep(
                    id: step.id,
                    title: step.title,
                    emoji: step.emoji,
                    sortOrder: index,
                    startTime: cursor,
                    durationMinutes: duration,
                    section: TimeOfDaySection.section(forHour: hour)
                )
            )
            cursor = cursor.addingTimeInterval(TimeInterval(duration * 60))
        }

        return result
    }

    /// Validates title, step list, step titles, step durations, and weekday bounds (`1...7`).
    public static func validateRoutineDraft(_ draft: RoutineEditorDraft) -> RoutineDraftValidationResult {
        var issues: [RoutineDraftValidationIssue] = []

        if draft.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            issues.append(.emptyTitle)
        }
        if draft.steps.isEmpty {
            issues.append(.noSteps)
        }
        if draft.steps.contains(where: { $0.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) {
            issues.append(.emptyStepTitle)
        }
        if draft.steps.contains(where: { $0.durationMinutes < 1 }) {
            issues.append(.invalidStepDuration)
        }
        if draft.weekdays.contains(where: { !(1...7).contains($0) }) {
            issues.append(.invalidWeekdays)
        }

        return RoutineDraftValidationResult(
            isValid: issues.isEmpty,
            issues: issues,
            errorMessage: validationMessage(for: issues.first)
        )
    }

    private static func resolvedAnchorTime(
        for routine: RoutineTemplate,
        on dayStart: Date,
        anchor: Date?,
        calendar: Calendar
    ) -> Date {
        if let anchor {
            let hour = calendar.component(.hour, from: anchor)
            let minute = calendar.component(.minute, from: anchor)
            return calendar.date(
                bySettingHour: hour,
                minute: minute,
                second: 0,
                of: dayStart
            ) ?? anchor
        }
        let defaultHour = routine.section.defaultStartHour ?? 9
        return calendar.date(
            bySettingHour: defaultHour,
            minute: 0,
            second: 0,
            of: dayStart
        ) ?? dayStart
    }

    private static func validationMessage(for issue: RoutineDraftValidationIssue?) -> String? {
        guard let issue else {
            return nil
        }
        switch issue {
        case .emptyTitle:
            return "Please enter a routine name."
        case .noSteps:
            return "Add at least one step to your routine."
        case .emptyStepTitle:
            return "Each routine step needs a title."
        case .invalidStepDuration:
            return "Step durations must be at least 1 minute."
        case .invalidWeekdays:
            return "Selected weekdays must be between Sunday and Saturday."
        }
    }
}
