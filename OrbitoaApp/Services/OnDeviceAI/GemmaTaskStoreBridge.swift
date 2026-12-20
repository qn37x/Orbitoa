import Foundation
#if canImport(os)
import os
#endif
import SwiftData

/// Input payload decoded from Gemma's `create_task` tool invocation.
public struct GemmaCreateTaskInput: Equatable, Sendable {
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

/// Result returned to Gemma after creating a `OrbitoaTask` in SwiftData.
public struct GemmaCreatedTaskResult: Equatable, Sendable {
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

/// Result returned to Gemma after appending subtasks to an existing `OrbitoaTask`.
public struct GemmaAddedSubtasksResult: Equatable, Sendable {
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
public struct GemmaTodayTaskSummary: Equatable, Sendable {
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

/// Errors emitted by Gemma task tool execution and persistence bridging.
public enum GemmaTaskToolError: Error, LocalizedError, Equatable, Sendable {
    case noActiveTaskStore
    case emptyTitle
    case invalidTaskID(String)
    case taskNotFound(String)
    case emptySteps
    case persistenceFailed(String)

    public var errorDescription: String? {
        switch self {
        case .noActiveTaskStore:
            return "Orbitoa couldn't connect to your task list right now."
        case .emptyTitle:
            return "Please give your task a title so Orbitoa can add it."
        case .invalidTaskID:
            return "Orbitoa couldn't recognize that task."
        case .taskNotFound:
            return "Orbitoa couldn't find that task in your plan."
        case .emptySteps:
            return "Add at least one step so Orbitoa can break this task down."
        case .persistenceFailed:
            return "Orbitoa couldn't save your task changes right now. Please try again."
        }
    }
}

/// Concurrency-safe service interface bridging Gemma tools to Orbitoa's task store.
public protocol GemmaTaskStoreServing: Sendable {
    func createTask(_ input: GemmaCreateTaskInput) async throws -> GemmaCreatedTaskResult
    func addSubtasks(taskID: String, steps: [String]) async throws -> GemmaAddedSubtasksResult
    func listTodayTasks() async throws -> [GemmaTodayTaskSummary]
    func recordedCreatedTasks() async -> [GemmaCreatedTaskResult]
    func proposeActionPlan(_ plan: GemmaProposedActionPlan) async throws -> GemmaProposedActionPlan
    func recordedProposedPlans() async -> [GemmaProposedActionPlan]
}

public extension GemmaTaskStoreServing {
    func recordedCreatedTasks() async -> [GemmaCreatedTaskResult] { [] }
    func proposeActionPlan(_ plan: GemmaProposedActionPlan) async throws -> GemmaProposedActionPlan { plan }
    func recordedProposedPlans() async -> [GemmaProposedActionPlan] { [] }
}

/// Actor registry holding the active `GemmaTaskStoreServing` instance for tool invocations.
public actor GemmaTaskToolRegistry {
    public static let shared = GemmaTaskToolRegistry()

    private var handler: (any GemmaTaskStoreServing)?

    public init() {}

    public func setHandler(_ handler: (any GemmaTaskStoreServing)?) {
        self.handler = handler
    }

    public func currentHandler() -> (any GemmaTaskStoreServing)? {
        handler
    }

    public func requireHandler() throws -> any GemmaTaskStoreServing {
        guard let handler else { throw GemmaTaskToolError.noActiveTaskStore }
        return handler
    }

    /// Installs `handler` for the duration of `operation` and restores the previous handler on exit.
    public func withHandler<T: Sendable>(
        _ handler: any GemmaTaskStoreServing,
        operation: @Sendable () async throws -> T
    ) async throws -> T {
        let previous = self.handler
        self.handler = handler
        defer { self.handler = previous }
        return try await operation()
    }
}

/// Color-matching and ISO-8601 date-parsing helpers for Gemma tool payloads.
public enum GemmaBadgeColorMapper: Sendable {
    private struct RGBComponents {
        let red: Int
        let green: Int
        let blue: Int
    }

    /// Maps a hex string to the exact or closest `OrbitoaBadgeColor` in RGB space, defaulting to `.lavender`.
    public static func nearestBadgeColor(forHex hex: String) -> OrbitoaBadgeColor {
        let normalized = normalizeHex(hex)
        if let exact = OrbitoaBadgeColor.allCases.first(where: {
            $0.hexValue.caseInsensitiveCompare(normalized) == .orderedSame
        }) {
            return exact
        }
        guard let targetRGB = parseRGB(fromNormalizedHex: normalized) else { return .lavender }

        var bestColor: OrbitoaBadgeColor = .lavender
        var bestDistance = Int.max
        for candidate in OrbitoaBadgeColor.allCases {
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

    /// Parses full ISO-8601 timestamps (with or without fractional seconds) and local `yyyy-MM-dd'T'HH:mm[:ss]` strings.
    public static func parseISO8601Date(_ raw: String?, calendar: Calendar = .current) -> Date? {
        guard let raw else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let fractionalFormatter = ISO8601DateFormatter()
        fractionalFormatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let parsed = fractionalFormatter.date(from: trimmed) { return parsed }

        let standardFormatter = ISO8601DateFormatter()
        standardFormatter.formatOptions = [.withInternetDateTime]
        if let parsed = standardFormatter.date(from: trimmed) { return parsed }

        for pattern in ["yyyy-MM-dd'T'HH:mm:ss", "yyyy-MM-dd'T'HH:mm"] {
            let localFormatter = DateFormatter()
            localFormatter.locale = Locale(identifier: "en_US_POSIX")
            localFormatter.timeZone = calendar.timeZone
            localFormatter.isLenient = false
            localFormatter.dateFormat = pattern
            if let parsed = localFormatter.date(from: trimmed) { return parsed }
        }
        return nil
    }

    /// Formats a `Date` as an ISO-8601 internet date-time string.
    public static func formatISO8601Date(
        _ date: Date,
        timeZone: TimeZone = TimeZone(secondsFromGMT: 0) ?? .current
    ) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        formatter.timeZone = timeZone
        return formatter.string(from: date)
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

/// Main-actor SwiftData implementation of `GemmaTaskStoreServing` keeping widget snapshots synced.
@MainActor
public final class SwiftDataGemmaTaskStore: GemmaTaskStoreServing {
    #if canImport(os)
    private static let logger = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "com.orbitoa.app",
        category: "OrbitoaTaskStore"
    )
    #endif

    private let modelContext: ModelContext
    private let sharedDefaults: OrbitoaSharedDefaults
    private let calendar: Calendar
    private let nowProvider: @Sendable () -> Date
    public private(set) var createdTasks: [GemmaCreatedTaskResult] = []
    public private(set) var proposedPlans: [GemmaProposedActionPlan] = []

    public init(
        modelContext: ModelContext,
        sharedDefaults: OrbitoaSharedDefaults = OrbitoaSharedDefaults(),
        calendar: Calendar = .current,
        nowProvider: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.modelContext = modelContext
        self.sharedDefaults = sharedDefaults
        self.calendar = calendar
        self.nowProvider = nowProvider
    }

    public func createTask(_ input: GemmaCreateTaskInput) async throws -> GemmaCreatedTaskResult {
        let trimmedTitle = input.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTitle.isEmpty else { throw GemmaTaskToolError.emptyTitle }

        let trimmedEmoji = input.emoji.trimmingCharacters(in: .whitespacesAndNewlines)
        let now = nowProvider()
        let startTime = GemmaBadgeColorMapper.parseISO8601Date(input.scheduledStartISO, calendar: calendar)
        let section = startTime.map {
            TimeOfDaySection.section(forHour: calendar.component(.hour, from: $0))
        } ?? .anytime

        let task = OrbitoaTask(
            title: trimmedTitle,
            emoji: trimmedEmoji.isEmpty ? "✅" : trimmedEmoji,
            badgeColor: GemmaBadgeColorMapper.nearestBadgeColor(forHex: input.colorHex),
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

        let created = GemmaCreatedTaskResult(
            taskID: task.id.uuidString, title: task.title, emoji: task.emoji,
            badgeColorHex: task.badgeColor.hexValue, durationMinutes: task.durationMinutes,
            scheduledStartISO: startTime.map { GemmaBadgeColorMapper.formatISO8601Date($0) },
            sectionRaw: task.sectionRaw, subtaskCount: task.subtasks.count
        )
        createdTasks.append(created)
        return created
    }

    public func recordedCreatedTasks() async -> [GemmaCreatedTaskResult] { createdTasks }
    public func proposeActionPlan(_ plan: GemmaProposedActionPlan) async throws -> GemmaProposedActionPlan {
        guard !plan.tasks.isEmpty else { throw GemmaTaskToolError.emptySteps }
        proposedPlans.append(plan)
        return plan
    }
    public func recordedProposedPlans() async -> [GemmaProposedActionPlan] { proposedPlans }

    public func addSubtasks(taskID: String, steps: [String]) async throws -> GemmaAddedSubtasksResult {
        let trimmedID = taskID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let targetUUID = UUID(uuidString: trimmedID) else {
            throw GemmaTaskToolError.invalidTaskID(taskID)
        }
        let cleanSteps = cleanedSteps(from: steps)
        guard !cleanSteps.isEmpty else { throw GemmaTaskToolError.emptySteps }

        let allTasks = try fetchAllTasks()
        guard let task = allTasks.first(where: { $0.id == targetUUID }) else {
            throw GemmaTaskToolError.taskNotFound(taskID)
        }

        let nextOrder = (task.subtasks.map(\.sortOrder).max() ?? -1) + 1
        appendSubtasks(cleanSteps, startingOrder: nextOrder, to: task)
        try saveContext()
        syncWidgetSnapshots(forDay: task.scheduledDate ?? task.startTime ?? nowProvider())

        return GemmaAddedSubtasksResult(
            taskID: task.id.uuidString,
            addedCount: cleanSteps.count,
            totalSubtaskCount: task.subtasks.count
        )
    }

    public func listTodayTasks() async throws -> [GemmaTodayTaskSummary] {
        let allTasks = try fetchAllTasks()
        let filtered = TodayReshuffleEngine.filterTasks(
            allTasks, forDay: nowProvider(), includeAnytime: true, calendar: calendar
        )
        return TodayReshuffleEngine.sortTasks(filtered, by: .chronological).map { task in
            GemmaTodayTaskSummary(
                taskID: task.id.uuidString, title: task.title, emoji: task.emoji,
                durationMinutes: task.durationMinutes,
                scheduledStartISO: task.startTime.map { GemmaBadgeColorMapper.formatISO8601Date($0) },
                scheduledEndISO: task.endTime.map { GemmaBadgeColorMapper.formatISO8601Date($0) },
                sectionRaw: task.sectionRaw, isCompleted: task.isCompleted,
                subtaskCount: task.subtasks.count
            )
        }
    }

    private func cleanedSteps(from rawSteps: [String]) -> [String] {
        rawSteps.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
    }

    private func appendSubtasks(_ steps: [String], startingOrder: Int, to task: OrbitoaTask) {
        for (offset, stepTitle) in steps.enumerated() {
            let subtask = SubTask(
                title: stepTitle, isCompleted: false, sortOrder: startingOrder + offset, parentTask: task
            )
            modelContext.insert(subtask)
            task.subtasks.append(subtask)
        }
    }

    private func fetchAllTasks() throws -> [OrbitoaTask] {
        do { return try modelContext.fetch(FetchDescriptor<OrbitoaTask>()) } catch {
            #if canImport(os)
            Self.logger.error("Failed to fetch tasks: \(error.localizedDescription)")
            #endif
            throw GemmaTaskToolError.persistenceFailed(error.localizedDescription)
        }
    }

    private func saveContext() throws {
        do { try modelContext.save() } catch {
            #if canImport(os)
            Self.logger.error("Failed to save task context: \(error.localizedDescription)")
            #endif
            throw GemmaTaskToolError.persistenceFailed(error.localizedDescription)
        }
    }

    private func syncWidgetSnapshots(forDay day: Date) {
        let allTasks = (try? modelContext.fetch(FetchDescriptor<OrbitoaTask>())) ?? []
        let filtered = TodayReshuffleEngine.filterTasks(
            allTasks, forDay: day, includeAnytime: true, calendar: calendar
        )
        let sorted = TodayReshuffleEngine.sortTasks(filtered, by: .chronological)
        sharedDefaults.saveWidgetTasks(sorted.map { WidgetTaskSnapshot(task: $0) })
    }
}
