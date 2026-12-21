import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Adaptive color tokens aligned with Orbitoa's daylight and pure-black OLED dark palette.
public enum OrbitoaColor {
    public static let canvas = adaptive(lightHex: "#FAF9F6", darkHex: "#000000")
    public static let elevatedSurface = adaptive(lightHex: "#FFFFFF", darkHex: "#141414")
    public static let oledSurface = adaptive(lightHex: "#FFFFFF", darkHex: "#141414")
    public static let oledElevated = adaptive(lightHex: "#F2F0EA", darkHex: "#1F1F1F")
    public static let lavenderSurface = adaptive(lightHex: "#F2F0EA", darkHex: "#1F1F1F")
    public static let cosmicLatte = hex("#FFF8E7")
    public static let cosmicLatteInk = hex("#111111")
    public static let warmCream = adaptive(lightHex: "#111111", darkHex: "#FFF8E7")
    public static let warmCreamSoft = adaptive(lightHex: "#EFE9D5", darkHex: "#2A2720")
    public static let periwinkleAccent = adaptive(lightHex: "#111111", darkHex: "#FFF8E7")
    public static let periwinkleSoft = adaptive(lightHex: "#E5E5EA", darkHex: "#2C2C2E")
    public static let primaryInk = adaptive(lightHex: "#111111", darkHex: "#F7F6F2")
    public static let secondaryInk = adaptive(lightHex: "#57575C", darkHex: "#A3A3A8")
    public static let tertiaryInk = adaptive(lightHex: "#6C6C72", darkHex: "#8E8E93")
    public static let divider = adaptive(lightHex: "#1111111F", darkHex: "#FFFFFF1A")
    public static let hairlineBorder = adaptive(lightHex: "#1111111F", darkHex: "#FFFFFF1A")
    public static let destructive = adaptive(lightHex: "#D94452", darkHex: "#FF6B7B")
    public static let success = adaptive(lightHex: "#239B56", darkHex: "#47C983")
    public static let aiCanvas = adaptive(lightHex: "#0A0A0A", darkHex: "#000000")
    public static let aiGlow = adaptive(lightHex: "#1A1A1A", darkHex: "#141414")
    public static let aiBubble = adaptive(lightHex: "#1F1F1F", darkHex: "#1F1F1F")
    public static let aiUserBubble = adaptive(lightHex: "#262626", darkHex: "#262626")
    public static let invertedInk = adaptive(lightHex: "#FFFFFF", darkHex: "#111111")

    // Priority & zero-purple time-of-day section pill surfaces
    public static let priorityHighSurface = adaptive(lightHex: "#FDECEF", darkHex: "#47232A")
    public static let priorityHighInk = adaptive(lightHex: "#B53045", darkHex: "#F7B7C1")
    public static let priorityMediumSurface = adaptive(lightHex: "#FDF4DD", darkHex: "#46391C")
    public static let priorityMediumInk = adaptive(lightHex: "#9A6B13", darkHex: "#F3D999")
    public static let priorityLowSurface = adaptive(lightHex: "#EAF0F7", darkHex: "#27313D")
    public static let priorityLowInk = adaptive(lightHex: "#3C5570", darkHex: "#CBD8E8")

    public static let morningPillSurface = adaptive(lightHex: "#F4E9B8", darkHex: "#6E694C")
    public static let afternoonPillSurface = adaptive(lightHex: "#EAE6DD", darkHex: "#2B2A26")
    public static let eveningPillSurface = adaptive(lightHex: "#E3E5E8", darkHex: "#1F2124")
    public static let anytimePillSurface = adaptive(lightHex: "#ECEAE4", darkHex: "#1C1C1E")

    // Semantic icon badge fills paired with `#111111` ink
    public static let badgeButter = hex("#F4E9B8")
    public static let badgeSage = hex("#D7E7D0")
    public static let badgeSky = hex("#C7E2F0")
    public static let badgePeach = hex("#F5D6C3")
    public static let badgeCream = hex("#FFF8E7")

    /// Returns the top and bottom OLED gradient stops for a 1...7 mood check-in step.
    public static func moodCanvasColors(for step: Int) -> [Color] {
        switch step {
        case 1:
            return [hex("#26231D"), hex("#0D0C0A")]
        case 2:
            return [hex("#1C2533"), hex("#0B0E14")]
        case 3:
            return [hex("#22303C"), hex("#0B0F14")]
        case 4:
            return [hex("#1D353A"), hex("#0A1113")]
        case 5:
            return [hex("#29331D"), hex("#0E110A")]
        case 6:
            return [hex("#3A3319"), hex("#121008")]
        default:
            return [hex("#3D261A"), hex("#120C08")]
        }
    }

    /// Returns the orb fill color for a 1...7 mood check-in step (step 1 uses Cosmic Latte `#FFF8E7`).
    public static func moodOrbColor(for step: Int) -> Color {
        switch step {
        case 1:
            return cosmicLatte
        case 2:
            return hex("#8CB4F0")
        case 3:
            return hex("#9FD4F5")
        case 4:
            return hex("#C5EEF5")
        case 5:
            return hex("#CFE89B")
        case 6:
            return hex("#F7DF86")
        default:
            return hex("#F79D71")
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

/// Pastel category badge palette for task icons and routines (zero purple; lavender maps to Cosmic Latte).
public enum OrbitoaBadgeColor: String, CaseIterable, Codable, Sendable, Identifiable {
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
            return "#C7E2F0"
        case .sage:
            return "#D7E7D0"
        case .lavender:
            return "#FFF8E7"
        case .cream:
            return "#FFF8E7"
        case .blush:
            return "#F5D6C3"
        case .peach:
            return "#F5D6C3"
        case .mint:
            return "#D7E7D0"
        }
    }

    public var fillColor: Color {
        OrbitoaColor.hex(hexValue)
    }

    public var foregroundColor: Color {
        OrbitoaColor.cosmicLatteInk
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
public enum OrbitoaSpacing {
    public static let xxs: CGFloat = 4
    public static let xs: CGFloat = 8
    public static let sm: CGFloat = 12
    public static let md: CGFloat = 16
    public static let lg: CGFloat = 20
    public static let xl: CGFloat = 24
    public static let xxl: CGFloat = 32
}

/// Corner radius tokens for cards, sheets, and floating pills.
public enum OrbitoaRadius {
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
        self = OrbitoaColor.hex(hex)
    }
}
