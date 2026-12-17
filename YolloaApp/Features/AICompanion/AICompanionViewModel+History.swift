import Foundation
import SwiftData

/// Chat persistence, session switching, and voice-capture extensions for `AICompanionViewModel`.
public extension AICompanionViewModel {
    /// Lazily binds a `ChatHistoryStore` backed by `modelContext` if no store is attached yet.
    func attachModelContextIfNeeded(_ modelContext: ModelContext) {
        guard chatHistoryStore == nil else { return }
        bindChatHistoryStore(ChatHistoryStore(modelContext: modelContext))
    }

    /// Starts a fresh persisted chat session, resets the transcript, and resets engine context.
    @discardableResult
    func startNewChat(at date: Date = Date()) -> YolloaChatSession? {
        sessionGeneration += 1
        cancelVoiceCapture()
        gemmaService.cancelActiveRecording()
        gemmaService.clearPendingMedia()
        draftText = ""
        voiceErrorMessage = nil
        statusMessage = nil
        isThinking = false
        orbMood = .waving

        let created: YolloaChatSession?
        if let store = chatHistoryStore {
            let session = store.createSession(at: date)
            activeSession = session
            activeSessionID = session.id
            chatSessions = store.fetchSessions()
            created = session
        } else {
            activeSession = nil
            activeSessionID = nil
            created = nil
        }

        messages = [Self.makeWelcomeMessage(at: date)]
        Task { await gemmaService.resetConversation() }
        return created
    }

    /// Switches the active conversation to `session`, loading its persisted messages and resetting engine context.
    func selectSession(_ session: YolloaChatSession) {
        sessionGeneration += 1
        cancelVoiceCapture()
        gemmaService.cancelActiveRecording()
        gemmaService.clearPendingMedia()
        draftText = ""
        voiceErrorMessage = nil
        statusMessage = nil
        isThinking = false
        orbMood = .waving

        activeSession = session
        activeSessionID = session.id
        loadMessages(from: session)
        if let store = chatHistoryStore {
            chatSessions = store.fetchSessions()
        }
        Task { await gemmaService.resetConversation() }
    }

    /// Deletes `session` from persistence, switching or creating a fresh session if it was active.
    func deleteSession(_ session: YolloaChatSession, at date: Date = Date()) {
        guard let store = chatHistoryStore else { return }
        let wasActive = (session.id == activeSessionID)
        store.deleteSession(session)
        let remaining = store.fetchSessions()
        chatSessions = remaining

        guard wasActive else { return }
        if let next = remaining.first {
            selectSession(next)
        } else {
            _ = startNewChat(at: date)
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
            guard activeSpeechTask == nil || activeSpeechTask == speechTask else { return }
            applyCapturedTranscript(transcript)
        } catch {
            guard activeSpeechTask == nil || activeSpeechTask == speechTask else { return }
            handleVoiceError(error, speechCancelled: speechTask.isCancelled)
        }
    }
}

extension AICompanionViewModel {
    func bindChatHistoryStore(_ store: ChatHistoryStore) {
        chatHistoryStore = store
        let existing = store.fetchSessions()
        if let latest = existing.first {
            activeSession = latest
            activeSessionID = latest.id
            chatSessions = existing
            loadMessages(from: latest)
        } else {
            let fresh = store.createSession()
            activeSession = fresh
            activeSessionID = fresh.id
            chatSessions = store.fetchSessions()
            messages = [Self.makeWelcomeMessage()]
        }
    }

    func loadMessages(from session: YolloaChatSession) {
        let restored = session.orderedMessages.map { $0.toCompanionMessage() }
        messages = restored.isEmpty ? [Self.makeWelcomeMessage(at: session.createdAt)] : restored
    }

    func persistAppendedMessage(_ message: AICompanionMessage) {
        guard let store = chatHistoryStore else { return }
        let session = activeSession ?? store.createSession(at: message.timestamp)
        activeSession = session
        activeSessionID = session.id
        store.appendMessage(message, to: session)
        chatSessions = store.fetchSessions()
    }

    func persistUpdatedMessage(_ message: AICompanionMessage) {
        guard let store = chatHistoryStore, let session = activeSession else { return }
        store.updateMessage(message, in: session)
        chatSessions = store.fetchSessions()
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
}
