import Foundation
import SwiftData

public extension AICompanionViewModel {
    /// Persists the current non-empty conversation into SwiftData chat history.
    @discardableResult
    func saveCurrentSession(in context: ModelContext, updatedAt: Date = Date()) -> AICompanionThreadRecord? {
        guard !messages.isEmpty else { return nil }
        let title = Self.deriveSessionTitle(from: messages)
        let existingRecords = (try? context.fetch(FetchDescriptor<AICompanionThreadRecord>())) ?? []

        if let sessionID = activeSessionID,
           let record = existingRecords.first(where: { $0.id == sessionID }) {
            record.updateMessages(messages, title: title, updatedAt: updatedAt)
            try? context.save()
            return record
        }

        let record = AICompanionThreadRecord(
            id: activeSessionID ?? UUID(),
            title: title,
            updatedAt: updatedAt,
            messages: messages
        )
        activeSessionID = record.id
        context.insert(record)
        try? context.save()
        return record
    }

    /// Saves the current non-empty thread and opens a fresh Screen 01 landing session.
    func startNewSession(in context: ModelContext, referenceDate: Date = Date()) {
        _ = saveCurrentSession(in: context, updatedAt: referenceDate)
        clearConversation()
    }

    /// Loads a persisted thread from SwiftData into the active conversation view.
    func loadSession(_ record: AICompanionThreadRecord) {
        cancelVoiceCapture()
        gemmaService.cancelActiveRecording()
        gemmaService.clearPendingMedia()
        activeSessionID = record.id
        messages = record.decodedMessages()
        draftText = ""
        isThinking = false
        voiceErrorMessage = nil
        statusMessage = nil
        orbMood = messages.isEmpty ? .welcoming : .idle
    }

    static func deriveSessionTitle(from transcript: [AICompanionMessage]) -> String {
        let source = transcript.first(where: { $0.role == .user })?.text
            ?? transcript.first?.text
            ?? "New Chat"
        let compact = source
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "\n", with: " ")
        guard !compact.isEmpty else { return "New Chat" }
        let words = compact.split(separator: " ").prefix(5)
        let title = words.joined(separator: " ")
        return title.count > 40 ? String(title.prefix(40)) : title
    }
}
