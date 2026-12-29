import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Adaptive color tokens implementing the Grok Bot design system adapted to Cosmic Latte (`#FFF8E7`)
/// with pure-black OLED Dark Mode and warm-paper Light Mode.
public enum LiviiColor {
    // Surfaces — Grok Bot (`--gc-bg-muted`, `--gc-bg-elevated`, `--gc-bg-secondary`) + OLED Dark Mode
    public static let canvas = adaptive(lightHex: "#F9F8F7", darkHex: "#000000")
    public static let elevatedSurface = adaptive(lightHex: "#FEFEFC", darkHex: "#141414")
    public static let oledSurface = adaptive(lightHex: "#FEFEFC", darkHex: "#141414")
    public static let oledElevated = adaptive(lightHex: "#F2EFEA", darkHex: "#1F1F1F")
    public static let lavenderSurface = adaptive(lightHex: "#F5EFE0", darkHex: "#24211B")

    // Brand Accent — Cosmic Latte (`#FFF8E7`) + High-Contrast Ink (`#111111`)
    public static let cosmicLatte = hex("#FFF8E7")
    public static let cosmicLatteInk = hex("#111111")
    public static let cosmicLatteSoft = adaptive(lightHex: "#F5EFE0", darkHex: "#24211B")

    // Legacy warm-accent aliases remapped cleanly to Cosmic Latte mineral tones (zero Mars/terracotta)
    public static let terracotta = adaptive(lightHex: "#2C2C2B", darkHex: "#FFF8E7")
    public static let terracottaPressed = adaptive(lightHex: "#1F1F1F", darkHex: "#E8DFCE")
    public static let terracottaSoft = adaptive(lightHex: "#F5EFE0", darkHex: "#24211B")

    // Primary Interactive Accent — Grok Bot `--primary` in Light, Cosmic Latte in Dark
    public static let warmCream = adaptive(lightHex: "#1F1F1F", darkHex: "#FFF8E7")
    public static let warmCreamSoft = adaptive(lightHex: "#F5EFE0", darkHex: "#24211B")
    public static let periwinkleAccent = adaptive(lightHex: "#1F1F1F", darkHex: "#FFF8E7")
    public static let periwinkleSoft = adaptive(lightHex: "#EAE6DC", darkHex: "#26241F")

    // Typography Ink Hierarchy — Grok Bot `--gc-fg-primary/secondary/tertiary`
    public static let primaryInk = adaptive(lightHex: "#2C2C2B", darkHex: "#FCFCFC")
    public static let secondaryInk = adaptive(lightHex: "#7E7A74", darkHex: "#9E9E9E")
    public static let tertiaryInk = adaptive(lightHex: "#A29E98", darkHex: "#858585")

    // Hairline Borders — Grok Bot `--gc-border` & `--gc-border-control`
    public static let divider = adaptive(lightHex: "#E6E5E3", darkHex: "#FFFFFF14")
    public static let hairlineBorder = adaptive(lightHex: "#E6E5E3", darkHex: "#FFFFFF14")
    public static let controlBorder = adaptive(lightHex: "#D4D3CF", darkHex: "#FFFFFF24")

    // Semantic Status & Canvas Helpers
    public static let destructive = adaptive(lightHex: "#D94452", darkHex: "#FF6B7B")
    public static let success = adaptive(lightHex: "#1D9A5C", darkHex: "#34C97E")
    public static let aiCanvas = adaptive(lightHex: "#FAF7F0", darkHex: "#000000")
    public static let invertedInk = adaptive(lightHex: "#FFF8E7", darkHex: "#111111")

    // Chat Bubble Surfaces (Grok Bot high-contrast user bubble vs. calm surface assistant bubble)
    public static let userBubbleFill = adaptive(lightHex: "#1F1F1F", darkHex: "#FFF8E7")
    public static let userBubbleInk = adaptive(lightHex: "#FEFEFC", darkHex: "#111111")

    // Priority & warm monochrome time-of-day section pill surfaces
    public static let priorityHighSurface = adaptive(lightHex: "#F8ECEE", darkHex: "#382125")
    public static let priorityHighInk = adaptive(lightHex: "#A83244", darkHex: "#F5B8C1")
    public static let priorityMediumSurface = adaptive(lightHex: "#F7F0DC", darkHex: "#362E1C")
    public static let priorityMediumInk = adaptive(lightHex: "#8C6518", darkHex: "#F2DAA0")
    public static let priorityLowSurface = adaptive(lightHex: "#ECEFF3", darkHex: "#222830")
    public static let priorityLowInk = adaptive(lightHex: "#44586E", darkHex: "#C7D3E2")

    public static let morningPillSurface = adaptive(lightHex: "#F5EFE0", darkHex: "#2A261D")
    public static let afternoonPillSurface = adaptive(lightHex: "#EFECE6", darkHex: "#22211E")
    public static let eveningPillSurface = adaptive(lightHex: "#EAEAE8", darkHex: "#1B1B1D")
    public static let anytimePillSurface = adaptive(lightHex: "#F2EFEA", darkHex: "#1C1C1C")

    // Semantic icon badge fills paired with `#111111` ink
    public static let badgeButter = hex("#F4E9B8")
    public static let badgeSage = hex("#D7E7D0")
    public static let badgeSky = hex("#C7E2F0")
    public static let badgeCream = hex("#FFF8E7")

    /// Returns the top and bottom mood check-in canvas gradient stops for a 1...7 step in Dark Mode.
    public static func moodCanvasColors(for step: Int) -> [Color] {
        moodCanvasColors(for: step, colorScheme: .dark)
    }

    /// Returns adaptive Grok Bot × Cosmic Latte gradient stops for a 1...7 mood check-in step.
    public static func moodCanvasColors(for step: Int, colorScheme: ColorScheme) -> [Color] {
        if colorScheme == .light {
            switch step {
            case 1: return [hex("#EAE9E6"), hex("#E2E0DC")]
            case 2: return [hex("#EFECE8"), hex("#E7E4DF")]
            case 3: return [hex("#F3F0EA"), hex("#EBE7DF")]
            case 4: return [hex("#F9F8F7"), hex("#F2EFEA")]
            case 5: return [hex("#FAF6EC"), hex("#F3ECDC")]
            case 6: return [hex("#FCF7E8"), hex("#F5ECD6")]
            default: return [hex("#FFF8E7"), hex("#F5ECD4")]
            }
        }
        switch step {
        case 1: return [hex("#121211"), hex("#000000")]
        case 2: return [hex("#151514"), hex("#000000")]
        case 3: return [hex("#181715"), hex("#000000")]
        case 4: return [hex("#1B1916"), hex("#000000")]
        case 5: return [hex("#201D17"), hex("#000000")]
        case 6: return [hex("#262219"), hex("#000000")]
        default: return [hex("#2D271B"), hex("#000000")]
        }
    }

    /// Returns the Cosmic Latte squircle fill color for a 1...7 mood check-in step.
    public static func moodOrbColor(for step: Int) -> Color {
        switch step {
        case 1: return hex("#3A3834")
        case 2: return hex("#5C5852")
        case 3: return hex("#9A9387")
        case 4: return hex("#E5DCC9")
        case 5: return hex("#F2E8D2")
        case 6: return hex("#FAF1DC")
        default: return cosmicLatte
        }
    }

    /// Converts a hex string (`#RRGGBB` or `#RRGGBBAA`) into a SwiftUI `Color`.
    public static func hex(_ hex: String) -> Color {
        let components = parseHexComponents(hex)
        return Color(
            .sRGB,
            red: components.red,
            green: components.green,
            blue: components.blue,
            opacity: components.alpha
        )
    }

    private static func adaptive(lightHex: String, darkHex: String) -> Color {
        #if canImport(UIKit)
        let lightComponents = parseHexComponents(lightHex)
        let darkComponents = parseHexComponents(darkHex)
        return Color(
            uiColor: UIColor { traits in
                let chosen = traits.userInterfaceStyle == .dark ? darkComponents : lightComponents
                return UIColor(
                    red: chosen.red,
                    green: chosen.green,
                    blue: chosen.blue,
                    alpha: chosen.alpha
                )
            }
        )
        #else
        return hex(lightHex)
        #endif
    }

    private struct RGBAComponents {
        let red: Double
        let green: Double
        let blue: Double
        let alpha: Double

        static let fallback = RGBAComponents(red: 1.0, green: 0.973, blue: 0.906, alpha: 1.0)
    }

    private static func parseHexComponents(_ raw: String) -> RGBAComponents {
        let cleaned = raw
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "#", with: "")
        guard !cleaned.isEmpty, cleaned.allSatisfy(\.isHexDigit) else {
            return .fallback
        }
        var value: UInt64 = 0
        guard Scanner(string: cleaned).scanHexInt64(&value) else {
            return .fallback
        }

        switch cleaned.count {
        case 6:
            let red = Double((value >> 16) & 0xFF) / 255.0
            let green = Double((value >> 8) & 0xFF) / 255.0
            let blue = Double(value & 0xFF) / 255.0
            return RGBAComponents(red: red, green: green, blue: blue, alpha: 1.0)
        case 8:
            let red = Double((value >> 24) & 0xFF) / 255.0
            let green = Double((value >> 16) & 0xFF) / 255.0
            let blue = Double((value >> 8) & 0xFF) / 255.0
            let alpha = Double(value & 0xFF) / 255.0
            return RGBAComponents(red: red, green: green, blue: blue, alpha: alpha)
        default:
            return .fallback
        }
    }
}

/// Calm low-saturation squircle icon badge palette (lavender/cream map to Cosmic Latte).
public enum LiviiBadgeColor: String, CaseIterable, Codable, Sendable, Identifiable {
    case butter
    case sky
    case sage
    case lavender
    case cream
    case blush
    case peach
    case mint

    public var id: String { rawValue }

    public var hexValue: String {
        switch self {
        case .butter:
            return "#F4E9B8"
        case .sky:
            return "#D7E4EE"
        case .sage:
            return "#DCE8D7"
        case .lavender:
            return "#FFF8E7"
        case .cream:
            return "#FFF8E7"
        case .blush:
            return "#F3DFCE"
        case .peach:
            return "#F3DFCE"
        case .mint:
            return "#DCE8D7"
        }
    }

    public var fillColor: Color {
        LiviiColor.hex(hexValue)
    }

    public var foregroundColor: Color {
        LiviiColor.cosmicLatteInk
    }

    public var displayName: String {
        switch self {
        case .butter:
            return "Butter"
        case .sky:
            return "Sky"
        case .sage:
            return "Sage"
        case .lavender:
            return "Latte"
        case .cream:
            return "Cream"
        case .blush:
            return "Blush"
        case .peach:
            return "Peach"
        case .mint:
            return "Mint"
        }
    }
}

/// Spacing scale in points.
public enum LiviiSpacing {
    public static let xxs: CGFloat = 4
    public static let xs: CGFloat = 8
    public static let sm: CGFloat = 12
    public static let md: CGFloat = 16
    public static let lg: CGFloat = 20
    public static let xl: CGFloat = 24
    public static let xxl: CGFloat = 32
}

/// Continuous squircle corner radius tokens aligned with Grok Bot surfaces.
public enum LiviiRadius {
    public static let sm: CGFloat = 12
    public static let md: CGFloat = 16
    public static let card: CGFloat = 20
    public static let routineCard: CGFloat = 22
    public static let sheet: CGFloat = 28
    public static let pill: CGFloat = 999
}

public extension Color {
    /// Initializes a SwiftUI `Color` from a hex string.
    init(hex: String) {
        self = LiviiColor.hex(hex)
    }
}
