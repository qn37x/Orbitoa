import SwiftUI

/// Outfit display headings paired with native San Francisco Pro UI typography supporting Dynamic Type.
public enum OrbitoaTypography {
    // Outfit display & heading scale
    public static let displayTitle = outfit(size: 34, weight: .semibold, relativeTo: .largeTitle)
    public static let sheetHeadline = outfit(size: 28, weight: .semibold, relativeTo: .title)
    public static let moodValueLabel = outfit(size: 24, weight: .medium, relativeTo: .title2)
    public static let editorialHeadline = outfit(size: 22, weight: .bold, relativeTo: .title2)
    public static let sectionHeading = outfit(size: 22, weight: .bold, relativeTo: .title2)
    public static let screenNavTitle = outfit(size: 20, weight: .semibold, relativeTo: .headline)
    public static let modalNavTitle = outfit(size: 18, weight: .semibold, relativeTo: .headline)
    public static let todoListHeaderActive = outfit(size: 34, weight: .medium, relativeTo: .largeTitle)
    public static let todoListHeaderInactive = outfit(size: 30, weight: .regular, relativeTo: .title)
    public static let editListRowTitle = outfit(size: 20, weight: .medium, relativeTo: .title3)

    // Native San Francisco Pro body, controls, and metadata
    public static let timerDigits = Font.system(.largeTitle, design: .rounded, weight: .bold).monospacedDigit()
    public static let sectionPill = Font.system(size: 12, weight: .bold, design: .default)
    public static let cardTitle = Font.system(size: 16, weight: .semibold, design: .default)
    public static let cardSubtitle = Font.system(size: 13, weight: .medium, design: .default)
    public static let chipLabel = Font.system(size: 14, weight: .semibold, design: .default)
    public static let bodyRegular = Font.system(size: 15, weight: .regular, design: .default)
    public static let caption = Font.system(.caption, design: .default, weight: .medium)
    public static let ctaLabel = Font.system(size: 16, weight: .bold, design: .default)
    public static let microLabel = Font.system(size: 11, weight: .semibold, design: .default)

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
