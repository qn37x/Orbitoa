import Foundation
import Observation
import SwiftData

/// Draft checklist item managed inside `TaskComposerViewModel` prior to persistence.
public struct TaskDraftSubtask: Identifiable, Equatable, Hashable, Sendable {
    public let id: UUID
    public var title: String
    public var isIncluded: Bool

    public init(id: UUID = UUID(), title: String, isIncluded: Bool = true) {
        self.id = id
        self.title = title
        self.isIncluded = isIncluded
    }
}

/// Presentation mode for `TaskComposerView` (unscheduled To-do vs Calendar-scheduled task).
public enum TaskComposerMode: String, Equatable, Hashable, Sendable {
    case todo
    case calendar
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

/// Observable state and business logic for creating or editing a `NebliiTask`.
@Observable
@MainActor
public final class TaskComposerViewModel {
    public nonisolated static let durationPresets: [Int] = [15, 30, 45, 60, 90]

    public var title: String
    public var notes: String
    public var emoji: String
    public var badgeColor: NebliiBadgeColor
    public var section: TimeOfDaySection
    public var priority: TaskPriority
    public var scheduledDate: Date?
    public var includeStartTime: Bool
    public var isAllDay: Bool
    public var startTime: Date
    public var durationMinutes: Int
    public var repeatRule: TaskRepeatRule
    public var hasAlarm: Bool
    public var travelTimeMinutes: Int
    public var selectedListID: UUID?
    public var categoryName: String?
    public var draftSubtasks: [TaskDraftSubtask]
    public var voiceState: TaskVoiceCaptureState
    public var isSuggestingBreakdown: Bool
    public var breakdownFeedbackMessage: String?

    private let voiceClient: any TaskVoiceCaptureClient
    private let calendar: Calendar
    @ObservationIgnored private let voiceCaptureTaskBox = NebliiTaskBox<Void, Never>()
    @ObservationIgnored private let activeSpeechTaskBox = NebliiTaskBox<String, Error>()
    private var voiceCaptureTask: Task<Void, Never>? {
        get { voiceCaptureTaskBox.current }
        set { voiceCaptureTaskBox.current = newValue }
    }
    private var activeSpeechTask: Task<String, Error>? {
        get { activeSpeechTaskBox.current }
        set { activeSpeechTaskBox.current = newValue }
    }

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
        set { scheduledDate = calendar.startOfDay(for: newValue) }
    }

    public init(
        editingTask: NebliiTask? = nil,
        defaultSection: TimeOfDaySection = .anytime,
        defaultDate: Date? = nil,
        voiceClient: any TaskVoiceCaptureClient = LiveTaskVoiceCaptureClient(),
        calendar: Calendar = .current
    ) {
        self.voiceClient = voiceClient
        self.calendar = calendar
        self.voiceState = .idle
        self.isSuggestingBreakdown = false
        self.breakdownFeedbackMessage = nil

        if let editingTask {
            self.title = editingTask.title
            self.notes = editingTask.notes
            self.emoji = editingTask.emoji
            self.badgeColor = editingTask.badgeColor
            self.section = editingTask.section
            self.priority = editingTask.priority
            self.scheduledDate = editingTask.scheduledDate
            self.includeStartTime = editingTask.startTime != nil
            self.isAllDay = false
            self.startTime = editingTask.startTime ?? Self.defaultStartTime(
                for: editingTask.section,
                on: editingTask.scheduledDate ?? Date(),
                calendar: calendar
            )
            self.durationMinutes = max(1, editingTask.durationMinutes)
            self.repeatRule = editingTask.repeatRule
            self.hasAlarm = editingTask.hasAlarm
            self.travelTimeMinutes = editingTask.travelTimeMinutes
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
            self.isAllDay = false
            self.startTime = Self.defaultStartTime(
                for: defaultSection,
                on: defaultDate ?? Date(),
                calendar: calendar
            )
            self.durationMinutes = 30
            self.repeatRule = .none
            self.hasAlarm = false
            self.travelTimeMinutes = 0
            self.selectedListID = nil
            self.categoryName = nil
            self.draftSubtasks = []
        }
    }

    public func generateBreakdownSuggestions() {
        isSuggestingBreakdown = true
        breakdownFeedbackMessage = nil
        defer { isSuggestingBreakdown = false }
        let suggestions = TaskBreakdownEngine.suggestSubtasks(forTitle: title, notes: notes)
        let addedCount = appendUniqueSubtasks(suggestions)
        if addedCount == 0 {
            breakdownFeedbackMessage = "No additional steps needed for this task."
        }
    }

    /// Generates relevant-only subtasks using the on-device AI engine, adding nothing if none apply.
    public func generateAISubtaskSuggestions(
        listName: String? = nil,
        engine: NebliiTaskSuggestionEngine = .shared
    ) async {
        guard !isSuggestingBreakdown else { return }
        isSuggestingBreakdown = true
        breakdownFeedbackMessage = nil
        defer { isSuggestingBreakdown = false }

        let context = NebliiSubtaskSuggestionContext(
            title: title,
            notes: notes,
            listName: listName,
            existingSubtasks: draftSubtasks.map(\.title)
        )
        let suggestions = await engine.suggestSubtasks(for: context)
        guard !Task.isCancelled else { return }
        let addedCount = appendUniqueSubtasks(suggestions)
        if addedCount == 0 {
            breakdownFeedbackMessage = "No additional steps needed for this task."
        }
    }

    private func appendUniqueSubtasks(_ suggestions: [String]) -> Int {
        var existingNormalized = Set(
            draftSubtasks.map { $0.title.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
        )
        var added = 0
        for step in suggestions {
            let trimmed = step.trimmingCharacters(in: .whitespacesAndNewlines)
            let normalized = trimmed.lowercased()
            if !normalized.isEmpty, existingNormalized.insert(normalized).inserted {
                draftSubtasks.append(TaskDraftSubtask(title: trimmed, isIncluded: true))
                added += 1
            }
        }
        return added
    }

    public func addCustomSubtask(_ rawTitle: String) {
        let trimmed = rawTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        draftSubtasks.append(TaskDraftSubtask(title: trimmed, isIncluded: true))
    }

    public func toggleDraftSubtask(_ id: UUID) {
        guard let index = draftSubtasks.firstIndex(where: { $0.id == id }) else { return }
        draftSubtasks[index].isIncluded.toggle()
    }

    public func toggleDraftSubtask(_ subtask: TaskDraftSubtask) { toggleDraftSubtask(subtask.id) }

    public func removeDraftSubtask(_ id: UUID) {
        draftSubtasks.removeAll { $0.id == id }
    }

    public func removeDraftSubtask(_ subtask: TaskDraftSubtask) { removeDraftSubtask(subtask.id) }

    public func applyInferredVisualStyle() {
        let style = TaskBreakdownEngine.inferVisualStyle(forTitle: title)
        emoji = style.emoji
        badgeColor = style.color
    }

    /// Formats duration labels consistently (`15m`, `30m`, `1h`, `1h 30m`).
    public nonisolated static func presetLabel(for minutes: Int) -> String {
        let clamped = max(1, minutes)
        if clamped == 60 { return "1h" }
        if clamped > 60 && clamped % 60 == 0 { return "\(clamped / 60)h" }
        if clamped > 60 && clamped != 90 { return "\(clamped / 60)h \(clamped % 60)m" }
        return "\(clamped)m"
    }

    /// Creates a new `NebliiTask` or updates an existing one in SwiftData along with included subtasks.
    @discardableResult
    public func saveTask(editing existingTask: NebliiTask? = nil, in context: ModelContext) throws -> NebliiTask {
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanTitle.isEmpty else { throw TaskComposerError.emptyTitle }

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
            existingTask.repeatRule = repeatRule
            existingTask.hasAlarm = hasAlarm
            existingTask.travelTimeMinutes = max(0, travelTimeMinutes)
            existingTask.listID = selectedListID
            existingTask.categoryName = resolvedCategory
            reconcileSubtasks(for: existingTask, with: includedDrafts, in: context)
            try context.save()
            return existingTask
        }

        let newTask = NebliiTask(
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
            categoryName: resolvedCategory,
            repeatRule: repeatRule,
            hasAlarm: hasAlarm,
            travelTimeMinutes: max(0, travelTimeMinutes)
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

    func beginVoiceCapture() {
        guard voiceState != .listening, voiceCaptureTask == nil else { return }
        voiceCaptureTask = Task { [weak self] in
            guard let self else { return }
            await self.startVoiceCapture()
            if !Task.isCancelled { self.voiceCaptureTask = nil }
        }
    }

    func cancelVoiceCapture() {
        voiceCaptureTask?.cancel()
        voiceCaptureTask = nil
        activeSpeechTask?.cancel()
        activeSpeechTask = nil
        if voiceState == .listening { voiceState = .idle }
    }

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
            if activeSpeechTask == speechTask { activeSpeechTask = nil }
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
            guard authorized else { throw TaskVoiceCaptureError.notAuthorized }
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

    static func defaultStartTime(for section: TimeOfDaySection, on date: Date, calendar: Calendar) -> Date {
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
            let resolvedSection = section == .anytime ? TimeOfDaySection.section(forHour: hour) : section
            return ResolvedSchedule(section: resolvedSection, scheduledDate: baseDate, startTime: combinedStart)
        }
        let resolvedDate: Date? = section == .anytime
            ? scheduledDate
            : (scheduledDate ?? calendar.startOfDay(for: Date()))
        return ResolvedSchedule(section: section, scheduledDate: resolvedDate, startTime: nil)
    }

    func reconcileSubtasks(
        for task: NebliiTask,
        with includedDrafts: [TaskDraftSubtask],
        in context: ModelContext
    ) {
        let existingByID = Dictionary(task.subtasks.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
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
                let inserted = SubTask(id: draft.id, title: subtaskTitle, isCompleted: false, sortOrder: index)
                context.insert(inserted)
                inserted.parentTask = task
                updatedList.append(inserted)
            }
        }
        task.subtasks = updatedList
    }
}
