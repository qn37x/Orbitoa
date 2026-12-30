import Foundation
import Observation
import SwiftData

/// Observable coordinator managing Livii chat turns, live native STT voice capture, and SwiftData scheduling.
@Observable
@MainActor
public final class AICompanionViewModel {
    public var messages: [AICompanionMessage]
    public var draftText: String
    public var orbMood: LiviiOrbMood
    public var isThinking: Bool
    public var selectedLanguage: AICompanionLanguageOption
    public var isListeningVoice: Bool
    public var isListeningEmpathy: Bool
    public var isSpokenReplyEnabled: Bool
    public var voiceErrorMessage: String?
    public var statusMessage: String?
    public var isShowingPaywall = false
    public let quickPrompts: [AICompanionQuickPrompt]
    public let companionService: LiviiCompanionService
    public let voiceResponder: any LiviiVoiceSpeechResponding
    public let storeManager: LiviiStoreManager?
    public let reviewPromptManager: LiviiReviewPromptManager?
    public internal(set) var chatHistoryStore: ChatHistoryStore?
    public internal(set) var activeSessionID: UUID?
    public internal(set) var chatSessions: [LiviiChatSession] = []
    public internal(set) var lastWorkspaceUndoSnapshot: LiviiWorkspaceUndoSnapshot?
    public internal(set) var lastWorkspaceUndoMessageID: UUID?

    public func canUndoWorkspacePlan(for messageID: UUID) -> Bool {
        lastWorkspaceUndoSnapshot != nil && lastWorkspaceUndoMessageID == messageID
    }

    let voiceClient: any TaskVoiceCaptureClient
    let sharedDefaults: LiviiSharedDefaults
    let calendar: Calendar
    @ObservationIgnored private let voiceCaptureTaskBox = LiviiTaskBox<Void, Never>()
    @ObservationIgnored private let activeSpeechTaskBox = LiviiTaskBox<String, Error>()
    @ObservationIgnored private let empatheticVoiceTaskBox = LiviiTaskBox<String, Error>()
    @ObservationIgnored private let activeTurnTaskBox = LiviiTaskBox<Void, Never>()
    var voiceCaptureTask: Task<Void, Never>? {
        get { voiceCaptureTaskBox.current } set { voiceCaptureTaskBox.current = newValue }
    }
    var activeSpeechTask: Task<String, Error>? {
        get { activeSpeechTaskBox.current } set { activeSpeechTaskBox.current = newValue }
    }
    var activeTurnTask: Task<Void, Never>? {
        get { activeTurnTaskBox.current } set { activeTurnTaskBox.current = newValue }
    }
    var activeVoiceSessionID: UUID?
    var voiceBasePrefix: String = ""
    var voiceConsumedPrefix: String = ""
    var lastVoiceFullTranscript: String = ""
    var lastAppliedVoiceDraft: String = ""
    var voiceUsedInitialCommaSeparator: Bool = false
    var empatheticVoiceTask: Task<String, Error>? {
        get { empatheticVoiceTaskBox.current } set { empatheticVoiceTaskBox.current = newValue }
    }
    var empatheticTranscriptBuffer: String = ""
    var attachedModelContext: ModelContext?
    var activeSession: LiviiChatSession?
    var sessionGeneration: Int = 0
    @ObservationIgnored var persistContext: @MainActor (ModelContext) throws -> Void = { try $0.save() }

    public var isSpeakingReply: Bool { voiceResponder.isSpeaking }
    public var hasUserConversation: Bool { messages.contains { $0.role == .user } }

    public var conversationMessages: [AICompanionMessage] {
        guard let firstUserIndex = messages.firstIndex(where: { $0.role == .user }) else { return [] }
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
        sharedDefaults: LiviiSharedDefaults = LiviiSharedDefaults(),
        calendar: Calendar = .current,
        quickPrompts: [AICompanionQuickPrompt] = AICompanionQuickPrompt.defaultPrompts,
        companionService: LiviiCompanionService? = nil,
        store: ChatHistoryStore? = nil,
        voiceResponder: (any LiviiVoiceSpeechResponding)? = nil,
        isSpokenReplyEnabled: Bool = true,
        storeManager: LiviiStoreManager? = nil,
        reviewPromptManager: LiviiReviewPromptManager? = nil
    ) {
        self.voiceClient = voiceClient
        self.sharedDefaults = sharedDefaults
        self.calendar = calendar
        self.quickPrompts = quickPrompts
        self.companionService = companionService ?? LiviiCompanionService()
        self.voiceResponder = voiceResponder ?? LiviiVoiceSpeechResponder()
        self.storeManager = storeManager
        self.reviewPromptManager = reviewPromptManager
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
        if let store { bindChatHistoryStore(store) }
    }

    /// Submits the current `draftText` as a brain dump or request and appends AI proposals.
    public func sendDraft(existingTasks: [LiviiTask], referenceDate: Date = Date()) {
        if isListeningVoice { stopVoiceCapture() }
        let trimmed = draftText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !isThinking else { return }
        guard allowsRealTurnOrPresentPaywall() else { return }
        draftText = ""
        submitPromptText(trimmed, existingTasks: existingTasks, referenceDate: referenceDate)
    }

    /// Submits a quick-prompt pill directly into the conversation.
    public func sendQuickPrompt(
        _ prompt: AICompanionQuickPrompt,
        existingTasks: [LiviiTask],
        referenceDate: Date = Date()
    ) {
        guard !isThinking else { return }
        guard allowsRealTurnOrPresentPaywall() else { return }
        submitPromptText(prompt.promptText, existingTasks: existingTasks, referenceDate: referenceDate)
    }

    /// Inserts a single proposed task (and its subtasks) into SwiftData and marks it accepted.
    @discardableResult
    public func acceptProposal(messageID: UUID, proposalID: UUID, in context: ModelContext) -> LiviiTask? {
        guard let messageIndex = messages.firstIndex(where: { $0.id == messageID }),
              let proposalIndex = messages[messageIndex].proposals.firstIndex(where: {
                  $0.id == proposalID && !$0.isAccepted
              }) else {
            return nil
        }

        let proposal = messages[messageIndex].proposals[proposalIndex]
        let createdTask = AICompanionTaskPersistence.insertTask(from: proposal, calendar: calendar, in: context)

        let result = AICompanionTaskPersistence.persistAndSync(
            context: context, sharedDefaults: sharedDefaults, calendar: calendar,
            syncDay: proposal.suggestedStartTime ?? Date(),
            successText: "Added \"\(proposal.title)\" to your day",
            saveContext: persistContext
        )
        switch result {
        case .success(let message):
            messages[messageIndex].proposals[proposalIndex].isAccepted = true
            persistUpdatedMessage(messages[messageIndex])
            voiceErrorMessage = nil
            statusMessage = message
            orbMood = .happy
            LiviiHaptics.success()
            recordSuccessfulActionPlanIfNeeded()
            return createdTask
        case .failure(let error):
            statusMessage = nil
            voiceErrorMessage = "Couldn’t save \"\(proposal.title)\": \(error.localizedDescription)"
            LiviiHaptics.error()
            return nil
        }
    }

    /// Inserts all unaccepted proposals in `messageID` into SwiftData and returns the count added.
    @discardableResult
    public func acceptAllProposals(in messageID: UUID, in context: ModelContext) -> Int {
        guard let messageIndex = messages.firstIndex(where: { $0.id == messageID }) else { return 0 }

        var acceptedIndices: [Int] = []
        var syncDay: Date?
        for proposalIndex in messages[messageIndex].proposals.indices {
            let proposal = messages[messageIndex].proposals[proposalIndex]
            guard !proposal.isAccepted else { continue }
            _ = AICompanionTaskPersistence.insertTask(from: proposal, calendar: calendar, in: context)
            acceptedIndices.append(proposalIndex)
            if syncDay == nil { syncDay = proposal.suggestedStartTime }
        }

        let insertedCount = acceptedIndices.count
        guard insertedCount > 0 else { return 0 }
        let noun = insertedCount == 1 ? "task" : "tasks"
        let targetText = messages[messageIndex].planTitle != nil
            ? "Added \(insertedCount) \(noun) to your plan"
            : "Added \(insertedCount) \(noun) to Today"
        let result = AICompanionTaskPersistence.persistAndSync(
            context: context, sharedDefaults: sharedDefaults, calendar: calendar,
            syncDay: syncDay ?? Date(), successText: targetText,
            saveContext: persistContext
        )
        switch result {
        case .success(let message):
            for proposalIndex in acceptedIndices {
                messages[messageIndex].proposals[proposalIndex].isAccepted = true
            }
            persistUpdatedMessage(messages[messageIndex])
            voiceErrorMessage = nil
            statusMessage = message
            orbMood = .happy
            LiviiHaptics.success()
            recordSuccessfulActionPlanIfNeeded()
            return insertedCount
        case .failure(let error):
            statusMessage = nil
            voiceErrorMessage = "Couldn’t save tasks: \(error.localizedDescription)"
            LiviiHaptics.error()
            return 0
        }
    }

    /// Discards an unconfirmed strategic action plan preview card from the transcript.
    public func dismissProposedPlan(in messageID: UUID) {
        guard let index = messages.firstIndex(where: { $0.id == messageID }) else { return }
        messages[index].planTitle = nil
        messages[index].proposals = []
        persistUpdatedMessage(messages[index])
        statusMessage = "Plan cleared"
    }

    /// Clears persisted messages in the active session, resets the transcript, and resets engine context.
    public func clearConversation() {
        sessionGeneration += 1
        activeTurnTask?.cancel()
        activeTurnTask = nil
        cancelVoiceCapture()
        cancelEmpatheticVoiceCapture()
        voiceResponder.stopSpeaking()
        companionService.clearPendingMedia()
        if let store = chatHistoryStore, let session = activeSession {
            store.clearMessages(in: session)
            store.deleteSession(session)
            activeSession = nil
            activeSessionID = nil
            chatSessions = store.fetchSessions().filter { !$0.messages.isEmpty }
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
    /// Launches a ViewModel-owned inference turn that survives tab switches and background transitions.
    func enqueueMultimodalTurn(
        existingTasks: [LiviiTask],
        in context: ModelContext,
        referenceDate: Date = Date()
    ) {
        guard !isThinking else { return }
        let resolvedContext = attachedModelContext ?? context
        let durationAnchor = TaskDurationEstimator.promptContextBlock(
            for: draftText.trimmingCharacters(in: .whitespacesAndNewlines),
            tasks: existingTasks,
            referenceDate: referenceDate
        )
        activeTurnTask?.cancel()
        let turnTask = Task { @MainActor [weak self] in
            guard let self else { return }
            await self.runProtectedInference {
                await self.submitMultimodalTurn(
                    existingTasks: existingTasks,
                    in: resolvedContext,
                    referenceDate: referenceDate,
                    precomputedDurationAnchor: durationAnchor
                )
            }
            self.activeTurnTask = nil
        }
        activeTurnTask = turnTask
    }

    /// Submits text and images (stopping live voice capture first) and infers Thinking Mode automatically.
    func submitMultimodalTurn(
        existingTasks: [LiviiTask],
        in context: ModelContext,
        referenceDate: Date = Date(),
        precomputedDurationAnchor: String? = nil
    ) async {
        guard !isThinking else { return }
        if isListeningVoice { stopVoiceCapture() }

        let trimmed = draftText.trimmingCharacters(in: .whitespacesAndNewlines)
        let snapshottedImages = companionService.attachedImages.map(\.data)
        let snapshottedThumbnails = companionService.attachedImages.map(\.thumbnailData)
        let hasMedia = !snapshottedImages.isEmpty
        guard !trimmed.isEmpty || hasMedia else { return }
        guard allowsRealTurnOrPresentPaywall() else { return }

        guard companionService.isModelReady else {
            handleOfflineMultimodalFallback(
                hasMedia: hasMedia, existingTasks: existingTasks, referenceDate: referenceDate
            )
            return
        }

        let userLabel = AICompanionTaskPersistence.makeMultimodalUserLabel(
            trimmedText: trimmed, imageCount: snapshottedImages.count
        )
        let turnGeneration = beginMultimodalTurn(
            userLabel: userLabel, attachedImageThumbnails: snapshottedThumbnails, referenceDate: referenceDate
        )
        let shouldThink = LiviiThinkingModeDetector.shouldEnableThinking(text: trimmed)
        let basePrompt = resolvedMultimodalPrompt(trimmed: trimmed)
        let durationAnchor = precomputedDurationAnchor ?? TaskDurationEstimator.promptContextBlock(
            for: basePrompt, tasks: existingTasks, referenceDate: referenceDate
        )
        let modelPrompt = durationAnchor.map { "\(basePrompt)\n\n\($0)" } ?? basePrompt
        let resolvedContext = attachedModelContext ?? context

        do {
            let response = try await companionService.sendTurn(
                text: modelPrompt, modelContext: resolvedContext, sharedDefaults: sharedDefaults,
                calendar: calendar, referenceDate: referenceDate,
                imagesOverride: snapshottedImages, enableThinking: shouldThink
            )
            guard sessionGeneration == turnGeneration else { return }
            applyMultimodalResponse(response, referenceDate: referenceDate)
        } catch {
            guard sessionGeneration == turnGeneration else { return }
            handleMultimodalError(error)
        }
    }

    internal func runProtectedInference(_ work: () async -> Void) async {
        await LiviiBackgroundTaskGuard.run(
            name: "LiviiInferenceTurn",
            onExpire: { [weak self] in self?.activeTurnTask?.cancel() },
            operation: work
        )
    }

    private func resolvedMultimodalPrompt(trimmed: String) -> String {
        if !trimmed.isEmpty { return trimmed }
        if selectedLanguage == .spanish {
            return "Analiza estas fotos y sugiere tareas claras y accionables basadas en lo que ves."
        }
        return "Analyze these photos and suggest clear, actionable tasks based on what you see."
    }

    private func handleOfflineMultimodalFallback(
        hasMedia: Bool, existingTasks: [LiviiTask], referenceDate: Date
    ) {
        if !hasMedia {
            sendDraft(existingTasks: existingTasks, referenceDate: referenceDate)
        } else {
            statusMessage = "Finish private AI setup above to analyze photos."
        }
    }

    internal func beginMultimodalTurn(
        userLabel: String, attachedImageThumbnails: [Data] = [], referenceDate: Date
    ) -> Int {
        draftText = ""
        companionService.clearPendingMedia()
        voiceErrorMessage = nil
        statusMessage = nil
        let userMessage = AICompanionMessage(
            role: .user, text: userLabel, timestamp: referenceDate,
            attachedImageThumbnails: attachedImageThumbnails
        )
        messages.append(userMessage)
        persistAppendedMessage(userMessage)
        isThinking = true
        orbMood = .thinking
        LiviiHaptics.lightImpact()
        return sessionGeneration
    }

    internal func applyMultimodalResponse(_ response: LiviiInferenceResponse, referenceDate: Date) {
        let mappedPlan = AICompanionTaskPersistence.makeProposedTasks(from: response.proposedPlans)
        let workspacePlan = response.proposedWorkspacePlans.last
        let proposals: [AICompanionProposedTask]
        if !mappedPlan.tasks.isEmpty {
            proposals = mappedPlan.tasks
        } else if workspacePlan == nil && !response.createdTasks.isEmpty {
            proposals = AICompanionTaskPersistence.makeAcceptedProposals(from: response.createdTasks)
        } else {
            proposals = []
        }

        let cleanedReply = response.replyText.trimmingCharacters(in: .whitespacesAndNewlines)
        let fallbackText: String
        if !response.proposedWorkspacePlans.isEmpty {
            fallbackText = LiviiInferenceResponse.workspaceChangesConfirmationText(for: response.proposedWorkspacePlans)
        } else if !response.proposedPlans.isEmpty {
            fallbackText = LiviiInferenceResponse.planPreviewConfirmationText(for: response.proposedPlans)
        } else {
            fallbackText = LiviiInferenceResponse.positiveConfirmationText(for: response.createdTasks)
        }
        let assistantMessage = AICompanionMessage(
            role: .assistant, text: cleanedReply.isEmpty ? fallbackText : cleanedReply,
            timestamp: referenceDate, planTitle: mappedPlan.title,
            proposals: proposals, workspacePlan: workspacePlan
        )
        messages.append(assistantMessage)
        persistAppendedMessage(assistantMessage)
        isThinking = false
        orbMood = .happy
        voiceErrorMessage = nil
        recordCompletedTurnIfNeeded()
        if workspacePlan != nil {
            statusMessage = "Workspace changes ready to review"
        } else if !response.createdTasks.isEmpty {
            statusMessage = LiviiInferenceResponse.positiveStatusSummary(for: response.createdTasks)
        } else if !response.proposedPlans.isEmpty {
            statusMessage = "Your plan is ready to review"
        }
    }

    internal func handleMultimodalError(_ error: Error) {
        isThinking = false
        orbMood = .idle
        if error is LiviiPlannerEngineError || error is ModelDownloadError || error is LiviiTaskToolError {
            voiceErrorMessage = error.localizedDescription
        } else if error is CancellationError {
            voiceErrorMessage = "Livii's transmission was paused before landing. Try sending that again."
        } else {
            voiceErrorMessage = "Livii hit an unexpected hiccup. Try sending that again."
        }
        LiviiHaptics.error()
    }
}

extension AICompanionViewModel {
    static func makeWelcomeMessage(at date: Date = Date()) -> AICompanionMessage {
        let greeting = "Drop whatever is on your mind—I’ll sort the chaos into a calm plan, "
            + "break down a task, or adjust your day."
        return AICompanionMessage(role: .assistant, text: greeting, timestamp: date)
    }
}

private extension AICompanionViewModel {
    func submitPromptText(_ promptText: String, existingTasks: [LiviiTask], referenceDate: Date) {
        voiceErrorMessage = nil
        statusMessage = nil

        let userMessage = AICompanionMessage(role: .user, text: promptText, timestamp: referenceDate)
        messages.append(userMessage)
        persistAppendedMessage(userMessage)

        isThinking = true
        orbMood = .thinking
        LiviiHaptics.lightImpact()

        let plan = AICompanionPlannerEngine.buildSchedulePlan(
            from: promptText, referenceDate: referenceDate,
            existingTasks: existingTasks, calendar: calendar
        )
        let replyMessage = AICompanionMessage(
            role: .assistant, text: plan.replyText, timestamp: referenceDate,
            proposals: plan.proposals, suggestedAction: plan.suggestedAction
        )
        messages.append(replyMessage)
        persistAppendedMessage(replyMessage)
        isThinking = false
        orbMood = plan.orbMood
        recordCompletedTurnIfNeeded()
    }
}
