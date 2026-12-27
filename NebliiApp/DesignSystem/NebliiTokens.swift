import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Adaptive color tokens aligned with Neblii's daylight and pure-black OLED dark palette.
public enum NebliiColor {
    public static let canvas = adaptive(lightHex: "#FAF7F0", darkHex: "#000000")
    public static let elevatedSurface = adaptive(lightHex: "#FFFFFF", darkHex: "#141414")
    public static let oledSurface = adaptive(lightHex: "#FFFFFF", darkHex: "#141414")
    public static let oledElevated = adaptive(lightHex: "#F2EFE7", darkHex: "#1F1F1F")
    public static let lavenderSurface = adaptive(lightHex: "#F2EFE7", darkHex: "#1F1F1F")
    public static let cosmicLatte = hex("#FFF8E7")
    public static let cosmicLatteInk = hex("#111111")
    public static let terracotta = adaptive(lightHex: "#D96B43", darkHex: "#E68B5C")
    public static let terracottaPressed = adaptive(lightHex: "#C9613B", darkHex: "#D96B43")
    public static let terracottaSoft = adaptive(lightHex: "#F7E5DC", darkHex: "#362018")
    public static let warmCream = adaptive(lightHex: "#111111", darkHex: "#FFF8E7")
    public static let warmCreamSoft = adaptive(lightHex: "#EFE9D5", darkHex: "#2A2720")
    public static let periwinkleAccent = adaptive(lightHex: "#111111", darkHex: "#FFF8E7")
    public static let periwinkleSoft = adaptive(lightHex: "#E8E4DA", darkHex: "#2C2C2E")
    public static let primaryInk = adaptive(lightHex: "#111111", darkHex: "#F7F6F2")
    public static let secondaryInk = adaptive(lightHex: "#57575C", darkHex: "#A3A3A8")
    public static let tertiaryInk = adaptive(lightHex: "#6C6C72", darkHex: "#8E8E93")
    public static let divider = adaptive(lightHex: "#1111111A", darkHex: "#FFFFFF1A")
    public static let hairlineBorder = adaptive(lightHex: "#1111111A", darkHex: "#FFFFFF1A")
    public static let destructive = adaptive(lightHex: "#D94452", darkHex: "#FF6B7B")
    public static let success = adaptive(lightHex: "#239B56", darkHex: "#47C983")
    public static let aiCanvas = adaptive(lightHex: "#FAF7F0", darkHex: "#000000")
    public static let aiGlow = adaptive(lightHex: "#F3EDE0", darkHex: "#141414")
    public static let aiBubble = adaptive(lightHex: "#FFFFFF", darkHex: "#1F1F1F")
    public static let aiUserBubble = adaptive(lightHex: "#F2ECE0", darkHex: "#262626")
    public static let invertedInk = adaptive(lightHex: "#FFFFFF", darkHex: "#111111")

    // Priority & warm monochrome time-of-day section pill surfaces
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

    /// Returns the top and bottom celestial gradient stops for a 1...7 mood check-in step in Dark Mode.
    public static func moodCanvasColors(for step: Int) -> [Color] {
        moodCanvasColors(for: step, colorScheme: .dark)
    }

    /// Returns adaptive Light or Dark celestial gradient stops for a 1...7 mood check-in step.
    public static func moodCanvasColors(for step: Int, colorScheme: ColorScheme) -> [Color] {
        if colorScheme == .light {
            switch step {
            case 1: return [hex("#EFE6DE"), hex("#E4D8CE")]
            case 2: return [hex("#EAEBE8"), hex("#DFDFDB")]
            case 3: return [hex("#F0EAE1"), hex("#E7DFD3")]
            case 4: return [hex("#F7F3EA"), hex("#EFE8DA")]
            case 5: return [hex("#F8F3E5"), hex("#EFE6D3")]
            case 6: return [hex("#FAF4E2"), hex("#F1E6CC")]
            default: return [hex("#FCF6E5"), hex("#F4E7C9")]
            }
        }
        switch step {
        case 1: return [hex("#1D120D"), hex("#070606")]
        case 2: return [hex("#161920"), hex("#07080A")]
        case 3: return [hex("#1D1A16"), hex("#080706")]
        case 4: return [hex("#1B1813"), hex("#070706")]
        case 5: return [hex("#231D14"), hex("#090806")]
        case 6: return [hex("#2B2114"), hex("#0B0806")]
        default: return [hex("#322315"), hex("#0B0806")]
        }
    }

    /// Returns the celestial orb fill color for a 1...7 mood check-in step.
    public static func moodOrbColor(for step: Int) -> Color {
        switch step {
        case 1: return hex("#2A1B16")
        case 2: return hex("#4B5461")
        case 3: return hex("#9A8E7F")
        case 4: return hex("#EFE3CC")
        case 5: return hex("#F5E8CE")
        case 6: return hex("#FAEAD0")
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

/// Pastel category badge palette for task icons and routines (lavender maps to Cosmic Latte).
public enum NebliiBadgeColor: String, CaseIterable, Codable, Sendable, Identifiable {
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
        NebliiColor.hex(hexValue)
    }

    public var foregroundColor: Color {
        NebliiColor.cosmicLatteInk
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
public enum NebliiSpacing {
    public static let xxs: CGFloat = 4
    public static let xs: CGFloat = 8
    public static let sm: CGFloat = 12
    public static let md: CGFloat = 16
    public static let lg: CGFloat = 20
    public static let xl: CGFloat = 24
    public static let xxl: CGFloat = 32
}

/// Corner radius tokens for cards, sheets, and floating pills.
public enum NebliiRadius {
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
        self = NebliiColor.hex(hex)
    }
}
