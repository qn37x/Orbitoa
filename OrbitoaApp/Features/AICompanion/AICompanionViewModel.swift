import Foundation
import Observation
import SwiftData

/// Observable coordinator managing Orbitoa AI chat turns, live voice capture, and SwiftData scheduling.
@Observable
@MainActor
public final class AICompanionViewModel {
    public var messages: [AICompanionMessage]
    public var draftText: String
    public var orbMood: OrbitoaOrbMood
    public var isThinking: Bool
    public var selectedLanguage: AICompanionLanguageOption
    public var isListeningVoice: Bool
    public var isListeningEmpathy: Bool
    public var isSpokenReplyEnabled: Bool
    public var voiceErrorMessage: String?
    public var statusMessage: String?
    public let quickPrompts: [AICompanionQuickPrompt]
    public let gemmaService: GemmaCompanionService
    public let voiceResponder: any OrbitoaVoiceSpeechResponding
    public internal(set) var chatHistoryStore: ChatHistoryStore?
    public internal(set) var activeSessionID: UUID?
    public internal(set) var chatSessions: [OrbitoaChatSession] = []

    let voiceClient: any TaskVoiceCaptureClient
    let sharedDefaults: OrbitoaSharedDefaults
    let calendar: Calendar
    var voiceCaptureTask: Task<Void, Never>?
    var activeSpeechTask: Task<String, Error>?
    var activeVoiceSessionID: UUID?
    var empatheticStartTask: Task<Void, Never>?
    var empatheticAutoStopTask: Task<Void, Never>?
    var attachedModelContext: ModelContext?
    var activeSession: OrbitoaChatSession?
    var sessionGeneration: Int = 0

    public var isSpeakingReply: Bool {
        voiceResponder.isSpeaking
    }

    public var hasUserConversation: Bool {
        messages.contains { $0.role == .user }
    }

    public var conversationMessages: [AICompanionMessage] {
        guard let firstUserIndex = messages.firstIndex(where: { $0.role == .user }) else {
            return []
        }
        return Array(messages[firstUserIndex...])
    }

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
        store: ChatHistoryStore? = nil,
        voiceResponder: (any OrbitoaVoiceSpeechResponding)? = nil,
        isSpokenReplyEnabled: Bool = true
    ) {
        self.voiceClient = voiceClient
        self.sharedDefaults = sharedDefaults
        self.calendar = calendar
        self.quickPrompts = quickPrompts
        self.gemmaService = gemmaService ?? GemmaCompanionService()
        self.voiceResponder = voiceResponder ?? OrbitoaVoiceSpeechResponder()
        self.messages = [Self.makeWelcomeMessage()]
        self.draftText = ""
        self.orbMood = .waving
        self.isThinking = false
        self.selectedLanguage = .english
        self.isListeningVoice = false
        self.isListeningEmpathy = false
        self.isSpokenReplyEnabled = isSpokenReplyEnabled
        self.voiceErrorMessage = nil
        self.statusMessage = nil
        if let store {
            bindChatHistoryStore(store)
        }
    }

    /// Submits the current `draftText` as a brain dump or request and appends AI proposals.
    public func sendDraft(existingTasks: [OrbitoaTask], referenceDate: Date = Date()) {
        if isListeningVoice {
            stopVoiceCapture()
        }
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
        OrbitoaHaptics.success()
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
        let hasCategory = messages[messageIndex].planTitle != nil
        let targetText = hasCategory ? "Added \(insertedCount) \(noun) to your plan" : "Added \(insertedCount) \(noun) to Today"
        statusMessage = AICompanionTaskPersistence.persistAndSync(
            context: context,
            sharedDefaults: sharedDefaults,
            calendar: calendar,
            syncDay: syncDay ?? Date(),
            successText: targetText
        )
        orbMood = .happy
        OrbitoaHaptics.success()
        return insertedCount
    }

    /// Discards an unconfirmed strategic action plan preview card from the transcript.
    public func dismissProposedPlan(in messageID: UUID) {
        guard let index = messages.firstIndex(where: { $0.id == messageID }) else { return }
        messages[index].planTitle = nil
        messages[index].proposals = []
        persistUpdatedMessage(messages[index])
        statusMessage = "Plan cleared"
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
            statusMessage = "Everything on your timeline is already settled"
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
        OrbitoaHaptics.success()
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
        cancelEmpatheticVoiceCapture()
        voiceResponder.stopSpeaking()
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
    /// Submits text, images, and audio (stopping live voice capture first) and infers Thinking Mode automatically.
    func submitMultimodalTurn(
        existingTasks: [OrbitoaTask],
        in context: ModelContext,
        referenceDate: Date = Date()
    ) async {
        guard !isThinking else { return }
        if isListeningVoice { stopVoiceCapture() }

        let snapshottedAudio = await captureAudioSnapshotForTurn()
        let trimmed = draftText.trimmingCharacters(in: .whitespacesAndNewlines)
        let snapshottedImages = gemmaService.attachedImages.map(\.data)
        let hasMedia = !snapshottedImages.isEmpty || !snapshottedAudio.isEmpty
        guard !trimmed.isEmpty || hasMedia else { return }

        guard gemmaService.isModelReady else {
            handleOfflineMultimodalFallback(hasMedia: hasMedia, existingTasks: existingTasks, referenceDate: referenceDate)
            return
        }

        let userLabel = AICompanionTaskPersistence.makeMultimodalUserLabel(
            trimmedText: trimmed, imageCount: snapshottedImages.count, audioClips: snapshottedAudio
        )
        let turnGeneration = beginMultimodalTurn(userLabel: userLabel, referenceDate: referenceDate)
        let shouldThink = GemmaThinkingModeDetector.shouldEnableThinking(text: trimmed, audioClips: snapshottedAudio)

        do {
            let response = try await gemmaService.sendTurn(
                text: trimmed,
                modelContext: context,
                sharedDefaults: sharedDefaults,
                calendar: calendar,
                referenceDate: referenceDate,
                imagesOverride: snapshottedImages,
                audioClipsOverride: snapshottedAudio,
                enableThinking: shouldThink
            )
            guard sessionGeneration == turnGeneration else { return }
            applyMultimodalResponse(response, referenceDate: referenceDate)
        } catch {
            guard sessionGeneration == turnGeneration else { return }
            handleMultimodalError(error)
        }
    }

    private func captureAudioSnapshotForTurn() async -> [GemmaAudioClip] {
        var clips = gemmaService.attachedAudioClips
        if gemmaService.audioRecorder.isRecording {
            let finalized = await gemmaService.stopRecordingAndFinalizeAudio()
            if !finalized.isEmpty { clips = finalized }
        }
        return clips
    }

    private func handleOfflineMultimodalFallback(
        hasMedia: Bool,
        existingTasks: [OrbitoaTask],
        referenceDate: Date
    ) {
        if !hasMedia {
            sendDraft(existingTasks: existingTasks, referenceDate: referenceDate)
        } else {
            statusMessage = "Finish private AI setup above to use voice notes and photos."
        }
    }

    internal func beginMultimodalTurn(userLabel: String, referenceDate: Date) -> Int {
        draftText = ""
        gemmaService.clearPendingMedia()
        voiceErrorMessage = nil
        statusMessage = nil
        let userMessage = AICompanionMessage(role: .user, text: userLabel, timestamp: referenceDate)
        messages.append(userMessage)
        persistAppendedMessage(userMessage)
        isThinking = true
        orbMood = .thinking
        OrbitoaHaptics.lightImpact()
        return sessionGeneration
    }

    internal func applyMultimodalResponse(_ response: GemmaInferenceResponse, referenceDate: Date) {
        let mappedPlan = AICompanionTaskPersistence.makeProposedTasks(from: response.proposedPlans)
        let cleanedReply = response.replyText.trimmingCharacters(in: .whitespacesAndNewlines)
        let fallbackText = !response.proposedPlans.isEmpty
            ? GemmaInferenceResponse.planPreviewConfirmationText(for: response.proposedPlans)
            : GemmaInferenceResponse.positiveConfirmationText(for: response.createdTasks)
        let assistantMessage = AICompanionMessage(
            role: .assistant,
            text: cleanedReply.isEmpty ? fallbackText : cleanedReply,
            timestamp: referenceDate,
            planTitle: mappedPlan.title,
            proposals: mappedPlan.tasks
        )
        messages.append(assistantMessage)
        persistAppendedMessage(assistantMessage)
        isThinking = false
        orbMood = .happy
        voiceErrorMessage = nil
        if !response.createdTasks.isEmpty {
            statusMessage = GemmaInferenceResponse.positiveStatusSummary(for: response.createdTasks)
        } else if !response.proposedPlans.isEmpty {
            statusMessage = "Your plan is ready to review"
        }
    }

    internal func handleMultimodalError(_ error: Error) {
        isThinking = false
        orbMood = .idle
        if error is GemmaPlannerEngineError || error is ModelDownloadError || error is GemmaTaskToolError {
            voiceErrorMessage = error.localizedDescription
        } else if error is CancellationError {
            voiceErrorMessage = "Orbitoa's transmission was paused before landing. Try sending that again."
        } else {
            voiceErrorMessage = "Orbitoa hit an uncharted anomaly. Try sending that again."
        }
        OrbitoaHaptics.error()
    }
}

extension AICompanionViewModel {
    static func makeWelcomeMessage(at date: Date = Date()) -> AICompanionMessage {
        let greeting = "Drop whatever is on your mind—I’ll sort the chaos into a calm plan, "
            + "break down a task, or adjust your day."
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
        OrbitoaHaptics.lightImpact()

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
}
