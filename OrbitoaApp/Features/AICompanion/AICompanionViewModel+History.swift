import Foundation
import SwiftData

/// Chat persistence and session-switching extensions for `AICompanionViewModel`.
public extension AICompanionViewModel {
    /// Lazily binds a `ChatHistoryStore` backed by `modelContext` if no store is attached yet.
    func attachModelContextIfNeeded(_ modelContext: ModelContext) {
        attachedModelContext = modelContext
        guard chatHistoryStore == nil else { return }
        bindChatHistoryStore(ChatHistoryStore(modelContext: modelContext))
    }

    /// Starts a fresh persisted chat session, resets the transcript, and resets engine context.
    @discardableResult
    func startNewChat(at date: Date = Date()) -> OrbitoaChatSession? {
        sessionGeneration += 1
        cancelVoiceCapture()
        cancelEmpatheticVoiceCapture()
        voiceResponder.stopSpeaking()
        gemmaService.cancelActiveRecording()
        gemmaService.clearPendingMedia()
        draftText = ""
        voiceErrorMessage = nil
        statusMessage = nil
        isThinking = false
        orbMood = .waving

        let created: OrbitoaChatSession?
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
    func selectSession(_ session: OrbitoaChatSession) {
        sessionGeneration += 1
        cancelVoiceCapture()
        cancelEmpatheticVoiceCapture()
        voiceResponder.stopSpeaking()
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
    func deleteSession(_ session: OrbitoaChatSession, at date: Date = Date()) {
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

    func loadMessages(from session: OrbitoaChatSession) {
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
}
