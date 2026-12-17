import Foundation
import Observation
import SwiftData

/// Observable coordinator managing Orbitoa AI chat turns, voice capture, and SwiftData scheduling.
@Observable
@MainActor
public final class AICompanionViewModel {
    public var messages: [AICompanionMessage]
    public var draftText: String
    public var orbMood: OrbitoaOrbMood
    public var isThinking: Bool
    public var isListeningVoice: Bool
    public var voiceErrorMessage: String?
    public var statusMessage: String?
    public let quickPrompts: [AICompanionQuickPrompt]
    public let gemmaService: GemmaCompanionService
    public internal(set) var chatHistoryStore: ChatHistoryStore?
    public internal(set) var activeSessionID: UUID?
    public internal(set) var chatSessions: [OrbitoaChatSession] = []

    let voiceClient: any TaskVoiceCaptureClient
    let sharedDefaults: OrbitoaSharedDefaults
    let calendar: Calendar
    var voiceCaptureTask: Task<Void, Never>?
    var activeSpeechTask: Task<String, Error>?
    var activeSession: OrbitoaChatSession?
    var sessionGeneration: Int = 0

    public var canSendDraft: Bool {
        !isThinking && !draftText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    public var canSendCurrentInput: Bool {
        !isThinking && (
            !draftText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                || gemmaService.hasPendingMedia
                || gemmaService.audioRecorder.isRecording
        )
    }

    public init(
        voiceClient: any TaskVoiceCaptureClient = LiveTaskVoiceCaptureClient(),
        sharedDefaults: OrbitoaSharedDefaults = OrbitoaSharedDefaults(),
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
    public func sendDraft(existingTasks: [OrbitoaTask], referenceDate: Date = Date()) {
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
        existingTasks: [OrbitoaTask],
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
    ) -> OrbitoaTask? {
        guard let messageIndex = messages.firstIndex(where: { $0.id == messageID }),
              let proposalIndex = messages[messageIndex].proposals.firstIndex(where: {
                  $0.id == proposalID && !$0.isAccepted
              }) else {
            return nil
        }

        let proposal = messages[messageIndex].proposals[proposalIndex]
        let createdTask = AICompanionTaskPersistence.insertTask(from: proposal, calendar: calendar, in: context)
        messages[messageIndex].proposals[proposalIndex].isAccepted = true
        persistUpdatedMessage(messages[messageIndex])

        statusMessage = AICompanionTaskPersistence.persistAndSync(
            context: context,
            sharedDefaults: sharedDefaults,
            calendar: calendar,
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
            _ = AICompanionTaskPersistence.insertTask(from: proposal, calendar: calendar, in: context)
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
        let noun = insertedCount == 1 ? "task" : "tasks"
        statusMessage = AICompanionTaskPersistence.persistAndSync(
            context: context,
            sharedDefaults: sharedDefaults,
            calendar: calendar,
            syncDay: syncDay ?? Date(),
            successText: "Added \(insertedCount) \(noun) to Today"
        )
        orbMood = .happy
        return insertedCount
    }

    /// Re-packs incomplete scheduled tasks from `anchor` forward and persists updates.
    @discardableResult
    public func applyReshuffle(
        tasks: [OrbitoaTask],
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
        statusMessage = AICompanionTaskPersistence.persistAndSync(
            context: context,
            sharedDefaults: sharedDefaults,
            calendar: calendar,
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
        tasks: [OrbitoaTask],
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
    /// Submits text, images, and audio (stopping any active recording first), clearing pills immediately on send.
    func submitMultimodalTurn(
        existingTasks: [OrbitoaTask],
        in context: ModelContext,
        referenceDate: Date = Date()
    ) async {
        guard !isThinking else { return }

        var snapshottedAudio = gemmaService.attachedAudioClips
        if gemmaService.audioRecorder.isRecording {
            let finalizedClips = await gemmaService.stopRecordingAndFinalizeAudio()
            if !finalizedClips.isEmpty {
                snapshottedAudio = finalizedClips
            }
        }

        let trimmed = draftText.trimmingCharacters(in: .whitespacesAndNewlines)
        let snapshottedImages = gemmaService.attachedImages.map(\.data)
        let hasMedia = !snapshottedImages.isEmpty || !snapshottedAudio.isEmpty
        guard !trimmed.isEmpty || hasMedia else { return }

        guard gemmaService.isModelReady else {
            if !hasMedia {
                sendDraft(existingTasks: existingTasks, referenceDate: referenceDate)
            } else {
                statusMessage = "Get Orbitoa ready above so I can listen to voice notes and view your photos."
            }
            return
        }

        let userLabel = AICompanionTaskPersistence.makeMultimodalUserLabel(
            trimmedText: trimmed,
            imageCount: snapshottedImages.count,
            audioClips: snapshottedAudio
        )
        draftText = ""
        gemmaService.clearPendingMedia()
        voiceErrorMessage = nil
        statusMessage = nil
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
                referenceDate: referenceDate,
                imagesOverride: snapshottedImages,
                audioClipsOverride: snapshottedAudio
            )
            guard sessionGeneration == turnGeneration else { return }
            let cleanedReply = response.replyText.trimmingCharacters(in: .whitespacesAndNewlines)
            let fallbackText = GemmaInferenceResponse.positiveConfirmationText(for: response.createdTasks)
            let replyText = cleanedReply.isEmpty ? fallbackText : response.replyText
            let assistantMessage = AICompanionMessage(role: .assistant, text: replyText, timestamp: referenceDate)
            messages.append(assistantMessage)
            persistAppendedMessage(assistantMessage)
            isThinking = false
            orbMood = .happy
            voiceErrorMessage = nil
            statusMessage = GemmaInferenceResponse.positiveStatusSummary(for: response.createdTasks)
        } catch {
            guard sessionGeneration == turnGeneration else { return }
            isThinking = false
            orbMood = .idle
            if error is GemmaPlannerEngineError || error is ModelDownloadError || error is GemmaTaskToolError {
                voiceErrorMessage = error.localizedDescription
            } else {
                voiceErrorMessage = "Orbitoa couldn't wake up. Please try again."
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
        orbMood = .thinking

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
            guard activeSpeechTask == nil || activeSpeechTask == speechTask else {
                return
            }
            applyCapturedTranscript(transcript)
        } catch {
            guard activeSpeechTask == nil || activeSpeechTask == speechTask else {
                return
            }
            handleVoiceError(error, speechCancelled: speechTask.isCancelled)
        }
    }
}

private extension AICompanionViewModel {
    static func makeWelcomeMessage(at date: Date = Date()) -> AICompanionMessage {
        let greeting = "Hi, I'm Orbitoa AI. Drop a messy brain dump, ask me to break down a task, "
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
        existingTasks: [OrbitoaTask],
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