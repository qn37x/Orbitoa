import SwiftUI

/// Clean sans-serif display and SF Pro UI typography tokens supporting Dynamic Type.
public enum OrbitoaTypography {
    public static let displayTitle = Font.system(.largeTitle, design: .default, weight: .bold)
    public static let editorialHeadline = Font.system(.title2, design: .default, weight: .semibold)
    public static let timerDigits = Font.system(.largeTitle, design: .rounded, weight: .bold).monospacedDigit()
    public static let sectionPill = Font.system(.caption, design: .default, weight: .bold)
    public static let cardTitle = Font.system(.headline, design: .default, weight: .semibold)
    public static let cardSubtitle = Font.system(.subheadline, design: .default, weight: .regular)
    public static let caption = Font.system(.caption, design: .default, weight: .medium)
    public static let ctaLabel = Font.system(.body, design: .default, weight: .semibold)
}
