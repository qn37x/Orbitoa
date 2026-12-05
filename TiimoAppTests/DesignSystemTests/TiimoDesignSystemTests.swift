import SwiftUI
import XCTest

@testable import TiimoApp

final class TiimoDesignSystemTests: XCTestCase {
    func testBadgeColorPaletteHasAllEightCasesAndUniqueHexValues() throws {
        XCTAssertEqual(TiimoBadgeColor.allCases.count, 8)
        let hexValues = Set(TiimoBadgeColor.allCases.map(\.hexValue))
        XCTAssertEqual(hexValues.count, 8)
        let displayNames = Set(TiimoBadgeColor.allCases.map(\.displayName))
        XCTAssertEqual(displayNames.count, 8)

        for badge in TiimoBadgeColor.allCases {
            XCTAssertEqual(badge.id, badge.rawValue)
            XCTAssertFalse(badge.displayName.isEmpty)
            XCTAssertTrue(badge.hexValue.hasPrefix("#"))
            XCTAssertEqual(badge.hexValue.count, 7)
            XCTAssertEqual(badge.fillColor, TiimoColor.hex(badge.hexValue))
            XCTAssertEqual(badge.foregroundColor, TiimoColor.hex("#141418"))

            let encoded = try JSONEncoder().encode(badge)
            let decoded = try JSONDecoder().decode(TiimoBadgeColor.self, from: encoded)
            XCTAssertEqual(decoded, badge)
        }
    }

    func testColorHexParsingSupportsValidAndInvalidFormats() {
        XCTAssertEqual(TiimoColor.hex("#8B78FF"), TiimoColor.hex("8b78ff"))
        XCTAssertEqual(TiimoColor.hex("  #8B78FF \n"), TiimoColor.hex("#8B78FF"))
        XCTAssertEqual(Color(hex: "#FF0000"), TiimoColor.hex("#FF0000"))

        XCTAssertEqual(
            TiimoColor.hex("#FF0000"),
            Color(.sRGB, red: 1.0, green: 0.0, blue: 0.0, opacity: 1.0)
        )
        XCTAssertEqual(
            TiimoColor.hex("#00FF00"),
            Color(.sRGB, red: 0.0, green: 1.0, blue: 0.0, opacity: 1.0)
        )
        XCTAssertEqual(
            TiimoColor.hex("#0000FF"),
            Color(.sRGB, red: 0.0, green: 0.0, blue: 1.0, opacity: 1.0)
        )
        XCTAssertEqual(TiimoColor.hex("#8B78FF"), TiimoColor.hex("#8B78FFFF"))
        XCTAssertNotEqual(TiimoColor.hex("#8B78FFFF"), TiimoColor.hex("#8B78FF00"))
        XCTAssertEqual(
            TiimoColor.hex("#FF000080"),
            Color(.sRGB, red: 1.0, green: 0.0, blue: 0.0, opacity: 128.0 / 255.0)
        )
        XCTAssertEqual(
            TiimoColor.hex("#00FF00FF"),
            Color(.sRGB, red: 0.0, green: 1.0, blue: 0.0, opacity: 1.0)
        )
        XCTAssertEqual(
            TiimoColor.hex("#0000FFFF"),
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
            XCTAssertEqual(TiimoColor.hex(invalid), fallback, "Expected fallback for '\(invalid)'")
        }
        XCTAssertNotEqual(fallback, TiimoColor.hex("#000000"))
    }

    func testSemanticColorAndTypographyTokensExist() {
        XCTAssertNotEqual(TiimoColor.destructive, TiimoColor.success)
        XCTAssertNotEqual(TiimoColor.canvas, TiimoColor.aiCanvas)
        XCTAssertNotEqual(TiimoColor.primaryInk, TiimoColor.invertedInk)

        let typographyTokens: [Font] = [
            TiimoTypography.displayTitle,
            TiimoTypography.editorialHeadline,
            TiimoTypography.timerDigits,
            TiimoTypography.sectionPill,
            TiimoTypography.cardTitle,
            TiimoTypography.cardSubtitle,
            TiimoTypography.caption,
            TiimoTypography.ctaLabel
        ]
        XCTAssertEqual(typographyTokens.count, 8)
    }

    func testSpacingAndRadiusScalesAreStrictlyIncreasing() {
        let spacings = [
            TiimoSpacing.xxs,
            TiimoSpacing.xs,
            TiimoSpacing.sm,
            TiimoSpacing.md,
            TiimoSpacing.lg,
            TiimoSpacing.xl,
            TiimoSpacing.xxl
        ]
        for index in 1..<spacings.count {
            XCTAssertGreaterThan(spacings[index], spacings[index - 1])
        }

        let radii = [
            TiimoRadius.sm,
            TiimoRadius.md,
            TiimoRadius.card,
            TiimoRadius.sheet,
            TiimoRadius.pill
        ]
        for index in 1..<radii.count {
            XCTAssertGreaterThan(radii[index], radii[index - 1])
        }
    }

    func testOrbMoodCasesCoverAllExpressions() {
        XCTAssertEqual(TiimoOrbMood.allCases, [.idle, .happy, .thinking, .waving])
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
        XCTAssertEqual(TiimoProgressTrack(progress: -0.5).normalizedProgress, 0.0, accuracy: 0.0001)
        XCTAssertEqual(TiimoProgressTrack(progress: 0.45).normalizedProgress, 0.45, accuracy: 0.0001)
        XCTAssertEqual(TiimoProgressTrack(progress: 1.5).normalizedProgress, 1.0, accuracy: 0.0001)
        XCTAssertEqual(TiimoProgressTrack(progress: .nan).normalizedProgress, 0.0, accuracy: 0.0001)
        XCTAssertEqual(TiimoProgressTrack(progress: .infinity).normalizedProgress, 0.0, accuracy: 0.0001)
        XCTAssertEqual(TiimoProgressTrack(progress: -.infinity).normalizedProgress, 0.0, accuracy: 0.0001)
    }

    @MainActor
    func testDesignSystemComponentsInstantiateCleanly() async {
        let primary = TiimoPrimaryButton(title: "Continue") {}
        let primaryDisabled = TiimoPrimaryButton(title: "Locked", isEnabled: false) {}
        let secondary = TiimoSecondaryButton(title: "Skip", leadingSystemImage: "xmark") {}
        let secondaryNoIcon = TiimoSecondaryButton(title: "Later") {}
        let badge = TiimoIconBadge(icon: "☀️", color: .butter)
        let badgeSystem = TiimoIconBadge(icon: "sparkles", isSystemImage: true, color: .lavender, size: 48)
        let header = TiimoSectionPillHeader(
            title: "Anytime",
            count: 2,
            systemImage: "sparkles",
            isExpanded: true
        ) {}
        let headerCollapsed = TiimoSectionPillHeader(
            title: "Evening",
            count: 0,
            systemImage: "moon",
            isExpanded: false
        ) {}
        let banner = TiimoSupportProBanner {}
        let trackNegative = TiimoProgressTrack(progress: -0.5)
        let trackOverflow = TiimoProgressTrack(progress: 1.5)
        let slider = SlideToUnlockBar(title: "Slide to start") {}

        let defaultGlass = TiimoGlassSurfaceModifier()
        let customGlass = TiimoGlassSurfaceModifier(cornerRadius: TiimoRadius.sm)
        let cardStyled = Text("Card").tiimoCardStyle()
        let glassStyled = Text("Glass").tiimoGlassSurface()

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
        XCTAssertEqual(defaultGlass.cornerRadius, TiimoRadius.card)
        XCTAssertEqual(customGlass.cornerRadius, TiimoRadius.sm)

        for mood in TiimoOrbMood.allCases {
            let orb = TiimoOrbMascotView(mood: mood, size: 56)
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
