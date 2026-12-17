import Foundation
import SwiftData

/// Persisted local chat session grouping Yolloa AI messages with cascade deletion.
@Model
public final class YolloaChatSession {
    public var id: UUID
    public var title: String
    public var createdAt: Date
    public var updatedAt: Date

    @Relationship(deleteRule: .cascade, inverse: \YolloaChatMessage.session)
    public var messages: [YolloaChatMessage] = []

    public var orderedMessages: [YolloaChatMessage] {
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

/// Persisted message inside a `YolloaChatSession` storing role, text, timestamp, and optional metadata.
@Model
public final class YolloaChatMessage {
    public var id: UUID
    public var roleRaw: String
    public var content: String
    public var timestamp: Date
    public var sortOrder: Int
    public var metadataJSON: Data?
    public var session: YolloaChatSession?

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
        session: YolloaChatSession? = nil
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
