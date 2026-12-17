import Foundation
import SwiftData

/// Named container for grouping Anytime to-dos and thematic checklists.
@Model
public final class TaskList {
    public var id: UUID
    public var name: String
    public var emoji: String
    public var badgeColorRaw: String
    public var category: String
    public var sortOrder: Int
    public var isPinned: Bool
    public var createdAt: Date

    public var badgeColor: OrbitoaBadgeColor {
        get { OrbitoaBadgeColor(rawValue: badgeColorRaw) ?? .lavender }
        set { badgeColorRaw = newValue.rawValue }
    }

    public init(
        id: UUID = UUID(),
        name: String,
        emoji: String = "📋",
        badgeColor: OrbitoaBadgeColor = .lavender,
        category: String = "General",
        sortOrder: Int = 0,
        isPinned: Bool = false,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.emoji = emoji
        self.badgeColorRaw = badgeColor.rawValue
        self.category = category
        self.sortOrder = sortOrder
        self.isPinned = isPinned
        self.createdAt = createdAt
    }
}
