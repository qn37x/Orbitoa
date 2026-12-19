import Foundation
import Observation
import SwiftData

/// Observable coordinator managing Orbitoa AI chat turns, voice capture, history, and SwiftData scheduling.
@Observable
@MainActor
public final class AICompanionViewModel {
    public var messages: [AICompanionMessage]
    public var draftText: String
    public var orbMood: YolloaOrbMood
    public var isThinking: Bool
    public var isListeningVoice: Bool
    public var voiceErrorMessage: String?
    public var statusMessage: String?
    public var selectedSpeechLocale: AICompanionSpeechLocale
    public var activeSessionID: UUID?
    public let quickPrompts: [AICompanionQuickPrompt]
    public let gemmaService: GemmaCompanionService

    private let voiceClient: any TaskVoiceCaptureClient
    private let sharedDefaults: YolloaSharedDefaults
    private let calendar: Calendar
    private var voiceCaptureTask: Task<Void, Never>?
    private var activeSpeechTask: Task<String, Error>?

    public var hasNonEmptyDraft: Bool {
        !draftText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    public var canSendDraft: Bool {
        !isThinking && hasNonEmptyDraft
    }

    public var canSendCurrentInput: Bool {
        !isThinking && (hasNonEmptyDraft || gemmaService.hasPendingMedia)
    }

    public init(
        voiceClient: any TaskVoiceCaptureClient = LiveTaskVoiceCaptureClient(),
        sharedDefaults: YolloaSharedDefaults = YolloaSharedDefaults(),
        calendar: Calendar = .current,
        quickPrompts: [AICompanionQuickPrompt] = AICompanionQuickPrompt.defaultPrompts,
        gemmaService: GemmaCompanionService? = nil,
        selectedSpeechLocale: AICompanionSpeechLocale = .english
    ) {
        self.voiceClient = voiceClient
        self.sharedDefaults = sharedDefaults
        self.calendar = calendar
        self.quickPrompts = quickPrompts
        self.gemmaService = gemmaService ?? GemmaCompanionService()
        self.messages = []
        self.draftText = ""
        self.orbMood = .welcoming
        self.isThinking = false
        self.isListeningVoice = false
        self.voiceErrorMessage = nil
        self.statusMessage = nil
        self.selectedSpeechLocale = selectedSpeechLocale
        self.activeSessionID = nil
    }

    /// Submits the current `draftText` as a brain dump or request and appends AI proposals.
    public func sendDraft(existingTasks: [YolloaTask], referenceDate: Date = Date()) {
        let trimmed = draftText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !isThinking else {
            return
        }
        draftText = ""
        submitPromptText(trimmed, existingTasks: existingTasks, referenceDate: referenceDate)
    }

    /// Submits a quick-prompt pill directly into the conversation.
    public func sendQuickPrompt(
        _ prompt: AICompanionQuickPrompt,
        existingTasks: [YolloaTask],
        referenceDate: Date = Date()
    ) {
        guard !isThinking else { return }
        submitPromptText(prompt.promptText, existingTasks: existingTasks, referenceDate: referenceDate)
    }

    /// Inserts a single proposed task (and its subtasks) into SwiftData and marks it accepted.
    @discardableResult
    public func acceptProposal(
        messageID: UUID,
        proposalID: UUID,
        in context: ModelContext
    ) -> YolloaTask? {
        guard let messageIndex = messages.firstIndex(where: { $0.id == messageID }),
              let proposalIndex = messages[messageIndex].proposals.firstIndex(where: {
                  $0.id == proposalID && !$0.isAccepted
              }) else {
            return nil
        }

        let proposal = messages[messageIndex].proposals[proposalIndex]
        let createdTask = insertTask(from: proposal, in: context)
        messages[messageIndex].proposals[proposalIndex].isAccepted = true

        incrementBrainDumperTrophy(by: 1, in: context)
        persistAndSync(
            context: context,
            syncDay: proposal.suggestedStartTime ?? Date(),
            successText: "Added \"\(proposal.title)\" to your day"
        )
        orbMood = .happy
        return createdTask
    }

    /// Inserts all unaccepted proposals in `messageID` into SwiftData and returns the count added.
    @discardableResult
    public func acceptAllProposals(in messageID: UUID, in context: ModelContext) -> Int {
        guard let messageIndex = messages.firstIndex(where: { $0.id == messageID }) else {
            return 0
        }

        var insertedCount = 0
        var syncDay: Date?
        for proposalIndex in messages[messageIndex].proposals.indices {
            let proposal = messages[messageIndex].proposals[proposalIndex]
            guard !proposal.isAccepted else { continue }
            _ = insertTask(from: proposal, in: context)
            messages[messageIndex].proposals[proposalIndex].isAccepted = true
            insertedCount += 1
            if syncDay == nil {
                syncDay = proposal.suggestedStartTime
            }
        }

        guard insertedCount > 0 else { return 0 }

        incrementBrainDumperTrophy(by: insertedCount, in: context)
        let noun = insertedCount == 1 ? "task" : "tasks"
        persistAndSync(
            context: context,
            syncDay: syncDay ?? Date(),
            successText: "Added \(insertedCount) \(noun) to Today"
        )
        orbMood = .happy
        return insertedCount
    }

    /// Re-packs incomplete scheduled tasks from `anchor` forward and persists updates.
    @discardableResult
    public func applyReshuffle(
        tasks: [YolloaTask],
        anchor: Date = Date(),
        in context: ModelContext
    ) -> Int {
        let slots = TodayReshuffleEngine.computeReshuffleSlots(
            for: tasks,
            startingAt: anchor,
            bufferMinutes: AICompanionPlannerEngine.defaultBufferMinutes,
            dayEndHour: AICompanionPlannerEngine.defaultDayEndHour,
            calendar: calendar
        )
        let taskByID = Dictionary(
            tasks.map { ($0.id, $0) },
            uniquingKeysWith: { first, _ in first }
        )

        var updatedCount = 0
        for slot in slots {
            guard let task = taskByID[slot.taskID] else { continue }
            let dayStart = calendar.startOfDay(for: slot.newStartTime)
            task.reschedule(to: dayStart, startTime: slot.newStartTime, section: slot.newSection)
            updatedCount += 1
        }

        guard updatedCount > 0 else {
            statusMessage = "No remaining timed tasks to reshuffle"
            return 0
        }

        let noun = updatedCount == 1 ? "task" : "tasks"
        persistAndSync(
            context: context,
            syncDay: anchor,
            successText: "Reshuffled \(updatedCount) \(noun) gently"
        )
        orbMood = .happy
        return updatedCount
    }

    /// Applies reshuffle for a specific chat action card and marks the action applied.
    @discardableResult
    public func applyReshuffleAction(
        messageID: UUID,
        tasks: [YolloaTask],
        anchor: Date = Date(),
        in context: ModelContext
    ) -> Int {
        let updatedCount = applyReshuffle(tasks: tasks, anchor: anchor, in: context)
        if let index = messages.firstIndex(where: { $0.id == messageID }),
           case .reshuffleDay(let slots, _) = messages[index].suggestedAction {
            messages[index].suggestedAction = .reshuffleDay(slots: slots, isApplied: true)
        }
        return updatedCount
    }

    /// Clears draft text without resetting the active conversation thread.
    public func resetDraft() {
        draftText = ""
        voiceErrorMessage = nil
    }

    /// Resets the conversation to the idle landing state and clears transient alerts.
    public func clearConversation() {
        cancelVoiceCapture()
        gemmaService.cancelActiveRecording()
        gemmaService.clearPendingMedia()
        messages = []
        activeSessionID = nil
        draftText = ""
        orbMood = .welcoming
        isThinking = false
        voiceErrorMessage = nil
        statusMessage = nil
        Task { await gemmaService.resetConversation() }
    }
}

public extension AICompanionViewModel {
    /// Submits text and any attached image/audio to on-device AI when ready, or falls back deterministically.
    func submitMultimodalTurn(
        existingTasks: [YolloaTask],
        in context: ModelContext,
        referenceDate: Date = Date()
    ) async {
        guard !isThinking else { return }
        let trimmed = draftText.trimmingCharacters(in: .whitespacesAndNewlines)
        let hasMedia = gemmaService.hasPendingMedia
        guard !trimmed.isEmpty || hasMedia else { return }

        guard gemmaService.isModelReady else {
            if !hasMedia {
                sendDraft(existingTasks: existingTasks, referenceDate: referenceDate)
                _ = saveCurrentSession(in: context, updatedAt: referenceDate)
            } else {
                statusMessage = "Get Yolloa ready above so I can listen to voice notes and view your photos."
            }
            return
        }

        draftText = ""
        voiceErrorMessage = nil
        statusMessage = nil
        let userLabel = makeMultimodalUserLabel(trimmedText: trimmed)
        messages.append(AICompanionMessage(role: .user, text: userLabel, timestamp: referenceDate))
        isThinking = true
        orbMood = .thinking

        do {
            let response = try await gemmaService.sendTurn(
                text: trimmed,
                modelContext: context,
                sharedDefaults: sharedDefaults,
                calendar: calendar,
                referenceDate: referenceDate
            )
            let cleanedReply = response.replyText.trimmingCharacters(in: .whitespacesAndNewlines)
            let replyText = cleanedReply.isEmpty ? "Yolloa updated your tasks." : response.replyText
            messages.append(AICompanionMessage(role: .assistant, text: replyText, timestamp: referenceDate))
            isThinking = false
            orbMood = .happy
            statusMessage = "Yolloa updated your plan"
            _ = saveCurrentSession(in: context, updatedAt: referenceDate)
        } catch {
            isThinking = false
            orbMood = .idle
            if error is GemmaPlannerEngineError || error is ModelDownloadError || error is GemmaTaskToolError {
                voiceErrorMessage = error.localizedDescription
            } else {
                voiceErrorMessage = "Yolloa couldn't wake up. Please try again."
            }
        }
    }

    /// Launches voice capture in a tracked task so view dismissal can cancel cleanly.
    func beginVoiceCapture() {
        guard !isListeningVoice, voiceCaptureTask == nil else { return }
        voiceCaptureTask = Task { [weak self] in
            guard let self else { return }
            await self.startVoiceCapture()
            if !Task.isCancelled {
                self.voiceCaptureTask = nil
            }
        }
    }

    /// Stops live voice capture while preserving any transcribed `draftText` for review/edit.
    func stopVoiceCaptureKeepingDraft() {
        voiceCaptureTask?.cancel()
        voiceCaptureTask = nil
        activeSpeechTask?.cancel()
        activeSpeechTask = nil
        if isListeningVoice {
            isListeningVoice = false
            orbMood = hasNonEmptyDraft ? .listening : .welcoming
        }
    }

    /// Cancels any active voice capture task and resets listening indicators.
    func cancelVoiceCapture() {
        voiceCaptureTask?.cancel()
        voiceCaptureTask = nil
        activeSpeechTask?.cancel()
        activeSpeechTask = nil
        if isListeningVoice {
            isListeningVoice = false
            orbMood = .idle
        }
    }

    /// Requests permission and captures spoken brain-dump text into `draftText`.
    func startVoiceCapture() async {
        guard !isListeningVoice else { return }
        guard !Task.isCancelled else {
            isListeningVoice = false
            return
        }

        isListeningVoice = true
        voiceErrorMessage = nil
        orbMood = .listening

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
            guard activeSpeechTask == nil || activeSpeechTask == speechTask else { return }
            applyCapturedTranscript(transcript)
        } catch {
            guard activeSpeechTask == nil || activeSpeechTask == speechTask else { return }
            handleVoiceError(error, speechCancelled: speechTask.isCancelled)
        }
    }
}

private extension AICompanionViewModel {
    func makeMultimodalUserLabel(trimmedText: String) -> String {
        if !trimmedText.isEmpty { return trimmedText }
        let hasImage = gemmaService.attachedImage != nil
        let hasAudio = !gemmaService.attachedAudioClips.isEmpty
        if hasImage && hasAudio {
            return "Attached photo & voice note (\(gemmaService.attachedAudioDurationSeconds)s)"
        }
        if hasAudio {
            return "Voice note (\(gemmaService.attachedAudioDurationSeconds)s)"
        }
        return "Attached photo"
    }

    func submitPromptText(
        _ promptText: String,
        existingTasks: [YolloaTask],
        referenceDate: Date
    ) {
        voiceErrorMessage = nil
        statusMessage = nil

        let userMessage = AICompanionMessage(
            role: .user,
            text: promptText,
            timestamp: referenceDate
        )
        messages.append(userMessage)

        isThinking = true
        orbMood = .thinking

        let plan = AICompanionPlannerEngine.buildSchedulePlan(
            from: promptText,
            referenceDate: referenceDate,
            existingTasks: existingTasks,
            calendar: calendar
        )

        let replyMessage = AICompanionMessage(
            role: .assistant,
            text: plan.replyText,
            timestamp: referenceDate,
            proposals: plan.proposals,
            suggestedAction: plan.suggestedAction
        )
        messages.append(replyMessage)
        isThinking = false
        orbMood = plan.orbMood
    }

    func insertTask(from proposal: AICompanionProposedTask, in context: ModelContext) -> YolloaTask {
        let scheduledDay = proposal.suggestedStartTime.map { calendar.startOfDay(for: $0) }
        let task = YolloaTask(
            title: proposal.title,
            emoji: proposal.emoji,
            badgeColor: proposal.badgeColor,
            section: proposal.section,
            scheduledDate: scheduledDay,
            startTime: proposal.suggestedStartTime,
            durationMinutes: proposal.durationMinutes
        )
        context.insert(task)

        for (index, step) in proposal.subtasks.enumerated() {
            let cleanStep = step.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !cleanStep.isEmpty else { continue }
            let subtask = SubTask(title: cleanStep, isCompleted: false, sortOrder: index)
            context.insert(subtask)
            task.subtasks.append(subtask)
        }
        return task
    }

    func incrementBrainDumperTrophy(by amount: Int, in context: ModelContext) {
        guard amount > 0 else { return }
        let trophies = (try? context.fetch(FetchDescriptor<TrophyRecord>())) ?? []
        if let trophy = trophies.first(where: { $0.kind == .brainDumper }) {
            trophy.incrementProgress(by: amount)
        } else {
            let trophy = TrophyRecord(kind: .brainDumper, progressCount: 0, isUnlocked: false)
            context.insert(trophy)
            trophy.incrementProgress(by: amount)
        }
    }

    func persistAndSync(context: ModelContext, syncDay: Date, successText: String) {
        do {
            try context.save()
            syncWidgetSnapshots(in: context, forDay: syncDay)
            statusMessage = successText
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    func syncWidgetSnapshots(in context: ModelContext, forDay day: Date) {
        let allTasks = (try? context.fetch(FetchDescriptor<YolloaTask>())) ?? []
        let filtered = TodayReshuffleEngine.filterTasks(
            allTasks,
            forDay: day,
            includeAnytime: true,
            calendar: calendar
        )
        let sorted = TodayReshuffleEngine.sortTasks(filtered, by: .chronological)
        sharedDefaults.saveWidgetTasks(sorted.map { WidgetTaskSnapshot(task: $0) })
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
        isListeningVoice = false
        guard !trimmed.isEmpty else {
            voiceErrorMessage = TaskVoiceCaptureError.emptyTranscript.localizedDescription
            orbMood = .idle
            return
        }

        let current = draftText.trimmingCharacters(in: .whitespacesAndNewlines)
        draftText = current.isEmpty ? trimmed : "\(current), \(trimmed)"
        orbMood = .happy
    }

    func handleVoiceError(_ error: Error, speechCancelled: Bool) {
        isListeningVoice = false
        if error is CancellationError || Task.isCancelled || speechCancelled {
            orbMood = .idle
            return
        }
        voiceErrorMessage = error.localizedDescription
        orbMood = .idle
    }
}
