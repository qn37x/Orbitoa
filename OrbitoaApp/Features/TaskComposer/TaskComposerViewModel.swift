import Foundation
import Observation
import SwiftData

/// Draft checklist item managed inside `TaskComposerViewModel` prior to persistence.
public struct TaskDraftSubtask: Identifiable, Equatable, Hashable, Sendable {
    public let id: UUID
    public var title: String
    public var isIncluded: Bool

    public init(
        id: UUID = UUID(),
        title: String,
        isIncluded: Bool = true
    ) {
        self.id = id
        self.title = title
        self.isIncluded = isIncluded
    }
}

/// Validation errors thrown when saving a task from the composer.
public enum TaskComposerError: Error, LocalizedError, Equatable, Sendable {
    case emptyTitle

    public var errorDescription: String? {
        switch self {
        case .emptyTitle:
            return "Please enter a task title before saving."
        }
    }
}

/// Observable state and business logic for creating or editing a `OrbitoaTask`.
@Observable
@MainActor
public final class TaskComposerViewModel {
    public nonisolated static let durationPresets: [Int] = [15, 30, 45, 60, 90]

    public var title: String
    public var notes: String
    public var emoji: String
    public var badgeColor: OrbitoaBadgeColor
    public var section: TimeOfDaySection
    public var priority: TaskPriority
    public var scheduledDate: Date?
    public var includeStartTime: Bool
    public var startTime: Date
    public var durationMinutes: Int
    public var selectedListID: UUID?
    public var categoryName: String?
    public var draftSubtasks: [TaskDraftSubtask]
    public var voiceState: TaskVoiceCaptureState
    public var isSuggestingBreakdown: Bool

    private let voiceClient: any TaskVoiceCaptureClient
    private let calendar: Calendar
    private var voiceCaptureTask: Task<Void, Never>?
    private var activeSpeechTask: Task<String, Error>?

    public var canSave: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    public var categoryText: String {
        get { categoryName ?? "" }
        set {
            let trimmed = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
            categoryName = trimmed.isEmpty ? nil : newValue
        }
    }

    public var scheduledDateValue: Date {
        get { scheduledDate ?? calendar.startOfDay(for: Date()) }
        set { scheduledDate = newValue }
    }

    public init(
        editingTask: OrbitoaTask? = nil,
        defaultSection: TimeOfDaySection = .anytime,
        defaultDate: Date? = nil,
        voiceClient: any TaskVoiceCaptureClient = LiveTaskVoiceCaptureClient(),
        calendar: Calendar = .current
    ) {
        self.voiceClient = voiceClient
        self.calendar = calendar
        self.voiceState = .idle
        self.isSuggestingBreakdown = false

        if let editingTask {
            self.title = editingTask.title
            self.notes = editingTask.notes
            self.emoji = editingTask.emoji
            self.badgeColor = editingTask.badgeColor
            self.section = editingTask.section
            self.priority = editingTask.priority
            self.scheduledDate = editingTask.scheduledDate
            self.includeStartTime = editingTask.startTime != nil
            self.startTime = editingTask.startTime ?? Self.defaultStartTime(
                for: editingTask.section,
                on: editingTask.scheduledDate ?? Date(),
                calendar: calendar
            )
            self.durationMinutes = max(1, editingTask.durationMinutes)
            self.selectedListID = editingTask.listID
            self.categoryName = editingTask.categoryName
            self.draftSubtasks = editingTask.subtasks
                .sorted { $0.sortOrder < $1.sortOrder }
                .map { TaskDraftSubtask(id: $0.id, title: $0.title, isIncluded: true) }
        } else {
            self.title = ""
            self.notes = ""
            self.emoji = "✅"
            self.badgeColor = .lavender
            self.section = defaultSection
            self.priority = .medium
            let fallbackDate = defaultSection == .anytime ? nil : calendar.startOfDay(for: Date())
            self.scheduledDate = defaultDate ?? fallbackDate
            self.includeStartTime = false
            self.startTime = Self.defaultStartTime(
                for: defaultSection,
                on: defaultDate ?? Date(),
                calendar: calendar
            )
            self.durationMinutes = 30
            self.selectedListID = nil
            self.categoryName = nil
            self.draftSubtasks = []
        }
    }

    /// Generates neurodiversity-friendly micro-steps and appends non-duplicate draft subtasks.
    public func generateBreakdownSuggestions() {
        isSuggestingBreakdown = true
        defer { isSuggestingBreakdown = false }

        let suggestions = TaskBreakdownEngine.suggestSubtasks(forTitle: title, notes: notes)
        let existingNormalized = Set(
            draftSubtasks.map { $0.title.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
        )

        for step in suggestions {
            let normalized = step.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if !normalized.isEmpty, !existingNormalized.contains(normalized) {
                draftSubtasks.append(TaskDraftSubtask(title: step, isIncluded: true))
            }
        }
    }

    /// Appends a user-entered custom subtask when non-empty.
    public func addCustomSubtask(_ rawTitle: String) {
        let trimmed = rawTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        draftSubtasks.append(TaskDraftSubtask(title: trimmed, isIncluded: true))
    }

    /// Toggles inclusion of a draft subtask by its identifier.
    public func toggleDraftSubtask(_ id: UUID) {
        guard let index = draftSubtasks.firstIndex(where: { $0.id == id }) else { return }
        draftSubtasks[index].isIncluded.toggle()
    }

    /// Toggles inclusion of a specific draft subtask.
    public func toggleDraftSubtask(_ subtask: TaskDraftSubtask) {
        toggleDraftSubtask(subtask.id)
    }

    /// Removes a draft subtask by its identifier.
    public func removeDraftSubtask(_ id: UUID) {
        draftSubtasks.removeAll { $0.id == id }
    }

    /// Removes a specific draft subtask.
    public func removeDraftSubtask(_ subtask: TaskDraftSubtask) {
        removeDraftSubtask(subtask.id)
    }

    /// Updates emoji and pastel badge color based on the current task title.
    public func applyInferredVisualStyle() {
        let style = TaskBreakdownEngine.inferVisualStyle(forTitle: title)
        emoji = style.emoji
        badgeColor = style.color
    }

    /// Formats duration preset chips consistently (`15m`, `30m`, `45m`, `1h`, `90m`).
    public nonisolated static func presetLabel(for minutes: Int) -> String {
        if minutes == 60 {
            return "1h"
        }
        return "\(minutes)m"
    }

    /// Creates a new `OrbitoaTask` or updates an existing one in SwiftData along with included subtasks.
    @discardableResult
    public func saveTask(editing existingTask: OrbitoaTask? = nil, in context: ModelContext) throws -> OrbitoaTask {
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanTitle.isEmpty else {
            throw TaskComposerError.emptyTitle
        }

        let cleanNotes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanCategory = categoryName?.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedCategory = (cleanCategory?.isEmpty ?? true) ? nil : cleanCategory
        let clampedDuration = max(1, durationMinutes)

        let resolvedSchedule = resolveScheduleFields()
        let includedDrafts = draftSubtasks.filter {
            $0.isIncluded && !$0.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }

        if let existingTask {
            existingTask.title = cleanTitle
            existingTask.notes = cleanNotes
            existingTask.emoji = emoji
            existingTask.badgeColor = badgeColor
            existingTask.section = resolvedSchedule.section
            existingTask.priority = priority
            existingTask.scheduledDate = resolvedSchedule.scheduledDate
            existingTask.startTime = resolvedSchedule.startTime
            existingTask.durationMinutes = clampedDuration
            existingTask.listID = selectedListID
            existingTask.categoryName = resolvedCategory
            reconcileSubtasks(for: existingTask, with: includedDrafts, in: context)
            try context.save()
            return existingTask
        }

        let newTask = OrbitoaTask(
            title: cleanTitle,
            notes: cleanNotes,
            emoji: emoji,
            badgeColor: badgeColor,
            section: resolvedSchedule.section,
            priority: priority,
            scheduledDate: resolvedSchedule.scheduledDate,
            startTime: resolvedSchedule.startTime,
            durationMinutes: clampedDuration,
            listID: selectedListID,
            categoryName: resolvedCategory
        )
        context.insert(newTask)

        for (index, draft) in includedDrafts.enumerated() {
            let subtaskTitle = draft.title.trimmingCharacters(in: .whitespacesAndNewlines)
            let subtask = SubTask(title: subtaskTitle, isCompleted: false, sortOrder: index)
            context.insert(subtask)
            newTask.subtasks.append(subtask)
        }

        try context.save()
        return newTask
    }
}

public extension TaskComposerViewModel {
    /// Parses a natural-language transcript and populates matching task attributes.
    func applyVoiceTranscript(_ transcript: String) {
        let parsed = TaskBreakdownEngine.parseVoiceTranscript(transcript)
        if !parsed.title.isEmpty {
            title = parsed.title
            emoji = parsed.emoji
            badgeColor = parsed.badgeColor
        }
        section = parsed.section
        durationMinutes = max(1, parsed.durationMinutes)

        if let hour = parsed.suggestedHour {
            includeStartTime = true
            let baseDate = scheduledDate ?? calendar.startOfDay(for: Date())
            scheduledDate = baseDate
            startTime = calendar.date(
                bySettingHour: hour,
                minute: parsed.suggestedMinute ?? 0,
                second: 0,
                of: baseDate
            ) ?? startTime
        } else if parsed.section != .anytime, scheduledDate == nil {
            scheduledDate = calendar.startOfDay(for: Date())
        }
    }

    /// Launches voice capture in a tracked task so view dismissal can cancel in-flight work.
    func beginVoiceCapture() {
        guard voiceState != .listening, voiceCaptureTask == nil else { return }
        voiceCaptureTask = Task { [weak self] in
            guard let self else { return }
            await self.startVoiceCapture()
            if !Task.isCancelled {
                self.voiceCaptureTask = nil
            }
        }
    }

    /// Cancels any active voice capture task and resets listening state cleanly.
    func cancelVoiceCapture() {
        voiceCaptureTask?.cancel()
        voiceCaptureTask = nil
        activeSpeechTask?.cancel()
        activeSpeechTask = nil
        if voiceState == .listening {
            voiceState = .idle
        }
    }

    /// Requests speech/microphone authorization and captures a spoken task transcript.
    func startVoiceCapture() async {
        guard voiceState != .listening else { return }
        guard !Task.isCancelled else {
            voiceState = .idle
            return
        }
        voiceState = .listening

        let speechTask = makeVoiceSpeechTask()
        activeSpeechTask = speechTask
        defer {
            if activeSpeechTask == speechTask {
                activeSpeechTask = nil
            }
        }

        do {
            let transcript = try await withTaskCancellationHandler {
                try await speechTask.value
            } onCancel: {
                speechTask.cancel()
            }
            try Task.checkCancellation()
            applyCapturedTranscript(transcript)
        } catch {
            handleVoiceCaptureFailure(error, speechCancelled: speechTask.isCancelled)
        }
    }
}

private extension TaskComposerViewModel {
    struct ResolvedSchedule {
        let section: TimeOfDaySection
        let scheduledDate: Date?
        let startTime: Date?
    }

    func makeVoiceSpeechTask() -> Task<String, Error> {
        Task<String, Error> { [voiceClient] in
            let authorized = await voiceClient.requestAuthorization()
            try Task.checkCancellation()
            guard authorized else {
                throw TaskVoiceCaptureError.notAuthorized
            }
            return try await voiceClient.captureSampleTranscript()
        }
    }

    func applyCapturedTranscript(_ transcript: String) {
        let trimmed = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            voiceState = .failed(TaskVoiceCaptureError.emptyTranscript.localizedDescription)
            return
        }
        applyVoiceTranscript(trimmed)
        voiceState = .finished(trimmed)
    }

    func handleVoiceCaptureFailure(_ error: Error, speechCancelled: Bool) {
        if error is CancellationError || Task.isCancelled || speechCancelled {
            voiceState = .idle
            return
        }
        if let captureError = error as? TaskVoiceCaptureError, captureError == .notAuthorized {
            voiceState = .denied
            return
        }
        voiceState = .failed(error.localizedDescription)
    }

    static func defaultStartTime(
        for section: TimeOfDaySection,
        on date: Date,
        calendar: Calendar
    ) -> Date {
        let hour = section.defaultStartHour ?? 9
        return calendar.date(bySettingHour: hour, minute: 0, second: 0, of: date) ?? date
    }

    func resolveScheduleFields() -> ResolvedSchedule {
        if includeStartTime {
            let baseDate = scheduledDate ?? calendar.startOfDay(for: Date())
            let hour = calendar.component(.hour, from: startTime)
            let minute = calendar.component(.minute, from: startTime)
            let combinedStart = calendar.date(
                bySettingHour: hour,
                minute: minute,
                second: 0,
                of: baseDate
            ) ?? startTime
            let resolvedSection = section == .anytime
                ? TimeOfDaySection.section(forHour: hour)
                : section
            return ResolvedSchedule(
                section: resolvedSection,
                scheduledDate: baseDate,
                startTime: combinedStart
            )
        }

        let resolvedDate: Date? = if section == .anytime {
            scheduledDate
        } else {
            scheduledDate ?? calendar.startOfDay(for: Date())
        }
        return ResolvedSchedule(section: section, scheduledDate: resolvedDate, startTime: nil)
    }

    func reconcileSubtasks(
        for task: OrbitoaTask,
        with includedDrafts: [TaskDraftSubtask],
        in context: ModelContext
    ) {
        let existingByID = Dictionary(
            task.subtasks.map { ($0.id, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        let retainedIDs = Set(includedDrafts.map(\.id))

        for oldSubtask in task.subtasks where !retainedIDs.contains(oldSubtask.id) {
            context.delete(oldSubtask)
        }

        var updatedList: [SubTask] = []
        for (index, draft) in includedDrafts.enumerated() {
            let subtaskTitle = draft.title.trimmingCharacters(in: .whitespacesAndNewlines)
            if let retained = existingByID[draft.id] {
                retained.title = subtaskTitle
                retained.sortOrder = index
                retained.parentTask = task
                updatedList.append(retained)
            } else {
                let inserted = SubTask(
                    id: draft.id,
                    title: subtaskTitle,
                    isCompleted: false,
                    sortOrder: index
                )
                context.insert(inserted)
                inserted.parentTask = task
                updatedList.append(inserted)
            }
        }
        task.subtasks = updatedList
    }
}
