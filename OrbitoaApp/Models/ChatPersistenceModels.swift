import Foundation
import SwiftData

/// Persisted local chat session grouping Orbitoa AI messages with cascade deletion.
@Model
public final class OrbitoaChatSession {
    public var id: UUID
    public var title: String
    public var createdAt: Date
    public var updatedAt: Date

    @Relationship(deleteRule: .cascade, inverse: \OrbitoaChatMessage.session)
    public var messages: [OrbitoaChatMessage] = []

    public var orderedMessages: [OrbitoaChatMessage] {
        messages.sorted { lhs, rhs in
            if lhs.sortOrder != rhs.sortOrder {
                return lhs.sortOrder < rhs.sortOrder
            }
            return lhs.timestamp < rhs.timestamp
        }
    }

    public init(
        id: UUID = UUID(),
        title: String = "New Chat",
        createdAt: Date = Date(),
        updatedAt: Date? = nil
    ) {
        self.id = id
        self.title = title
        self.createdAt = createdAt
        self.updatedAt = updatedAt ?? createdAt
    }
}

/// Persisted message inside a `OrbitoaChatSession` storing role, text, timestamp, and optional metadata.
@Model
public final class OrbitoaChatMessage {
    public var id: UUID
    public var roleRaw: String
    public var content: String
    public var timestamp: Date
    public var sortOrder: Int
    public var metadataJSON: Data?
    public var session: OrbitoaChatSession?

    public var role: AICompanionRole {
        get { AICompanionRole(rawValue: roleRaw) ?? .assistant }
        set { roleRaw = newValue.rawValue }
    }

    public init(
        id: UUID = UUID(),
        role: AICompanionRole,
        content: String,
        timestamp: Date = Date(),
        sortOrder: Int = 0,
        metadataJSON: Data? = nil,
        session: OrbitoaChatSession? = nil
    ) {
        self.id = id
        self.roleRaw = role.rawValue
        self.content = content
        self.timestamp = timestamp
        self.sortOrder = sortOrder
        self.metadataJSON = metadataJSON
        self.session = session
    }
}
