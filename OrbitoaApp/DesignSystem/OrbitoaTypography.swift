import SwiftUI

/// Outfit display headings paired with native San Francisco Pro UI typography supporting Dynamic Type.
public enum OrbitoaTypography {
    public static let displayTitle = outfit(size: 34, weight: .semibold, relativeTo: .largeTitle)
    public static let editorialHeadline = outfit(size: 22, weight: .bold, relativeTo: .title2)
    public static let screenNavTitle = outfit(size: 20, weight: .semibold, relativeTo: .headline)
    public static let todoListHeaderActive = outfit(size: 34, weight: .medium, relativeTo: .largeTitle)
    public static let todoListHeaderInactive = outfit(size: 30, weight: .regular, relativeTo: .title)
    public static let editListRowTitle = outfit(size: 20, weight: .medium, relativeTo: .title3)
    public static let timerDigits = Font.system(.largeTitle, design: .rounded, weight: .bold).monospacedDigit()
    public static let sectionPill = Font.system(.caption, design: .default, weight: .bold)
    public static let cardTitle = Font.system(.headline, design: .default, weight: .semibold)
    public static let cardSubtitle = Font.system(.subheadline, design: .default, weight: .regular)
    public static let caption = Font.system(.caption, design: .default, weight: .medium)
    public static let ctaLabel = Font.system(.body, design: .default, weight: .semibold)

    /// Returns a Dynamic-Type-scaled Outfit custom font matching the requested weight.
    public static func outfit(
        size: CGFloat,
        weight: Font.Weight = .semibold,
        relativeTo textStyle: Font.TextStyle
    ) -> Font {
        let fontName: String
        switch weight {
        case .bold, .heavy, .black:
            fontName = "Outfit-Bold"
        case .semibold:
            fontName = "Outfit-SemiBold"
        case .medium:
            fontName = "Outfit-Medium"
        default:
            fontName = "Outfit-Regular"
        }
        return Font.custom(fontName, size: size, relativeTo: textStyle)
    }
}
