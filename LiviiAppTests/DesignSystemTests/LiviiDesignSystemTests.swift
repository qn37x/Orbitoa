import SwiftUI
#if canImport(UIKit)
import UIKit
#endif
import XCTest

@testable import LiviiApp

final class LiviiDesignSystemTests: XCTestCase {
    func testBadgeColorPaletteHasAllEightCasesAndUniqueHexValues() throws {
        XCTAssertEqual(LiviiBadgeColor.allCases.count, 8)
        let hexValues = Set(LiviiBadgeColor.allCases.map(\.hexValue))
        XCTAssertEqual(hexValues.count, 5)
        let displayNames = Set(LiviiBadgeColor.allCases.map(\.displayName))
        XCTAssertEqual(displayNames.count, 8)

        for badge in LiviiBadgeColor.allCases {
            XCTAssertEqual(badge.id, badge.rawValue)
            XCTAssertFalse(badge.displayName.isEmpty)
            XCTAssertTrue(badge.hexValue.hasPrefix("#"))
            XCTAssertEqual(badge.hexValue.count, 7)
            XCTAssertEqual(badge.fillColor, LiviiColor.hex(badge.hexValue))
            XCTAssertEqual(badge.foregroundColor, LiviiColor.hex("#111111"))

            let encoded = try JSONEncoder().encode(badge)
            let decoded = try JSONDecoder().decode(LiviiBadgeColor.self, from: encoded)
            XCTAssertEqual(decoded, badge)
        }
    }

    func testColorHexParsingSupportsValidAndInvalidFormats() {
        XCTAssertEqual(LiviiColor.hex("#8B78FF"), LiviiColor.hex("8b78ff"))
        XCTAssertEqual(LiviiColor.hex("  #8B78FF \n"), LiviiColor.hex("#8B78FF"))
        XCTAssertEqual(Color(hex: "#FF0000"), LiviiColor.hex("#FF0000"))

        XCTAssertEqual(
            LiviiColor.hex("#FF0000"),
            Color(.sRGB, red: 1.0, green: 0.0, blue: 0.0, opacity: 1.0)
        )
        XCTAssertEqual(
            LiviiColor.hex("#00FF00"),
            Color(.sRGB, red: 0.0, green: 1.0, blue: 0.0, opacity: 1.0)
        )
        XCTAssertEqual(
            LiviiColor.hex("#0000FF"),
            Color(.sRGB, red: 0.0, green: 0.0, blue: 1.0, opacity: 1.0)
        )
        XCTAssertEqual(LiviiColor.hex("#8B78FF"), LiviiColor.hex("#8B78FFFF"))
        XCTAssertNotEqual(LiviiColor.hex("#8B78FFFF"), LiviiColor.hex("#8B78FF00"))
        XCTAssertEqual(
            LiviiColor.hex("#FF000080"),
            Color(.sRGB, red: 1.0, green: 0.0, blue: 0.0, opacity: 128.0 / 255.0)
        )
        XCTAssertEqual(
            LiviiColor.hex("#00FF00FF"),
            Color(.sRGB, red: 0.0, green: 1.0, blue: 0.0, opacity: 1.0)
        )
        XCTAssertEqual(
            LiviiColor.hex("#0000FFFF"),
            Color(.sRGB, red: 0.0, green: 0.0, blue: 1.0, opacity: 1.0)
        )

        let fallback = Color(.sRGB, red: 1.0, green: 0.973, blue: 0.906, opacity: 1.0)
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
            XCTAssertEqual(LiviiColor.hex(invalid), fallback, "Expected fallback for '\(invalid)'")
        }
        XCTAssertNotEqual(fallback, LiviiColor.hex("#000000"))
    }

    func testSemanticColorAndTypographyTokensExist() {
        XCTAssertNotEqual(LiviiColor.destructive, LiviiColor.success)
        XCTAssertNotEqual(LiviiColor.canvas, LiviiColor.aiCanvas)
        XCTAssertNotEqual(LiviiColor.primaryInk, LiviiColor.invertedInk)

        let typographyTokens: [Font] = [
            LiviiTypography.displayTitle,
            LiviiTypography.editorialHeadline,
            LiviiTypography.timerDigits,
            LiviiTypography.sectionPill,
            LiviiTypography.cardTitle,
            LiviiTypography.cardSubtitle,
            LiviiTypography.caption,
            LiviiTypography.ctaLabel
        ]
        XCTAssertEqual(typographyTokens.count, 8)
    }

    func testSpacingAndRadiusScalesAreStrictlyIncreasing() {
        let spacings = [
            LiviiSpacing.xxs,
            LiviiSpacing.xs,
            LiviiSpacing.sm,
            LiviiSpacing.md,
            LiviiSpacing.lg,
            LiviiSpacing.xl,
            LiviiSpacing.xxl
        ]
        for index in 1..<spacings.count {
            XCTAssertGreaterThan(spacings[index], spacings[index - 1])
        }

        let radii = [
            LiviiRadius.sm,
            LiviiRadius.md,
            LiviiRadius.card,
            LiviiRadius.sheet,
            LiviiRadius.pill
        ]
        for index in 1..<radii.count {
            XCTAssertGreaterThan(radii[index], radii[index - 1])
        }
    }

    func testOrbMoodCasesCoverAllExpressions() {
        XCTAssertEqual(LiviiOrbMood.allCases, [.idle, .happy, .thinking, .waving])
        XCTAssertEqual(LiviiOrbMood.idle.mascotAssetName, "LiviiMascot_idle")
        XCTAssertEqual(LiviiOrbMood.happy.mascotAssetName, "LiviiMascot_completed")
        XCTAssertEqual(LiviiOrbMood.thinking.mascotAssetName, "LiviiMascot_thinking")
        XCTAssertEqual(LiviiOrbMood.waving.mascotAssetName, "LiviiMascot_speaking")
        XCTAssertEqual(LiviiAIOrbVisualState.idle.mascotAssetName, "LiviiMascot_idle")
        XCTAssertEqual(LiviiAIOrbVisualState.listening.mascotAssetName, "LiviiMascot_listening")
        XCTAssertEqual(LiviiAIOrbVisualState.listeningEmpathy.mascotAssetName, "LiviiMascot_listeningEmpathy")
        XCTAssertEqual(LiviiAIOrbVisualState.thinking.mascotAssetName, "LiviiMascot_thinking")
        XCTAssertEqual(LiviiAIOrbVisualState.speaking.mascotAssetName, "LiviiMascot_speaking")
        XCTAssertEqual(LiviiAIOrbVisualState.completed.mascotAssetName, "LiviiMascot_completed")
        XCTAssertEqual(LiviiAIOrbVisualState.downloading(progress: 0.5).mascotAssetName, "LiviiMascot_downloading")
        XCTAssertEqual(LiviiAIOrbVisualState.error.mascotAssetName, "LiviiMascot_error")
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

    @MainActor
    func testProgressTrackNormalizesBoundsAndNonFiniteInputs() {
        let negative = LiviiProgressTrack(progress: -0.5).normalizedProgress
        let midpoint = LiviiProgressTrack(progress: 0.45).normalizedProgress
        let overflow = LiviiProgressTrack(progress: 1.5).normalizedProgress
        let notANumber = LiviiProgressTrack(progress: .nan).normalizedProgress
        let positiveInf = LiviiProgressTrack(progress: .infinity).normalizedProgress
        let negativeInf = LiviiProgressTrack(progress: -.infinity).normalizedProgress
        XCTAssertEqual(negative, 0.0, accuracy: 0.0001)
        XCTAssertEqual(midpoint, 0.45, accuracy: 0.0001)
        XCTAssertEqual(overflow, 1.0, accuracy: 0.0001)
        XCTAssertEqual(notANumber, 0.0, accuracy: 0.0001)
        XCTAssertEqual(positiveInf, 0.0, accuracy: 0.0001)
        XCTAssertEqual(negativeInf, 0.0, accuracy: 0.0001)
    }

    @MainActor
    func testDesignSystemComponentsInstantiateCleanly() async {
        let primary = LiviiPrimaryButton(title: "Continue") {}
        let primaryDisabled = LiviiPrimaryButton(title: "Locked", isEnabled: false) {}
        let secondary = LiviiSecondaryButton(title: "Skip", leadingSystemImage: "xmark") {}
        let secondaryNoIcon = LiviiSecondaryButton(title: "Later") {}
        let badge = LiviiIconBadge(icon: "☀️", color: .butter)
        let badgeSystem = LiviiIconBadge(icon: "sparkles", isSystemImage: true, color: .lavender, size: 48)
        let header = LiviiSectionPillHeader(
            title: "Anytime",
            count: 2,
            systemImage: "sparkles",
            isExpanded: true
        ) {}
        let headerCollapsed = LiviiSectionPillHeader(
            title: "Evening",
            count: 0,
            systemImage: "moon",
            isExpanded: false
        ) {}
        let trackNegative = LiviiProgressTrack(progress: -0.5)
        let trackOverflow = LiviiProgressTrack(progress: 1.5)
        let slider = SlideToUnlockBar(title: "Slide to start") {}

        let cardStyled = Text("Card").liviiCardStyle()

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

        for mood in LiviiOrbMood.allCases {
            let orb = LiviiOrbMascotView(mood: mood, size: 56)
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
        _ = trackNegative.body
        _ = trackOverflow.body
        _ = slider.body
        _ = cardStyled
    }

    #if canImport(UIKit)
    func testOLEDDarkModeSurfacesHavePureNeutralBlackAndGrayTones() {
        let darkTraits = UITraitCollection(userInterfaceStyle: .dark)
        let darkCanvas = UIColor(LiviiColor.canvas).resolvedColor(with: darkTraits)
        let darkElevated = UIColor(LiviiColor.elevatedSurface).resolvedColor(with: darkTraits)
        let darkPill = UIColor(LiviiColor.oledElevated).resolvedColor(with: darkTraits)
        let darkAICanvas = UIColor(LiviiColor.aiCanvas).resolvedColor(with: darkTraits)

        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var alpha: CGFloat = 0
        XCTAssertTrue(darkCanvas.getRed(&red, green: &green, blue: &blue, alpha: &alpha))
        XCTAssertEqual(red, 0.0, accuracy: 0.005)
        XCTAssertEqual(green, 0.0, accuracy: 0.005)
        XCTAssertEqual(blue, 0.0, accuracy: 0.005)

        XCTAssertTrue(darkAICanvas.getRed(&red, green: &green, blue: &blue, alpha: &alpha))
        XCTAssertEqual(red, 0.0, accuracy: 0.005)
        XCTAssertEqual(green, 0.0, accuracy: 0.005)
        XCTAssertEqual(blue, 0.0, accuracy: 0.005)

        XCTAssertTrue(darkElevated.getRed(&red, green: &green, blue: &blue, alpha: &alpha))
        XCTAssertEqual(red, green, accuracy: 0.005)
        XCTAssertEqual(green, blue, accuracy: 0.005)
        XCTAssertEqual(red, 0x14 / 255.0, accuracy: 0.01)

        XCTAssertTrue(darkPill.getRed(&red, green: &green, blue: &blue, alpha: &alpha))
        XCTAssertEqual(red, green, accuracy: 0.005)
        XCTAssertEqual(green, blue, accuracy: 0.005)
        XCTAssertEqual(red, 0x1F / 255.0, accuracy: 0.01)
    }
    #endif

    @MainActor
    func testNativeLiquidGlassContainerInstantiatesCleanly() {
        let container = GlassEffectContainer(spacing: LiviiSpacing.sm) {
            Text("Pill").glassEffect(.regular.interactive(), in: Capsule())
            Image(systemName: "plus").glassEffect(.regular.interactive(), in: Circle())
        }
        _ = container
    }

    @MainActor
    func testOLEDPriorityAndSectionPillTokensInstantiateCleanly() {
        XCTAssertNotEqual(LiviiColor.priorityHighSurface, LiviiColor.priorityLowSurface)
        XCTAssertNotEqual(LiviiColor.morningPillSurface, LiviiColor.eveningPillSurface)
        XCTAssertNotEqual(LiviiColor.warmCream, LiviiColor.warmCreamSoft)

        let tintedHeader = LiviiSectionPillHeader(
            title: "Morning",
            count: 2,
            systemImage: "sunrise",
            isExpanded: true,
            tintSurface: LiviiColor.morningPillSurface,
            iconTint: LiviiColor.warmCream
        ) {}
        XCTAssertEqual(tintedHeader.count, 2)
        _ = tintedHeader.body
    }
}
