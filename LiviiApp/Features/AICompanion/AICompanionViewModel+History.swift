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

    /// Starts a fresh unsaved chat draft without persisting an empty session until the first user message is sent.
    @discardableResult
    func startNewChat(at date: Date = Date()) -> LiviiChatSession? {
        sessionGeneration += 1
        activeTurnTask?.cancel()
        activeTurnTask = nil
        cancelVoiceCapture()
        cancelEmpatheticVoiceCapture()
        voiceResponder.stopSpeaking()
        companionService.clearPendingMedia()
        draftText = ""
        voiceErrorMessage = nil
        statusMessage = nil
        isThinking = false
        orbMood = .waving

        activeSession = nil
        activeSessionID = nil
        if let store = chatHistoryStore {
            pruneEmptySessions(in: store)
            chatSessions = store.fetchSessions().filter { !$0.messages.isEmpty }
        }

        messages = [Self.makeWelcomeMessage(at: date)]
        Task { await companionService.resetConversation() }
        return nil
    }

    /// Switches the active conversation to `session`, loading its persisted messages and resetting engine context.
    func selectSession(_ session: LiviiChatSession) {
        sessionGeneration += 1
        activeTurnTask?.cancel()
        activeTurnTask = nil
        cancelVoiceCapture()
        cancelEmpatheticVoiceCapture()
        voiceResponder.stopSpeaking()
        companionService.clearPendingMedia()
        draftText = ""
        voiceErrorMessage = nil
        statusMessage = nil
        isThinking = false
        orbMood = .waving

        activeSession = session
        activeSessionID = session.id
        loadMessages(from: session)
        if let store = chatHistoryStore {
            chatSessions = store.fetchSessions().filter { !$0.messages.isEmpty }
        }
        Task { await companionService.resetConversation() }
    }

    /// Deletes `session` from persistence, switching to the next non-empty session or a fresh unsaved draft.
    func deleteSession(_ session: LiviiChatSession, at date: Date = Date()) {
        guard let store = chatHistoryStore else { return }
        let wasActive = (session.id == activeSessionID)
        store.deleteSession(session)
        let remaining = store.fetchSessions().filter { !$0.messages.isEmpty }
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
        pruneEmptySessions(in: store)
            if hasUserConversation {
            let pendingMessages = conversationMessages
            let session = store.createSession(at: pendingMessages.first?.timestamp ?? Date())
            activeSession = session
            activeSessionID = session.id
            for message in pendingMessages {
                store.appendMessage(message, to: session)
            }
            chatSessions = store.fetchSessions().filter { !$0.messages.isEmpty }
            return
            }
        let existing = store.fetchSessions().filter { !$0.messages.isEmpty }
        chatSessions = existing
        if let latest = existing.first {
            activeSession = latest
            activeSessionID = latest.id
            loadMessages(from: latest)
        } else {
            activeSession = nil
            activeSessionID = nil
            messages = [Self.makeWelcomeMessage()]
        }
    }

    func pruneEmptySessions(in store: ChatHistoryStore) {
        let allSessions = store.fetchSessions()
        for session in allSessions where session.messages.isEmpty {
            store.deleteSession(session)
        }
    }

    func loadMessages(from session: LiviiChatSession) {
        let restored = session.orderedMessages.map { $0.toCompanionMessage() }
        messages = restored.isEmpty ? [Self.makeWelcomeMessage(at: session.createdAt)] : restored
    }

    func persistAppendedMessage(_ message: AICompanionMessage) {
        guard let store = chatHistoryStore else { return }
        let session = activeSession ?? store.createSession(at: message.timestamp)
        activeSession = session
        activeSessionID = session.id
        store.appendMessage(message, to: session)
        chatSessions = store.fetchSessions().filter { !$0.messages.isEmpty }
    }

    func persistUpdatedMessage(_ message: AICompanionMessage) {
        guard let store = chatHistoryStore, let session = activeSession else { return }
        store.updateMessage(message, in: session)
        chatSessions = store.fetchSessions().filter { !$0.messages.isEmpty }
    }
}
