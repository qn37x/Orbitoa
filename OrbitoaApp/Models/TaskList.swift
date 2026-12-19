import Foundation
import SwiftData

/// Named container for grouping Anytime to-dos and thematic checklists.
@Model
public final class TaskList {
    public var id: UUID
    public var name: String
    public var details: String = ""
    public var emoji: String
    public var badgeColorRaw: String
    public var category: String
    public var sortOrder: Int
    public var isPinned: Bool
    public var createdAt: Date

    public var badgeColor: OrbitoaBadgeColor {
        get { OrbitoaBadgeColor(rawValue: badgeColorRaw) ?? .cream }
        set { badgeColorRaw = newValue.rawValue }
    }

    public init(
        id: UUID = UUID(),
        name: String,
        details: String = "",
        emoji: String = "📋",
        badgeColor: OrbitoaBadgeColor = .cream,
        category: String = "General",
        sortOrder: Int = 0,
        isPinned: Bool = false,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.details = details
        self.emoji = emoji
        self.badgeColorRaw = badgeColor.rawValue
        self.category = category
        self.sortOrder = sortOrder
        self.isPinned = isPinned
        self.createdAt = createdAt
    }
}
