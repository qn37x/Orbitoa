import Foundation
import Observation
import SwiftData

/// Observable coordinator managing Yolloa AI chat turns, voice capture, and SwiftData scheduling.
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
    public let quickPrompts: [AICompanionQuickPrompt]
    public let gemmaService: GemmaCompanionService
    public internal(set) var chatHistoryStore: ChatHistoryStore?
    public internal(set) var activeSessionID: UUID?
    public internal(set) var chatSessions: [YolloaChatSession] = []

    let voiceClient: any TaskVoiceCaptureClient
    let sharedDefaults: YolloaSharedDefaults
    let calendar: Calendar
    var voiceCaptureTask: Task<Void, Never>?
    var activeSpeechTask: Task<String, Error>?
    var activeSession: YolloaChatSession?
    var sessionGeneration: Int = 0

    public var canSendDraft: Bool {
        !isThinking && !draftText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    public var canSendCurrentInput: Bool {
        !isThinking && (
            !draftText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                || gemmaService.hasPendingMedia
        )
    }

    public init(
        voiceClient: any TaskVoiceCaptureClient = LiveTaskVoiceCaptureClient(),
        sharedDefaults: YolloaSharedDefaults = YolloaSharedDefaults(),
        calendar: Calendar = .current,
        quickPrompts: [AICompanionQuickPrompt] = AICompanionQuickPrompt.defaultPrompts,
        gemmaService: GemmaCompanionService? = nil,
        store: ChatHistoryStore? = nil
    ) {
        self.voiceClient = voiceClient
        self.sharedDefaults = sharedDefaults
        self.calendar = calendar
        self.quickPrompts = quickPrompts
        self.gemmaService = gemmaService ?? GemmaCompanionService()
        self.messages = [Self.makeWelcomeMessage()]
        self.draftText = ""
        self.orbMood = .waving
        self.isThinking = false
        self.isListeningVoice = false
        self.voiceErrorMessage = nil
        self.statusMessage = nil
        if let store {
            bindChatHistoryStore(store)
        }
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
        persistUpdatedMessage(messages[messageIndex])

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

        guard insertedCount > 0 else {
            return 0
        }

        persistUpdatedMessage(messages[messageIndex])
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
            persistUpdatedMessage(messages[index])
        }
        return updatedCount
    }

    /// Clears persisted messages in the active session, resets the transcript, and resets engine context.
    public func clearConversation() {
        sessionGeneration += 1
        cancelVoiceCapture()
        gemmaService.cancelActiveRecording()
        gemmaService.clearPendingMedia()
        if let store = chatHistoryStore, let session = activeSession {
            store.clearMessages(in: session)
            chatSessions = store.fetchSessions()
        }
        messages = [Self.makeWelcomeMessage()]
        draftText = ""
        orbMood = .waving
        isThinking = false
        voiceErrorMessage = nil
        statusMessage = nil
        Task { await gemmaService.resetConversation() }
    }
}

public extension AICompanionViewModel {
    /// Submits text and any attached image/audio to Yolloa on-device AI when ready, or falls back deterministically.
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
            } else {
                statusMessage = "Get Yolloa ready above so I can listen to voice notes and view your photos."
            }
            return
        }

        draftText = ""
        voiceErrorMessage = nil
        statusMessage = nil
        let userLabel = makeMultimodalUserLabel(trimmedText: trimmed)
        let turnGeneration = sessionGeneration
        let userMessage = AICompanionMessage(role: .user, text: userLabel, timestamp: referenceDate)
        messages.append(userMessage)
        persistAppendedMessage(userMessage)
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
            guard sessionGeneration == turnGeneration else { return }
            let cleanedReply = response.replyText.trimmingCharacters(in: .whitespacesAndNewlines)
            let replyText = cleanedReply.isEmpty ? "Yolloa updated your tasks." : response.replyText
            let assistantMessage = AICompanionMessage(role: .assistant, text: replyText, timestamp: referenceDate)
            messages.append(assistantMessage)
            persistAppendedMessage(assistantMessage)
            isThinking = false
            orbMood = .happy
            statusMessage = "Yolloa updated your plan"
        } catch {
            guard sessionGeneration == turnGeneration else { return }
            isThinking = false
            orbMood = .idle
            if error is GemmaPlannerEngineError || error is ModelDownloadError || error is GemmaTaskToolError {
                voiceErrorMessage = error.localizedDescription
            } else {
                voiceErrorMessage = "Yolloa couldn't wake up. Please try again."
            }
        }
    }
}

extension AICompanionViewModel {
    static func makeWelcomeMessage(at date: Date = Date()) -> AICompanionMessage {
        let greeting = "Hi, I'm Yolloa AI. Drop a messy brain dump, ask me to break down a task, "
            + "or tell me if you're behind schedule."
        return AICompanionMessage(
            role: .assistant,
            text: greeting,
            timestamp: date
        )
    }
}

private extension AICompanionViewModel {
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
        persistAppendedMessage(userMessage)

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
        persistAppendedMessage(replyMessage)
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
}
