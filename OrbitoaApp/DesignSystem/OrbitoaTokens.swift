import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Adaptive color tokens aligned with Orbitoa's daylight and pure-black OLED dark palette.
public enum OrbitoaColor {
    public static let canvas = adaptive(lightHex: "#FAF9FC", darkHex: "#000000")
    public static let elevatedSurface = adaptive(lightHex: "#FFFFFF", darkHex: "#141414")
    public static let oledSurface = adaptive(lightHex: "#FFFFFF", darkHex: "#141414")
    public static let oledElevated = adaptive(lightHex: "#F2F2F7", darkHex: "#1F1F1F")
    public static let lavenderSurface = adaptive(lightHex: "#F2F2F7", darkHex: "#1F1F1F")
    public static let cosmicLatte = hex("#FFF8E7")
    public static let cosmicLatteInk = hex("#111111")
    public static let warmCream = adaptive(lightHex: "#111111", darkHex: "#FFF8E7")
    public static let warmCreamSoft = adaptive(lightHex: "#EFE9D5", darkHex: "#2A2720")
    public static let periwinkleAccent = adaptive(lightHex: "#111111", darkHex: "#FFF8E7")
    public static let periwinkleSoft = adaptive(lightHex: "#E5E5EA", darkHex: "#2C2C2E")
    public static let primaryInk = adaptive(lightHex: "#141418", darkHex: "#FFFFFF")
    public static let secondaryInk = adaptive(lightHex: "#5A5966", darkHex: "#A1A1A6")
    public static let tertiaryInk = adaptive(lightHex: "#8C8A99", darkHex: "#6E6E73")
    public static let divider = adaptive(lightHex: "#E5E5EA", darkHex: "#262626")
    public static let hairlineBorder = adaptive(lightHex: "#1111111F", darkHex: "#FFFFFF17")
    public static let destructive = adaptive(lightHex: "#D94452", darkHex: "#FF6B7B")
    public static let success = adaptive(lightHex: "#239B56", darkHex: "#47C983")
    public static let aiCanvas = adaptive(lightHex: "#0A0A0A", darkHex: "#000000")
    public static let aiGlow = adaptive(lightHex: "#1A1A1A", darkHex: "#141414")
    public static let aiBubble = adaptive(lightHex: "#1F1F1F", darkHex: "#1F1F1F")
    public static let aiUserBubble = adaptive(lightHex: "#262626", darkHex: "#262626")
    public static let invertedInk = adaptive(lightHex: "#FFFFFF", darkHex: "#111111")

    // Muted priority & section pill surfaces for pure-black OLED mode
    public static let priorityHighSurface = adaptive(lightHex: "#FDECEF", darkHex: "#47232A")
    public static let priorityHighInk = adaptive(lightHex: "#B53045", darkHex: "#F7B7C1")
    public static let priorityMediumSurface = adaptive(lightHex: "#FDF4DD", darkHex: "#46391C")
    public static let priorityMediumInk = adaptive(lightHex: "#9A6B13", darkHex: "#F3D999")
    public static let priorityLowSurface = adaptive(lightHex: "#EAF0F7", darkHex: "#27313D")
    public static let priorityLowInk = adaptive(lightHex: "#3C5570", darkHex: "#CBD8E8")
    public static let morningPillSurface = adaptive(lightHex: "#FDF3D7", darkHex: "#5C4B24")
    public static let afternoonPillSurface = adaptive(lightHex: "#FCEAED", darkHex: "#5B373E")
    public static let eveningPillSurface = adaptive(lightHex: "#ECEEFB", darkHex: "#292D46")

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

    private static func parseHexComponents(_ raw: String) -> (red: Double, green: Double, blue: Double, alpha: Double) {
        let cleaned = raw
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "#", with: "")
        guard !cleaned.isEmpty, cleaned.allSatisfy(\.isHexDigit) else {
            return (0.545, 0.471, 1.0, 1.0)
        }
        var value: UInt64 = 0
        guard Scanner(string: cleaned).scanHexInt64(&value) else {
            return (0.545, 0.471, 1.0, 1.0)
        }

        switch cleaned.count {
        case 6:
            let red = Double((value >> 16) & 0xFF) / 255.0
            let green = Double((value >> 8) & 0xFF) / 255.0
            let blue = Double(value & 0xFF) / 255.0
            return (red, green, blue, 1.0)
        case 8:
            let red = Double((value >> 24) & 0xFF) / 255.0
            let green = Double((value >> 16) & 0xFF) / 255.0
            let blue = Double((value >> 8) & 0xFF) / 255.0
            let alpha = Double(value & 0xFF) / 255.0
            return (red, green, blue, alpha)
        default:
            return (0.545, 0.471, 1.0, 1.0)
        }
    }
}

/// Pastel category badge palette for task icons and routines.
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
            return "#FFF2B2"
        case .sky:
            return "#D6ECFF"
        case .sage:
            return "#DCEFE0"
        case .lavender:
            return "#FFF8E7"
        case .cream:
            return "#F9F3E5"
        case .blush:
            return "#FFE0E9"
        case .peach:
            return "#FFE6D4"
        case .mint:
            return "#D7F5EE"
        }
    }

    public var fillColor: Color {
        OrbitoaColor.hex(hexValue)
    }

    public var foregroundColor: Color {
        OrbitoaColor.hex("#141418")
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
    public static let sheet: CGFloat = 28
    public static let pill: CGFloat = 999
}

public extension Color {
    /// Initializes a SwiftUI `Color` from a hex string.
    init(hex: String) {
        self = OrbitoaColor.hex(hex)
    }
}