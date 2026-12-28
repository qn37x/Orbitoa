import SwiftUI

/// Grok-Bot-inspired Geist display + Geist Mono tabular metrics paired with native SF Pro UI typography.
public enum LiviiTypography {
    // Geist display & heading scale (open-source SIL OFL alternative to CursorGothic / xVf)
    public static let displayTitle = display(size: 34, weight: .semibold, relativeTo: .largeTitle)
    public static let sheetHeadline = display(size: 28, weight: .semibold, relativeTo: .title)
    public static let moodValueLabel = display(size: 24, weight: .medium, relativeTo: .title2)
    public static let editorialHeadline = display(size: 22, weight: .bold, relativeTo: .title2)
    public static let sectionHeading = display(size: 22, weight: .bold, relativeTo: .title2)
    public static let screenNavTitle = display(size: 20, weight: .semibold, relativeTo: .headline)
    public static let modalNavTitle = display(size: 18, weight: .semibold, relativeTo: .headline)
    public static let todoListHeaderActive = display(size: 34, weight: .medium, relativeTo: .largeTitle)
    public static let todoListHeaderInactive = display(size: 30, weight: .regular, relativeTo: .title)
    public static let editListRowTitle = display(size: 20, weight: .medium, relativeTo: .title3)

    // Geist Mono for timers, badges, and tabular metadata (matches Grok Bot's GeistMono)
    public static let timerDigits = mono(size: 34, weight: .semibold, relativeTo: .largeTitle).monospacedDigit()
    public static let sectionPill = mono(size: 12, weight: .semibold, relativeTo: .caption)
    public static let microLabel = mono(size: 11, weight: .semibold, relativeTo: .caption2)

    // Native San Francisco Pro body, controls, and interactive labels
    public static let cardTitle = Font.system(size: 16, weight: .semibold, design: .default)
    public static let cardSubtitle = Font.system(size: 13, weight: .medium, design: .default)
    public static let chipLabel = Font.system(size: 14, weight: .semibold, design: .default)
    public static let bodyRegular = Font.system(size: 15, weight: .regular, design: .default)
    public static let caption = Font.system(.caption, design: .default, weight: .medium)
    public static let ctaLabel = Font.system(size: 16, weight: .bold, design: .default)

    /// Returns a Dynamic-Type-scaled Geist display font matching the requested weight.
    public static func display(
        size: CGFloat,
        weight: Font.Weight = .semibold,
        relativeTo textStyle: Font.TextStyle
    ) -> Font {
        let fontName: String
        switch weight {
        case .bold, .heavy, .black:
            fontName = "Geist-Bold"
        case .semibold:
            fontName = "Geist-SemiBold"
        case .medium:
            fontName = "Geist-Medium"
        default:
            fontName = "Geist-Regular"
        }
        return Font.custom(fontName, size: size, relativeTo: textStyle)
    }

    /// Returns a Dynamic-Type-scaled Geist Mono font matching the requested weight.
    public static func mono(
        size: CGFloat,
        weight: Font.Weight = .medium,
        relativeTo textStyle: Font.TextStyle
    ) -> Font {
        let fontName: String
        switch weight {
        case .semibold, .bold, .heavy, .black:
            fontName = "GeistMono-SemiBold"
        case .medium:
            fontName = "GeistMono-Medium"
        default:
            fontName = "GeistMono-Regular"
        }
        return Font.custom(fontName, size: size, relativeTo: textStyle)
    }

    /// Backward-compatible alias routing legacy `outfit` call sites to the Geist display scale.
    public static func outfit(
        size: CGFloat,
        weight: Font.Weight = .semibold,
        relativeTo textStyle: Font.TextStyle
    ) -> Font {
        display(size: size, weight: weight, relativeTo: textStyle)
    }
}
