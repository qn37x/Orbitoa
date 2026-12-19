import SwiftUI
import XCTest

@testable import YolloaApp

final class YolloaDesignSystemTests: XCTestCase {
    func testBadgeColorPaletteHasAllEightCasesAndUniqueHexValues() throws {
        XCTAssertEqual(YolloaBadgeColor.allCases.count, 8)
        let hexValues = Set(YolloaBadgeColor.allCases.map(\.hexValue))
        XCTAssertEqual(hexValues.count, 8)
        let displayNames = Set(YolloaBadgeColor.allCases.map(\.displayName))
        XCTAssertEqual(displayNames.count, 8)

        for badge in YolloaBadgeColor.allCases {
            XCTAssertEqual(badge.id, badge.rawValue)
            XCTAssertFalse(badge.displayName.isEmpty)
            XCTAssertTrue(badge.hexValue.hasPrefix("#"))
            XCTAssertEqual(badge.hexValue.count, 7)
            XCTAssertEqual(badge.fillColor, YolloaColor.hex(badge.hexValue))
            XCTAssertEqual(badge.foregroundColor, YolloaColor.hex("#141418"))

            let encoded = try JSONEncoder().encode(badge)
            let decoded = try JSONDecoder().decode(YolloaBadgeColor.self, from: encoded)
            XCTAssertEqual(decoded, badge)
        }
    }

    func testColorHexParsingSupportsValidAndInvalidFormats() {
        XCTAssertEqual(YolloaColor.hex("#FFF8E7"), YolloaColor.hex("fff8e7"))
        XCTAssertEqual(YolloaColor.hex("  #FFF8E7 \n"), YolloaColor.hex("#FFF8E7"))
        XCTAssertEqual(Color(hex: "#FF0000"), YolloaColor.hex("#FF0000"))

        XCTAssertEqual(
            YolloaColor.hex("#FF0000"),
            Color(.sRGB, red: 1.0, green: 0.0, blue: 0.0, opacity: 1.0)
        )
        XCTAssertEqual(
            YolloaColor.hex("#00FF00"),
            Color(.sRGB, red: 0.0, green: 1.0, blue: 0.0, opacity: 1.0)
        )
        XCTAssertEqual(
            YolloaColor.hex("#0000FF"),
            Color(.sRGB, red: 0.0, green: 0.0, blue: 1.0, opacity: 1.0)
        )
        XCTAssertEqual(YolloaColor.hex("#FFF8E7"), YolloaColor.hex("#FFF8E7FF"))
        XCTAssertNotEqual(YolloaColor.hex("#FFF8E7FF"), YolloaColor.hex("#FFF8E700"))
        XCTAssertEqual(
            YolloaColor.hex("#FF000080"),
            Color(.sRGB, red: 1.0, green: 0.0, blue: 0.0, opacity: 128.0 / 255.0)
        )
        XCTAssertEqual(
            YolloaColor.hex("#00FF00FF"),
            Color(.sRGB, red: 0.0, green: 1.0, blue: 0.0, opacity: 1.0)
        )
        XCTAssertEqual(
            YolloaColor.hex("#0000FFFF"),
            Color(.sRGB, red: 0.0, green: 0.0, blue: 1.0, opacity: 1.0)
        )

        let fallback = Color(.sRGB, red: 0.545, green: 0.471, blue: 1.0, opacity: 1.0)
        let invalidInputs = [
            "not-hex",
            "",
            "   ",
            "#FFF",
            "#12345",
            "#1234567",
            "#123456789",
            "#12ZZZZ",
            "#0x1234"
        ]
        for invalid in invalidInputs {
            XCTAssertEqual(YolloaColor.hex(invalid), fallback, "Expected fallback for '\(invalid)'")
        }
        XCTAssertNotEqual(fallback, YolloaColor.hex("#000000"))
    }

    func testSemanticColorAndTypographyTokensExist() {
        XCTAssertNotEqual(YolloaColor.destructive, YolloaColor.success)
        XCTAssertNotEqual(YolloaColor.canvas, YolloaColor.aiCanvas)
        XCTAssertNotEqual(YolloaColor.primaryInk, YolloaColor.invertedInk)
        XCTAssertEqual(YolloaColor.cosmicLatte, YolloaColor.hex("#FFF8E7"))
        XCTAssertEqual(YolloaColor.cosmicLatteInk, YolloaColor.hex("#111111"))
        XCTAssertEqual(YolloaColor.aiCanvas, YolloaColor.hex("#000000"))
        XCTAssertEqual(YolloaColor.aiBubble, YolloaColor.cosmicLatte)
        XCTAssertEqual(YolloaColor.aiUserBubble, YolloaColor.hex("#1A1A1A"))
        XCTAssertEqual(YolloaColor.aiDrawerCanvas, YolloaColor.hex("#121212"))

        let typographyTokens: [Font] = [
            YolloaTypography.displayTitle,
            YolloaTypography.editorialHeadline,
            YolloaTypography.timerDigits,
            YolloaTypography.sectionPill,
            YolloaTypography.cardTitle,
            YolloaTypography.cardSubtitle,
            YolloaTypography.caption,
            YolloaTypography.ctaLabel,
            YolloaTypography.aiHeroHeadline,
            YolloaTypography.aiDrawerTitle,
            YolloaTypography.aiTopBadge,
            YolloaTypography.aiMessageBody,
            YolloaTypography.aiComposerInput,
            YolloaTypography.aiQuickPrompt,
            YolloaTypography.aiPillAction,
            YolloaTypography.aiLanguagePill,
            YolloaTypography.aiHistoryRowTitle,
            YolloaTypography.aiHistoryRowDate
        ]
        XCTAssertEqual(typographyTokens.count, 18)
    }

    func testSpacingAndRadiusScalesAreStrictlyIncreasing() {
        let spacings = [
            YolloaSpacing.xxs,
            YolloaSpacing.xs,
            YolloaSpacing.sm,
            YolloaSpacing.md,
            YolloaSpacing.lg,
            YolloaSpacing.xl,
            YolloaSpacing.xxl
        ]
        for index in 1..<spacings.count {
            XCTAssertGreaterThan(spacings[index], spacings[index - 1])
        }

        let radii = [
            YolloaRadius.sm,
            YolloaRadius.md,
            YolloaRadius.card,
            YolloaRadius.sheet,
            YolloaRadius.pill
        ]
        for index in 1..<radii.count {
            XCTAssertGreaterThan(radii[index], radii[index - 1])
        }
    }

    func testOrbMoodCasesCoverAllExpressions() {
        XCTAssertEqual(
            YolloaOrbMood.allCases,
            [.idle, .happy, .thinking, .waving, .welcoming, .listening, .dockStylus]
        )
    }

    func testSlideToUnlockProgressClampsBoundsAndHandlesNonFiniteInputs() {
        XCTAssertEqual(SlideToUnlockLogic.progress(offset: 0, maxTravel: 200), 0.0, accuracy: 0.0001)
        XCTAssertEqual(SlideToUnlockLogic.progress(offset: -0.001, maxTravel: 200), 0.0, accuracy: 0.0001)
        XCTAssertEqual(SlideToUnlockLogic.progress(offset: -40, maxTravel: 200), 0.0, accuracy: 0.0001)
        XCTAssertEqual(SlideToUnlockLogic.progress(offset: 100, maxTravel: 200), 0.5, accuracy: 0.0001)
        XCTAssertEqual(SlideToUnlockLogic.progress(offset: 170, maxTravel: 200), 0.85, accuracy: 0.0001)
        XCTAssertEqual(SlideToUnlockLogic.progress(offset: 200, maxTravel: 200), 1.0, accuracy: 0.0001)
        XCTAssertEqual(SlideToUnlockLogic.progress(offset: 200.001, maxTravel: 200), 1.0, accuracy: 0.0001)
        XCTAssertEqual(SlideToUnlockLogic.progress(offset: 250, maxTravel: 200), 1.0, accuracy: 0.0001)
        XCTAssertEqual(SlideToUnlockLogic.progress(offset: 0, maxTravel: 0), 0.0, accuracy: 0.0001)
        XCTAssertEqual(SlideToUnlockLogic.progress(offset: -10, maxTravel: 0), 0.0, accuracy: 0.0001)
        XCTAssertEqual(SlideToUnlockLogic.progress(offset: 50, maxTravel: 0), 0.0, accuracy: 0.0001)
        XCTAssertEqual(SlideToUnlockLogic.progress(offset: 50, maxTravel: -10), 0.0, accuracy: 0.0001)
        XCTAssertEqual(SlideToUnlockLogic.progress(offset: -50, maxTravel: -10), 0.0, accuracy: 0.0001)
        XCTAssertEqual(SlideToUnlockLogic.progress(offset: .nan, maxTravel: 200), 0.0, accuracy: 0.0001)
        XCTAssertEqual(SlideToUnlockLogic.progress(offset: .infinity, maxTravel: 200), 0.0, accuracy: 0.0001)
        XCTAssertEqual(SlideToUnlockLogic.progress(offset: -.infinity, maxTravel: 200), 0.0, accuracy: 0.0001)
        XCTAssertEqual(SlideToUnlockLogic.progress(offset: 50, maxTravel: .infinity), 0.0, accuracy: 0.0001)
        XCTAssertEqual(SlideToUnlockLogic.progress(offset: 50, maxTravel: .nan), 0.0, accuracy: 0.0001)
    }

    func testSlideToUnlockThresholdEvaluation() {
        XCTAssertFalse(SlideToUnlockLogic.shouldUnlock(progress: -0.1))
        XCTAssertFalse(SlideToUnlockLogic.shouldUnlock(progress: 0.0))
        XCTAssertFalse(SlideToUnlockLogic.shouldUnlock(progress: 0.849))
        XCTAssertFalse(SlideToUnlockLogic.shouldUnlock(progress: 0.8499))
        XCTAssertTrue(SlideToUnlockLogic.shouldUnlock(progress: 0.85))
        XCTAssertTrue(SlideToUnlockLogic.shouldUnlock(progress: 0.8501))
        XCTAssertTrue(SlideToUnlockLogic.shouldUnlock(progress: 1.0))
        XCTAssertTrue(SlideToUnlockLogic.shouldUnlock(progress: 1.2))
        XCTAssertFalse(SlideToUnlockLogic.shouldUnlock(progress: 0.85, threshold: 0.9))
        XCTAssertTrue(SlideToUnlockLogic.shouldUnlock(progress: 0.5, threshold: 0.5))
        XCTAssertFalse(SlideToUnlockLogic.shouldUnlock(progress: 0.499, threshold: 0.5))
        XCTAssertFalse(SlideToUnlockLogic.shouldUnlock(progress: .nan))
        XCTAssertFalse(SlideToUnlockLogic.shouldUnlock(progress: .infinity))
        XCTAssertFalse(SlideToUnlockLogic.shouldUnlock(progress: 0.9, threshold: .nan))
    }

    func testProgressTrackNormalizesBoundsAndNonFiniteInputs() {
        XCTAssertEqual(YolloaProgressTrack(progress: -0.5).normalizedProgress, 0.0, accuracy: 0.0001)
        XCTAssertEqual(YolloaProgressTrack(progress: 0.45).normalizedProgress, 0.45, accuracy: 0.0001)
        XCTAssertEqual(YolloaProgressTrack(progress: 1.5).normalizedProgress, 1.0, accuracy: 0.0001)
        XCTAssertEqual(YolloaProgressTrack(progress: .nan).normalizedProgress, 0.0, accuracy: 0.0001)
        XCTAssertEqual(YolloaProgressTrack(progress: .infinity).normalizedProgress, 0.0, accuracy: 0.0001)
        XCTAssertEqual(YolloaProgressTrack(progress: -.infinity).normalizedProgress, 0.0, accuracy: 0.0001)
    }

    @MainActor
    func testDesignSystemComponentsInstantiateCleanly() async {
        let primary = YolloaPrimaryButton(title: "Continue") {}
        let primaryDisabled = YolloaPrimaryButton(title: "Locked", isEnabled: false) {}
        let secondary = YolloaSecondaryButton(title: "Skip", leadingSystemImage: "xmark") {}
        let secondaryNoIcon = YolloaSecondaryButton(title: "Later") {}
        let badge = YolloaIconBadge(icon: "☀️", color: .butter)
        let badgeSystem = YolloaIconBadge(icon: "sparkles", isSystemImage: true, color: .lavender, size: 48)
        let header = YolloaSectionPillHeader(
            title: "Anytime",
            count: 2,
            systemImage: "sparkles",
            isExpanded: true
        ) {}
        let headerCollapsed = YolloaSectionPillHeader(
            title: "Evening",
            count: 0,
            systemImage: "moon",
            isExpanded: false
        ) {}
        let banner = YolloaSupportProBanner {}
        let trackNegative = YolloaProgressTrack(progress: -0.5)
        let trackOverflow = YolloaProgressTrack(progress: 1.5)
        let slider = SlideToUnlockBar(title: "Slide to start") {}

        let defaultGlass = YolloaGlassSurfaceModifier()
        let customGlass = YolloaGlassSurfaceModifier(cornerRadius: YolloaRadius.sm)
        let cardStyled = Text("Card").yolloaCardStyle()
        let glassStyled = Text("Glass").yolloaGlassSurface()

        XCTAssertEqual(primary.title, "Continue")
        XCTAssertFalse(primaryDisabled.isEnabled)
        XCTAssertEqual(secondary.title, "Skip")
        XCTAssertNil(secondaryNoIcon.leadingSystemImage)
        XCTAssertEqual(badge.color, .butter)
        XCTAssertTrue(badgeSystem.isSystemImage)
        XCTAssertEqual(header.count, 2)
        XCTAssertFalse(headerCollapsed.isExpanded)
        XCTAssertEqual(trackNegative.normalizedProgress, 0.0)
        XCTAssertEqual(trackOverflow.normalizedProgress, 1.0)
        XCTAssertEqual(slider.title, "Slide to start")
        XCTAssertEqual(defaultGlass.cornerRadius, YolloaRadius.card)
        XCTAssertEqual(customGlass.cornerRadius, YolloaRadius.sm)

        for mood in YolloaOrbMood.allCases {
            let orb = YolloaOrbMascotView(mood: mood, size: 56)
            XCTAssertEqual(orb.mood, mood)
            _ = orb.body
        }

        _ = primary.body
        _ = primaryDisabled.body
        _ = secondary.body
        _ = secondaryNoIcon.body
        _ = badge.body
        _ = badgeSystem.body
        _ = header.body
        _ = headerCollapsed.body
        _ = banner.body
        _ = trackNegative.body
        _ = trackOverflow.body
        _ = slider.body
        _ = cardStyled
        _ = glassStyled
    }
}
