import Foundation
import Observation
import SwiftData

/// Observable coordinator managing Neblii chat turns, live native STT voice capture, and SwiftData scheduling.
@Observable
@MainActor
public final class AICompanionViewModel {
    public var messages: [AICompanionMessage]
    public var draftText: String
    public var orbMood: NebliiOrbMood
    public var isThinking: Bool
    public var selectedLanguage: AICompanionLanguageOption
    public var isListeningVoice: Bool
    public var isListeningEmpathy: Bool
    public var isSpokenReplyEnabled: Bool
    public var voiceErrorMessage: String?
    public var statusMessage: String?
    public let quickPrompts: [AICompanionQuickPrompt]
    public let companionService: NebliiCompanionService
    public let voiceResponder: any NebliiVoiceSpeechResponding
    public internal(set) var chatHistoryStore: ChatHistoryStore?
    public internal(set) var activeSessionID: UUID?
    public internal(set) var chatSessions: [NebliiChatSession] = []
    public internal(set) var lastWorkspaceUndoSnapshot: NebliiWorkspaceUndoSnapshot?
    public internal(set) var lastWorkspaceUndoMessageID: UUID?

    public func canUndoWorkspacePlan(for messageID: UUID) -> Bool {
        lastWorkspaceUndoSnapshot != nil && lastWorkspaceUndoMessageID == messageID
    }

    let voiceClient: any TaskVoiceCaptureClient
    let sharedDefaults: NebliiSharedDefaults
    let calendar: Calendar
    @ObservationIgnored private let voiceCaptureTaskBox = NebliiTaskBox<Void, Never>()
    @ObservationIgnored private let activeSpeechTaskBox = NebliiTaskBox<String, Error>()
    @ObservationIgnored private let empatheticVoiceTaskBox = NebliiTaskBox<String, Error>()
    var voiceCaptureTask: Task<Void, Never>? {
        get { voiceCaptureTaskBox.current } set { voiceCaptureTaskBox.current = newValue }
    }
    var activeSpeechTask: Task<String, Error>? {
        get { activeSpeechTaskBox.current } set { activeSpeechTaskBox.current = newValue }
    }
    var activeVoiceSessionID: UUID?
    var empatheticVoiceTask: Task<String, Error>? {
        get { empatheticVoiceTaskBox.current } set { empatheticVoiceTaskBox.current = newValue }
    }
    var empatheticTranscriptBuffer: String = ""
    var attachedModelContext: ModelContext?
    var activeSession: NebliiChatSession?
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
                || companionService.hasPendingMedia
        )
    }

    public init(
        voiceClient: any TaskVoiceCaptureClient = LiveTaskVoiceCaptureClient(),
        sharedDefaults: NebliiSharedDefaults = NebliiSharedDefaults(),
        calendar: Calendar = .current,
        quickPrompts: [AICompanionQuickPrompt] = AICompanionQuickPrompt.defaultPrompts,
        companionService: NebliiCompanionService? = nil,
        store: ChatHistoryStore? = nil,
        voiceResponder: (any NebliiVoiceSpeechResponding)? = nil,
        isSpokenReplyEnabled: Bool = true
    ) {
        self.voiceClient = voiceClient
        self.sharedDefaults = sharedDefaults
        self.calendar = calendar
        self.quickPrompts = quickPrompts
        self.companionService = companionService ?? NebliiCompanionService()
        self.voiceResponder = voiceResponder ?? NebliiVoiceSpeechResponder()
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
    public func sendDraft(existingTasks: [NebliiTask], referenceDate: Date = Date()) {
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
        existingTasks: [NebliiTask],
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
    ) -> NebliiTask? {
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
        NebliiHaptics.success()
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
        NebliiHaptics.success()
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
        tasks: [NebliiTask],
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
        NebliiHaptics.success()
        return updatedCount
    }

    /// Applies reshuffle for a specific chat action card and marks the action applied.
    @discardableResult
    public func applyReshuffleAction(
        messageID: UUID,
        tasks: [NebliiTask],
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
        companionService.clearPendingMedia()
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
        Task { await companionService.resetConversation() }
    }
}

public extension AICompanionViewModel {
    /// Submits text and images (stopping live voice capture first) and infers Thinking Mode automatically.
    func submitMultimodalTurn(
        existingTasks: [NebliiTask],
        in context: ModelContext,
        referenceDate: Date = Date()
    ) async {
        guard !isThinking else { return }
        if isListeningVoice { stopVoiceCapture() }

        let trimmed = draftText.trimmingCharacters(in: .whitespacesAndNewlines)
        let snapshottedImages = companionService.attachedImages.map(\.data)
        let snapshottedThumbnails = companionService.attachedImages.map(\.thumbnailData)
        let hasMedia = !snapshottedImages.isEmpty
        guard !trimmed.isEmpty || hasMedia else { return }

        guard companionService.isModelReady else {
            handleOfflineMultimodalFallback(
                hasMedia: hasMedia,
                existingTasks: existingTasks,
                referenceDate: referenceDate
            )
            return
        }

        let userLabel = AICompanionTaskPersistence.makeMultimodalUserLabel(
            trimmedText: trimmed, imageCount: snapshottedImages.count
        )
        let turnGeneration = beginMultimodalTurn(
            userLabel: userLabel,
            attachedImageThumbnails: snapshottedThumbnails,
            referenceDate: referenceDate
        )
        let shouldThink = NebliiThinkingModeDetector.shouldEnableThinking(text: trimmed)

        let basePrompt: String
        if !trimmed.isEmpty {
            basePrompt = trimmed
        } else if selectedLanguage == .spanish {
            basePrompt = "Analiza estas fotos y sugiere tareas claras y accionables basadas en lo que ves."
        } else {
            basePrompt = "Analyze these photos and suggest clear, actionable tasks based on what you see."
        }
        let durationAnchor = TaskDurationEstimator.promptContextBlock(
            for: basePrompt, tasks: existingTasks, referenceDate: referenceDate
        )
        let modelPrompt = durationAnchor.map { "\(basePrompt)\n\n\($0)" } ?? basePrompt

        do {
            let response = try await companionService.sendTurn(
                text: modelPrompt,
                modelContext: context,
                sharedDefaults: sharedDefaults,
                calendar: calendar,
                referenceDate: referenceDate,
                imagesOverride: snapshottedImages,
                enableThinking: shouldThink
            )
            guard sessionGeneration == turnGeneration else { return }
            applyMultimodalResponse(response, referenceDate: referenceDate)
        } catch {
            guard sessionGeneration == turnGeneration else { return }
            handleMultimodalError(error)
        }
    }

    private func handleOfflineMultimodalFallback(
        hasMedia: Bool,
        existingTasks: [NebliiTask],
        referenceDate: Date
    ) {
        if !hasMedia {
            sendDraft(existingTasks: existingTasks, referenceDate: referenceDate)
        } else {
            statusMessage = "Finish private AI setup above to analyze photos."
        }
    }

    internal func beginMultimodalTurn(
        userLabel: String,
        attachedImageThumbnails: [Data] = [],
        referenceDate: Date
    ) -> Int {
        draftText = ""
        companionService.clearPendingMedia()
        voiceErrorMessage = nil
        statusMessage = nil
        let userMessage = AICompanionMessage(
            role: .user,
            text: userLabel,
            timestamp: referenceDate,
            attachedImageThumbnails: attachedImageThumbnails
        )
        messages.append(userMessage)
        persistAppendedMessage(userMessage)
        isThinking = true
        orbMood = .thinking
        NebliiHaptics.lightImpact()
        return sessionGeneration
    }

    internal func applyMultimodalResponse(_ response: NebliiInferenceResponse, referenceDate: Date) {
        let mappedPlan = AICompanionTaskPersistence.makeProposedTasks(from: response.proposedPlans)
        let workspacePlan = response.proposedWorkspacePlans.last
        let cleanedReply = response.replyText.trimmingCharacters(in: .whitespacesAndNewlines)
        let fallbackText: String
        if !response.proposedWorkspacePlans.isEmpty {
            fallbackText = NebliiInferenceResponse.workspaceChangesConfirmationText(for: response.proposedWorkspacePlans)
        } else if !response.proposedPlans.isEmpty {
            fallbackText = NebliiInferenceResponse.planPreviewConfirmationText(for: response.proposedPlans)
        } else {
            fallbackText = NebliiInferenceResponse.positiveConfirmationText(for: response.createdTasks)
        }
        let assistantMessage = AICompanionMessage(
            role: .assistant,
            text: cleanedReply.isEmpty ? fallbackText : cleanedReply,
            timestamp: referenceDate,
            planTitle: mappedPlan.title,
            proposals: mappedPlan.tasks,
            workspacePlan: workspacePlan
        )
        messages.append(assistantMessage)
        persistAppendedMessage(assistantMessage)
        isThinking = false
        orbMood = .happy
        voiceErrorMessage = nil
        if workspacePlan != nil {
            statusMessage = "Workspace changes ready to review"
        } else if !response.createdTasks.isEmpty {
            statusMessage = NebliiInferenceResponse.positiveStatusSummary(for: response.createdTasks)
        } else if !response.proposedPlans.isEmpty {
            statusMessage = "Your plan is ready to review"
        }
    }

    internal func handleMultimodalError(_ error: Error) {
        isThinking = false
        orbMood = .idle
        if error is NebliiPlannerEngineError || error is ModelDownloadError || error is NebliiTaskToolError {
            voiceErrorMessage = error.localizedDescription
        } else if error is CancellationError {
            voiceErrorMessage = "Neblii's transmission was paused before landing. Try sending that again."
        } else {
            voiceErrorMessage = "Neblii hit an unexpected hiccup. Try sending that again."
        }
        NebliiHaptics.error()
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
        existingTasks: [NebliiTask],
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
        NebliiHaptics.lightImpact()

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
