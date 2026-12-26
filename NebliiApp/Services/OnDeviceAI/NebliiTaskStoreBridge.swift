import Foundation
#if canImport(os)
import os
#endif
import SwiftData

/// Input payload decoded from Neblii's `create_task` tool invocation.
public struct NebliiCreateTaskInput: Equatable, Sendable {
    public let title: String
    public let emoji: String
    public let colorHex: String
    public let durationMinutes: Int
    public let scheduledStartISO: String?
    public let subtasks: [String]?

    public init(
        title: String, emoji: String = "✅", colorHex: String = "#E8E2FF",
        durationMinutes: Int = 30, scheduledStartISO: String? = nil, subtasks: [String]? = nil
    ) {
        self.title = title
        self.emoji = emoji
        self.colorHex = colorHex
        self.durationMinutes = durationMinutes
        self.scheduledStartISO = scheduledStartISO
        self.subtasks = subtasks
    }
}

/// Result returned to Neblii after creating a `NebliiTask` in SwiftData.
public struct NebliiCreatedTaskResult: Equatable, Sendable {
    public let taskID: String
    public let title: String
    public let emoji: String
    public let badgeColorHex: String
    public let durationMinutes: Int
    public let scheduledStartISO: String?
    public let sectionRaw: String
    public let subtaskCount: Int

    public init(
        taskID: String, title: String, emoji: String, badgeColorHex: String,
        durationMinutes: Int, scheduledStartISO: String?, sectionRaw: String, subtaskCount: Int
    ) {
        self.taskID = taskID
        self.title = title
        self.emoji = emoji
        self.badgeColorHex = badgeColorHex
        self.durationMinutes = durationMinutes
        self.scheduledStartISO = scheduledStartISO
        self.sectionRaw = sectionRaw
        self.subtaskCount = subtaskCount
    }

    public var dictionaryRepresentation: [String: Any] {
        var dict: [String: Any] = [
            "taskID": taskID, "title": title, "emoji": emoji,
            "badgeColorHex": badgeColorHex, "durationMinutes": durationMinutes,
            "sectionRaw": sectionRaw, "subtaskCount": subtaskCount
        ]
        if let scheduledStartISO { dict["scheduledStartISO"] = scheduledStartISO }
        return dict
    }
}

/// Result returned to Neblii after appending subtasks to an existing `NebliiTask`.
public struct NebliiAddedSubtasksResult: Equatable, Sendable {
    public let taskID: String
    public let addedCount: Int
    public let totalSubtaskCount: Int

    public init(taskID: String, addedCount: Int, totalSubtaskCount: Int) {
        self.taskID = taskID
        self.addedCount = addedCount
        self.totalSubtaskCount = totalSubtaskCount
    }

    public var dictionaryRepresentation: [String: Any] {
        ["taskID": taskID, "addedCount": addedCount, "totalSubtaskCount": totalSubtaskCount]
    }
}

/// Summary of an existing task on today's schedule returned by `list_today_tasks`.
public struct NebliiTodayTaskSummary: Equatable, Sendable {
    public let taskID: String
    public let title: String
    public let emoji: String
    public let durationMinutes: Int
    public let scheduledStartISO: String?
    public let scheduledEndISO: String?
    public let sectionRaw: String
    public let isCompleted: Bool
    public let subtaskCount: Int

    public init(
        taskID: String, title: String, emoji: String, durationMinutes: Int,
        scheduledStartISO: String?, scheduledEndISO: String?, sectionRaw: String,
        isCompleted: Bool, subtaskCount: Int
    ) {
        self.taskID = taskID
        self.title = title
        self.emoji = emoji
        self.durationMinutes = durationMinutes
        self.scheduledStartISO = scheduledStartISO
        self.scheduledEndISO = scheduledEndISO
        self.sectionRaw = sectionRaw
        self.isCompleted = isCompleted
        self.subtaskCount = subtaskCount
    }

    public var dictionaryRepresentation: [String: Any] {
        var dict: [String: Any] = [
            "taskID": taskID, "title": title, "emoji": emoji,
            "durationMinutes": durationMinutes, "sectionRaw": sectionRaw,
            "isCompleted": isCompleted, "subtaskCount": subtaskCount
        ]
        if let scheduledStartISO { dict["scheduledStartISO"] = scheduledStartISO }
        if let scheduledEndISO { dict["scheduledEndISO"] = scheduledEndISO }
        return dict
    }
}

/// Errors emitted by Neblii task tool execution and persistence bridging.
public enum NebliiTaskToolError: Error, LocalizedError, Equatable, Sendable {
    case noActiveTaskStore
    case emptyTitle
    case invalidTaskID(String)
    case taskNotFound(String)
    case emptySteps
    case persistenceFailed(String)

    public var errorDescription: String? {
        switch self {
        case .noActiveTaskStore:
            return "Neblii couldn't connect to your task list right now."
        case .emptyTitle:
            return "Please give your task a title so Neblii can add it."
        case .invalidTaskID:
            return "Neblii couldn't recognize that task."
        case .taskNotFound:
            return "Neblii couldn't find that task in your plan."
        case .emptySteps:
            return "Add at least one step so Neblii can break this task down."
        case .persistenceFailed:
            return "Neblii couldn't save your task changes right now. Please try again."
        }
    }
}

/// Concurrency-safe service interface bridging Neblii tools to Neblii's task store.
public protocol NebliiTaskStoreServing: Sendable {
    func createTask(_ input: NebliiCreateTaskInput) async throws -> NebliiCreatedTaskResult
    func addSubtasks(taskID: String, steps: [String]) async throws -> NebliiAddedSubtasksResult
    func listTodayTasks() async throws -> [NebliiTodayTaskSummary]
    func recordedCreatedTasks() async -> [NebliiCreatedTaskResult]
    func proposeActionPlan(_ plan: NebliiProposedActionPlan) async throws -> NebliiProposedActionPlan
    func recordedProposedPlans() async -> [NebliiProposedActionPlan]
    func fetchWorkspaceSnapshot(scope: String) async throws -> NebliiWorkspaceSnapshot
    func proposeWorkspaceChanges(_ plan: NebliiProposedWorkspacePlan) async throws -> NebliiProposedWorkspacePlan
    func recordedWorkspacePlans() async -> [NebliiProposedWorkspacePlan]
}

public extension NebliiTaskStoreServing {
    func recordedCreatedTasks() async -> [NebliiCreatedTaskResult] { [] }
    func proposeActionPlan(_ plan: NebliiProposedActionPlan) async throws -> NebliiProposedActionPlan { plan }
    func recordedProposedPlans() async -> [NebliiProposedActionPlan] { [] }
    func fetchWorkspaceSnapshot(scope: String) async throws -> NebliiWorkspaceSnapshot {
        NebliiWorkspaceSnapshot(lists: [], tasks: [])
    }
    func proposeWorkspaceChanges(_ plan: NebliiProposedWorkspacePlan) async throws -> NebliiProposedWorkspacePlan { plan }
    func recordedWorkspacePlans() async -> [NebliiProposedWorkspacePlan] { [] }
}

/// Actor registry holding the active `NebliiTaskStoreServing` instance for tool invocations.
public actor NebliiTaskToolRegistry {
    public static let shared = NebliiTaskToolRegistry()

    private var handler: (any NebliiTaskStoreServing)?

    public init() {}

    public func setHandler(_ handler: (any NebliiTaskStoreServing)?) {
        self.handler = handler
    }

    public func currentHandler() -> (any NebliiTaskStoreServing)? {
        handler
    }

    public func requireHandler() throws -> any NebliiTaskStoreServing {
        guard let handler else { throw NebliiTaskToolError.noActiveTaskStore }
        return handler
    }

    /// Installs `handler` for the duration of `operation` and restores the previous handler on exit.
    public func withHandler<T: Sendable>(
        _ handler: any NebliiTaskStoreServing,
        operation: @Sendable () async throws -> T
    ) async throws -> T {
        let previous = self.handler
        self.handler = handler
        defer { self.handler = previous }
        return try await operation()
    }
}

/// Color-matching and ISO-8601 date-parsing helpers for Neblii tool payloads.
public enum NebliiBadgeColorMapper: Sendable {
    private struct RGBComponents {
        let red: Int
        let green: Int
        let blue: Int
    }

    /// Maps a hex string to the exact or closest `NebliiBadgeColor` in RGB space, defaulting to `.lavender`.
    public static func nearestBadgeColor(forHex hex: String) -> NebliiBadgeColor {
        let normalized = normalizeHex(hex)
        if let exact = NebliiBadgeColor.allCases.first(where: {
            $0.hexValue.caseInsensitiveCompare(normalized) == .orderedSame
        }) {
            return exact
        }
        guard let targetRGB = parseRGB(fromNormalizedHex: normalized) else { return .lavender }

        var bestColor: NebliiBadgeColor = .lavender
        var bestDistance = Int.max
        for candidate in NebliiBadgeColor.allCases {
            guard let candidateRGB = parseRGB(fromNormalizedHex: candidate.hexValue) else { continue }
            let deltaRed = targetRGB.red - candidateRGB.red
            let deltaGreen = targetRGB.green - candidateRGB.green
            let deltaBlue = targetRGB.blue - candidateRGB.blue
            let distance = deltaRed * deltaRed + deltaGreen * deltaGreen + deltaBlue * deltaBlue
            if distance < bestDistance {
                bestDistance = distance
                bestColor = candidate
            }
        }
        return bestColor
    }

    private static let isoFractionalStyle = Date.ISO8601FormatStyle(includingFractionalSeconds: true)
    private static let isoStandardStyle = Date.ISO8601FormatStyle(includingFractionalSeconds: false)

    /// Parses full ISO-8601 timestamps (with or without fractional seconds) and local `yyyy-MM-dd'T'HH:mm[:ss]` strings.
    public static func parseISO8601Date(_ raw: String?, calendar: Calendar = .current) -> Date? {
        guard let raw else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        if let parsed = try? isoFractionalStyle.parse(trimmed) { return parsed }
        if let parsed = try? isoStandardStyle.parse(trimmed) { return parsed }
        return parseLocalISO8601Date(trimmed, calendar: calendar)
    }

    /// Formats a `Date` as an ISO-8601 internet date-time string.
    public static func formatISO8601Date(
        _ date: Date,
        timeZone: TimeZone = TimeZone(secondsFromGMT: 0) ?? .current
    ) -> String {
        Date.ISO8601FormatStyle(timeZone: timeZone).format(date)
    }

    private static func parseLocalISO8601Date(_ raw: String, calendar: Calendar) -> Date? {
        let parts = raw.split(separator: "T", maxSplits: 1, omittingEmptySubsequences: false)
        guard parts.count == 2 else { return nil }
        let dateParts = parts[0].split(separator: "-").compactMap { Int($0) }
        let timeParts = parts[1].split(separator: ":").compactMap { Int($0) }
        guard dateParts.count == 3, (2...3).contains(timeParts.count) else { return nil }
        var components = DateComponents()
        components.calendar = calendar
        components.timeZone = calendar.timeZone
        components.year = dateParts[0]
        components.month = dateParts[1]
        components.day = dateParts[2]
        components.hour = timeParts[0]
        components.minute = timeParts[1]
        components.second = timeParts.count == 3 ? timeParts[2] : 0
        guard components.isValidDate(in: calendar) else { return nil }
        return calendar.date(from: components)
    }

    private static func normalizeHex(_ raw: String) -> String {
        let cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "#", with: "")
            .uppercased()
        return cleaned.isEmpty ? "" : "#\(cleaned)"
    }

    private static func parseRGB(fromNormalizedHex normalized: String) -> RGBComponents? {
        guard normalized.hasPrefix("#") else { return nil }
        let hexDigits = String(normalized.dropFirst())
        guard hexDigits.count == 6, hexDigits.allSatisfy(\.isHexDigit) else { return nil }
        var value: UInt64 = 0
        guard Scanner(string: hexDigits).scanHexInt64(&value) else { return nil }
        return RGBComponents(
            red: Int((value >> 16) & 0xFF),
            green: Int((value >> 8) & 0xFF),
            blue: Int(value & 0xFF)
        )
    }
}

/// Main-actor SwiftData implementation of `NebliiTaskStoreServing` keeping widget snapshots synced.
@MainActor
public final class SwiftDataNebliiTaskStore: NebliiTaskStoreServing {
    #if canImport(os)
    private static let logger = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "com.neblii.app",
        category: "NebliiTaskStore"
    )
    #endif

    let modelContext: ModelContext
    private let sharedDefaults: NebliiSharedDefaults
    let calendar: Calendar
    let nowProvider: @Sendable () -> Date
    public private(set) var createdTasks: [NebliiCreatedTaskResult] = []
    public private(set) var proposedPlans: [NebliiProposedActionPlan] = []
    public internal(set) var proposedWorkspacePlans: [NebliiProposedWorkspacePlan] = []
    var taskAliasToID: [String: UUID] = [:]
    var listAliasToID: [String: UUID] = [:]

    public init(
        modelContext: ModelContext,
        sharedDefaults: NebliiSharedDefaults = NebliiSharedDefaults(),
        calendar: Calendar = .current,
        nowProvider: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.modelContext = modelContext
        self.sharedDefaults = sharedDefaults
        self.calendar = calendar
        self.nowProvider = nowProvider
    }

    public func createTask(_ input: NebliiCreateTaskInput) async throws -> NebliiCreatedTaskResult {
        let trimmedTitle = input.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTitle.isEmpty else { throw NebliiTaskToolError.emptyTitle }

        let trimmedEmoji = input.emoji.trimmingCharacters(in: .whitespacesAndNewlines)
        let now = nowProvider()
        let startTime = NebliiBadgeColorMapper.parseISO8601Date(input.scheduledStartISO, calendar: calendar)
        let section = startTime.map {
            TimeOfDaySection.section(forHour: calendar.component(.hour, from: $0))
        } ?? .anytime

        let task = NebliiTask(
            title: trimmedTitle,
            emoji: trimmedEmoji.isEmpty ? "✅" : trimmedEmoji,
            badgeColor: NebliiBadgeColorMapper.nearestBadgeColor(forHex: input.colorHex),
            section: section,
            scheduledDate: startTime.map { calendar.startOfDay(for: $0) },
            startTime: startTime,
            durationMinutes: max(1, input.durationMinutes),
            createdAt: now
        )
        modelContext.insert(task)
        appendSubtasks(cleanedSteps(from: input.subtasks ?? []), startingOrder: 0, to: task)
        try saveContext()
        syncWidgetSnapshots(forDay: startTime ?? now)

        let created = NebliiCreatedTaskResult(
            taskID: task.id.uuidString, title: task.title, emoji: task.emoji,
            badgeColorHex: task.badgeColor.hexValue, durationMinutes: task.durationMinutes,
            scheduledStartISO: startTime.map { NebliiBadgeColorMapper.formatISO8601Date($0) },
            sectionRaw: task.sectionRaw, subtaskCount: task.subtasks.count
        )
        createdTasks.append(created)
        return created
    }

    public func recordedCreatedTasks() async -> [NebliiCreatedTaskResult] { createdTasks }
    public func proposeActionPlan(_ plan: NebliiProposedActionPlan) async throws -> NebliiProposedActionPlan {
        guard !plan.tasks.isEmpty else { throw NebliiTaskToolError.emptySteps }
        proposedPlans.append(plan)
        return plan
    }
    public func recordedProposedPlans() async -> [NebliiProposedActionPlan] { proposedPlans }

    public func addSubtasks(taskID: String, steps: [String]) async throws -> NebliiAddedSubtasksResult {
        let trimmedID = taskID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let targetUUID = UUID(uuidString: trimmedID) else {
            throw NebliiTaskToolError.invalidTaskID(taskID)
        }
        let cleanSteps = cleanedSteps(from: steps)
        guard !cleanSteps.isEmpty else { throw NebliiTaskToolError.emptySteps }

        let allTasks = try fetchAllTasks()
        guard let task = allTasks.first(where: { $0.id == targetUUID }) else {
            throw NebliiTaskToolError.taskNotFound(taskID)
        }

        let nextOrder = (task.subtasks.map(\.sortOrder).max() ?? -1) + 1
        appendSubtasks(cleanSteps, startingOrder: nextOrder, to: task)
        try saveContext()
        syncWidgetSnapshots(forDay: task.scheduledDate ?? task.startTime ?? nowProvider())

        return NebliiAddedSubtasksResult(
            taskID: task.id.uuidString,
            addedCount: cleanSteps.count,
            totalSubtaskCount: task.subtasks.count
        )
    }

    public func listTodayTasks() async throws -> [NebliiTodayTaskSummary] {
        let allTasks = try fetchAllTasks()
        let filtered = TodayReshuffleEngine.filterTasks(
            allTasks, forDay: nowProvider(), includeAnytime: true, calendar: calendar
        )
        return TodayReshuffleEngine.sortTasks(filtered, by: .chronological).map { task in
            NebliiTodayTaskSummary(
                taskID: task.id.uuidString, title: task.title, emoji: task.emoji,
                durationMinutes: task.durationMinutes,
                scheduledStartISO: task.startTime.map { NebliiBadgeColorMapper.formatISO8601Date($0) },
                scheduledEndISO: task.endTime.map { NebliiBadgeColorMapper.formatISO8601Date($0) },
                sectionRaw: task.sectionRaw, isCompleted: task.isCompleted,
                subtaskCount: task.subtasks.count
            )
        }
    }

    private func cleanedSteps(from rawSteps: [String]) -> [String] {
        rawSteps.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
    }

    private func appendSubtasks(_ steps: [String], startingOrder: Int, to task: NebliiTask) {
        for (offset, stepTitle) in steps.enumerated() {
            let subtask = SubTask(
                title: stepTitle, isCompleted: false, sortOrder: startingOrder + offset, parentTask: task
            )
            modelContext.insert(subtask)
            task.subtasks.append(subtask)
        }
    }

    func fetchAllTasks() throws -> [NebliiTask] {
        do { return try modelContext.fetch(FetchDescriptor<NebliiTask>()) } catch {
            #if canImport(os)
            Self.logger.error("Failed to fetch tasks: \(error.localizedDescription)")
            #endif
            throw NebliiTaskToolError.persistenceFailed(error.localizedDescription)
        }
    }

    func fetchAllLists() throws -> [TaskList] {
        do { return try modelContext.fetch(FetchDescriptor<TaskList>()) } catch {
            #if canImport(os)
            Self.logger.error("Failed to fetch lists: \(error.localizedDescription)")
            #endif
            throw NebliiTaskToolError.persistenceFailed(error.localizedDescription)
        }
    }

    private func saveContext() throws {
        do { try modelContext.save() } catch {
            #if canImport(os)
            Self.logger.error("Failed to save task context: \(error.localizedDescription)")
            #endif
            throw NebliiTaskToolError.persistenceFailed(error.localizedDescription)
        }
    }

    private func syncWidgetSnapshots(forDay day: Date) {
        sharedDefaults.syncWidgetSnapshots(in: modelContext, forDay: day, calendar: calendar)
    }
}
