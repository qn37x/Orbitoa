import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Display (Outfit) and SF Pro UI typography tokens supporting Dynamic Type.
public enum YolloaTypography {
    public static let displayTitle = Font.system(.largeTitle, design: .serif, weight: .bold)
    public static let editorialHeadline = Font.system(.title2, design: .serif, weight: .semibold)
    public static let timerDigits = Font.system(.largeTitle, design: .serif, weight: .bold).monospacedDigit()
    public static let sectionPill = Font.system(.caption, design: .default, weight: .bold)
    public static let cardTitle = Font.system(.headline, design: .default, weight: .semibold)
    public static let cardSubtitle = Font.system(.subheadline, design: .default, weight: .regular)
    public static let caption = Font.system(.caption, design: .default, weight: .medium)
    public static let ctaLabel = Font.system(.body, design: .default, weight: .semibold)

    // MARK: - AI Companion Display (Outfit)
    public static let aiHeroHeadline = outfitFont(
        name: "Outfit-SemiBold",
        size: 27,
        relativeTo: .title,
        fallbackWeight: .semibold
    )
    public static let aiDrawerTitle = outfitFont(
        name: "Outfit-Bold",
        size: 23,
        relativeTo: .title2,
        fallbackWeight: .bold
    )
    public static let aiTopBadge = outfitFont(
        name: "Outfit-Bold",
        size: 13,
        relativeTo: .caption,
        fallbackWeight: .bold
    )

    // MARK: - AI Companion Body & Controls (Native SF Pro)
    public static let aiMessageBody = Font.system(size: 16, weight: .regular, design: .default)
    public static let aiComposerInput = Font.system(size: 16, weight: .regular, design: .default)
    public static let aiQuickPrompt = Font.system(size: 15, weight: .medium, design: .default)
    public static let aiPillAction = Font.system(size: 15, weight: .semibold, design: .default)
    public static let aiLanguagePill = Font.system(size: 12, weight: .semibold, design: .default)
    public static let aiHistoryRowTitle = Font.system(size: 16, weight: .semibold, design: .default)
    public static let aiHistoryRowDate = Font.system(size: 14, weight: .regular, design: .default)

    private static func outfitFont(
        name: String,
        size: CGFloat,
        relativeTo textStyle: Font.TextStyle,
        fallbackWeight: Font.Weight
    ) -> Font {
        #if canImport(UIKit)
        if UIFont(name: name, size: size) != nil {
            return Font.custom(name, size: size, relativeTo: textStyle)
        }
        #endif
        return Font.system(size: size, weight: fallbackWeight, design: .default)
    }
}
