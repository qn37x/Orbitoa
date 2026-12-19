import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Adaptive color tokens aligned with Orbitoa's OLED dark surfaces and Cosmic Latte accent palette.
public enum YolloaColor {
    public static let cosmicLatte = hex("#FFF8E7")
    public static let cosmicLatteInk = hex("#111111")
    public static let cosmicLatteBorder = hex("#111111").opacity(0.12)

    public static let canvas = adaptive(lightHex: "#FAF9F5", darkHex: "#000000")
    public static let elevatedSurface = adaptive(lightHex: "#FFFFFF", darkHex: "#181818")
    public static let lavenderSurface = adaptive(lightHex: "#F5EFE0", darkHex: "#262629")
    public static let periwinkleAccent = adaptive(lightHex: "#111111", darkHex: "#FFF8E7")
    public static let periwinkleSoft = adaptive(lightHex: "#FFF8E7", darkHex: "#262629")
    public static let primaryInk = adaptive(lightHex: "#111111", darkHex: "#FFFFFF")
    public static let secondaryInk = adaptive(lightHex: "#5A5960", darkHex: "#9A9A9F")
    public static let tertiaryInk = adaptive(lightHex: "#8C8A94", darkHex: "#8E8E93")
    public static let divider = adaptive(lightHex: "#E8E4DA", darkHex: "#262629")
    public static let destructive = adaptive(lightHex: "#D94452", darkHex: "#FF6B7B")
    public static let success = adaptive(lightHex: "#239B56", darkHex: "#47C983")

    public static let aiCanvas = hex("#000000")
    public static let aiGlow = hex("#FFF8E7").opacity(0.10)
    public static let aiDrawerCanvas = hex("#121212")
    public static let aiSurfaceElevated = hex("#181818")
    public static let aiControlSurface = hex("#262629")
    public static let aiSurfaceBorder = Color.white.opacity(0.12)
    public static let aiUserBubble = hex("#1A1A1A")
    public static let aiUserBubbleBorder = Color.white.opacity(0.10)
    public static let aiBubble = hex("#FFF8E7")
    public static let aiSecondaryInk = hex("#9A9A9F")
    public static let aiQuickPromptInk = hex("#B0B0B8")
    public static let aiInactiveDockInk = hex("#8E8E93")
    public static let invertedInk = adaptive(lightHex: "#FFFFFF", darkHex: "#111111")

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
public enum YolloaBadgeColor: String, CaseIterable, Codable, Sendable, Identifiable {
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
            return "#E8E2FF"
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
        YolloaColor.hex(hexValue)
    }

    public var foregroundColor: Color {
        YolloaColor.hex("#141418")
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
            return "Lavender"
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
public enum YolloaSpacing {
    public static let xxs: CGFloat = 4
    public static let xs: CGFloat = 8
    public static let sm: CGFloat = 12
    public static let md: CGFloat = 16
    public static let lg: CGFloat = 20
    public static let xl: CGFloat = 24
    public static let xxl: CGFloat = 32
}

/// Corner radius tokens for cards, sheets, and floating pills.
public enum YolloaRadius {
    public static let sm: CGFloat = 12
    public static let md: CGFloat = 16
    public static let card: CGFloat = 20
    public static let sheet: CGFloat = 28
    public static let pill: CGFloat = 999
}

public extension Color {
    /// Initializes a SwiftUI `Color` from a hex string.
    init(hex: String) {
        self = YolloaColor.hex(hex)
    }
}
