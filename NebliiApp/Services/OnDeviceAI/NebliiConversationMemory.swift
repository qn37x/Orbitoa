import Foundation

/// Single user/assistant turn summary retained for continuity when the local session resets across modes.
public struct NebliiConversationTurnSummary: Equatable, Sendable {
    public let userText: String
    public let assistantReply: String

    public init(userText: String, assistantReply: String) {
        self.userText = userText
        self.assistantReply = assistantReply
    }
}

/// Bounded rolling window of recent turns injected into the system prompt on mode switches.
/// Automatically strips `<think>...</think>` reasoning blocks before persisting assistant turns.
public struct NebliiConversationMemoryWindow: Equatable, Sendable {
    public let maxTurns: Int
    public let maxCharactersPerEntry: Int
    public private(set) var turns: [NebliiConversationTurnSummary] = []

    public init(maxTurns: Int = 6, maxCharactersPerEntry: Int = 280) {
        self.maxTurns = max(1, maxTurns)
        self.maxCharactersPerEntry = max(40, maxCharactersPerEntry)
    }

    /// Appends a sanitized turn summary (stripping `<think>` blocks) and trims oldest turns beyond `maxTurns`.
    public mutating func recordTurn(userText: String, assistantReply: String) {
        let cleanUser = sanitize(NebliiThoughtSanitizer.stripThoughtBlocks(from: userText))
        let cleanAssistant = sanitize(NebliiThoughtSanitizer.stripThoughtBlocks(from: assistantReply))
        guard !cleanUser.isEmpty || !cleanAssistant.isEmpty else {
            return
        }
        turns.append(
            NebliiConversationTurnSummary(
                userText: cleanUser.isEmpty ? "[Media attachment]" : cleanUser,
                assistantReply: cleanAssistant
            )
        )
        if turns.count > maxTurns {
            turns.removeFirst(turns.count - maxTurns)
        }
    }

    /// Clears all stored turn summaries (for example, on explicit conversation reset or release).
    public mutating func clear() {
        turns.removeAll()
    }

    /// Returns `basePrompt` augmented with recent turns when available, or `basePrompt` unchanged when empty.
    public func augmentedSystemPrompt(basePrompt: String) -> String {
        guard !turns.isEmpty else {
            return basePrompt
        }
        let historyLines = turns.map { turn -> String in
            if turn.assistantReply.isEmpty {
                return "User: \(turn.userText)"
            }
            return "User: \(turn.userText)\nAssistant: \(turn.assistantReply)"
        }
        let contextBlock = """
        Recent conversation context (preserve continuity across mode switch):
        \(historyLines.joined(separator: "\n"))
        """
        return "\(basePrompt)\n\n\(contextBlock)"
    }

    private func sanitize(_ raw: String) -> String {
        let collapsed = raw
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
        guard collapsed.count > maxCharactersPerEntry else {
            return collapsed
        }
        let prefix = collapsed.prefix(maxCharactersPerEntry - 1).trimmingCharacters(in: .whitespaces)
        return "\(prefix)…"
    }
}
