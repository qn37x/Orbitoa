import SwiftUI
#if canImport(UIKit)
import UIKit
#endif
import XCTest

@testable import NebliiApp

final class NebliiDesignSystemTests: XCTestCase {
    func testBadgeColorPaletteHasAllEightCasesAndUniqueHexValues() throws {
        XCTAssertEqual(NebliiBadgeColor.allCases.count, 8)
        let hexValues = Set(NebliiBadgeColor.allCases.map(\.hexValue))
        XCTAssertEqual(hexValues.count, 5)
        let displayNames = Set(NebliiBadgeColor.allCases.map(\.displayName))
        XCTAssertEqual(displayNames.count, 8)

        for badge in NebliiBadgeColor.allCases {
            XCTAssertEqual(badge.id, badge.rawValue)
            XCTAssertFalse(badge.displayName.isEmpty)
            XCTAssertTrue(badge.hexValue.hasPrefix("#"))
            XCTAssertEqual(badge.hexValue.count, 7)
            XCTAssertEqual(badge.fillColor, NebliiColor.hex(badge.hexValue))
            XCTAssertEqual(badge.foregroundColor, NebliiColor.hex("#111111"))

            let encoded = try JSONEncoder().encode(badge)
            let decoded = try JSONDecoder().decode(NebliiBadgeColor.self, from: encoded)
            XCTAssertEqual(decoded, badge)
        }
    }

    func testColorHexParsingSupportsValidAndInvalidFormats() {
        XCTAssertEqual(NebliiColor.hex("#8B78FF"), NebliiColor.hex("8b78ff"))
        XCTAssertEqual(NebliiColor.hex("  #8B78FF \n"), NebliiColor.hex("#8B78FF"))
        XCTAssertEqual(Color(hex: "#FF0000"), NebliiColor.hex("#FF0000"))

        XCTAssertEqual(
            NebliiColor.hex("#FF0000"),
            Color(.sRGB, red: 1.0, green: 0.0, blue: 0.0, opacity: 1.0)
        )
        XCTAssertEqual(
            NebliiColor.hex("#00FF00"),
            Color(.sRGB, red: 0.0, green: 1.0, blue: 0.0, opacity: 1.0)
        )
        XCTAssertEqual(
            NebliiColor.hex("#0000FF"),
            Color(.sRGB, red: 0.0, green: 0.0, blue: 1.0, opacity: 1.0)
        )
        XCTAssertEqual(NebliiColor.hex("#8B78FF"), NebliiColor.hex("#8B78FFFF"))
        XCTAssertNotEqual(NebliiColor.hex("#8B78FFFF"), NebliiColor.hex("#8B78FF00"))
        XCTAssertEqual(
            NebliiColor.hex("#FF000080"),
            Color(.sRGB, red: 1.0, green: 0.0, blue: 0.0, opacity: 128.0 / 255.0)
        )
        XCTAssertEqual(
            NebliiColor.hex("#00FF00FF"),
            Color(.sRGB, red: 0.0, green: 1.0, blue: 0.0, opacity: 1.0)
        )
        XCTAssertEqual(
            NebliiColor.hex("#0000FFFF"),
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
            XCTAssertEqual(NebliiColor.hex(invalid), fallback, "Expected fallback for '\(invalid)'")
        }
        XCTAssertNotEqual(fallback, NebliiColor.hex("#000000"))
    }

    func testSemanticColorAndTypographyTokensExist() {
        XCTAssertNotEqual(NebliiColor.destructive, NebliiColor.success)
        XCTAssertNotEqual(NebliiColor.canvas, NebliiColor.aiCanvas)
        XCTAssertNotEqual(NebliiColor.primaryInk, NebliiColor.invertedInk)

        let typographyTokens: [Font] = [
            NebliiTypography.displayTitle,
            NebliiTypography.editorialHeadline,
            NebliiTypography.timerDigits,
            NebliiTypography.sectionPill,
            NebliiTypography.cardTitle,
            NebliiTypography.cardSubtitle,
            NebliiTypography.caption,
            NebliiTypography.ctaLabel
        ]
        XCTAssertEqual(typographyTokens.count, 8)
    }

    func testSpacingAndRadiusScalesAreStrictlyIncreasing() {
        let spacings = [
            NebliiSpacing.xxs,
            NebliiSpacing.xs,
            NebliiSpacing.sm,
            NebliiSpacing.md,
            NebliiSpacing.lg,
            NebliiSpacing.xl,
            NebliiSpacing.xxl
        ]
        for index in 1..<spacings.count {
            XCTAssertGreaterThan(spacings[index], spacings[index - 1])
        }

        let radii = [
            NebliiRadius.sm,
            NebliiRadius.md,
            NebliiRadius.card,
            NebliiRadius.sheet,
            NebliiRadius.pill
        ]
        for index in 1..<radii.count {
            XCTAssertGreaterThan(radii[index], radii[index - 1])
        }
    }

    func testOrbMoodCasesCoverAllExpressions() {
        XCTAssertEqual(NebliiOrbMood.allCases, [.idle, .happy, .thinking, .waving])
        XCTAssertEqual(NebliiOrbMood.idle.mascotAssetName, "OrbitoaMascot_idle")
        XCTAssertEqual(NebliiOrbMood.happy.mascotAssetName, "OrbitoaMascot_completed")
        XCTAssertEqual(NebliiOrbMood.thinking.mascotAssetName, "OrbitoaMascot_thinking")
        XCTAssertEqual(NebliiOrbMood.waving.mascotAssetName, "OrbitoaMascot_speaking")
        XCTAssertEqual(NebliiAIOrbVisualState.idle.mascotAssetName, "OrbitoaMascot_idle")
        XCTAssertEqual(NebliiAIOrbVisualState.listening.mascotAssetName, "OrbitoaMascot_listening")
        XCTAssertEqual(NebliiAIOrbVisualState.listeningEmpathy.mascotAssetName, "OrbitoaMascot_listeningEmpathy")
        XCTAssertEqual(NebliiAIOrbVisualState.thinking.mascotAssetName, "OrbitoaMascot_thinking")
        XCTAssertEqual(NebliiAIOrbVisualState.speaking.mascotAssetName, "OrbitoaMascot_speaking")
        XCTAssertEqual(NebliiAIOrbVisualState.completed.mascotAssetName, "OrbitoaMascot_completed")
        XCTAssertEqual(NebliiAIOrbVisualState.downloading(progress: 0.5).mascotAssetName, "OrbitoaMascot_downloading")
        XCTAssertEqual(NebliiAIOrbVisualState.error.mascotAssetName, "OrbitoaMascot_error")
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
        let negative = NebliiProgressTrack(progress: -0.5).normalizedProgress
        let midpoint = NebliiProgressTrack(progress: 0.45).normalizedProgress
        let overflow = NebliiProgressTrack(progress: 1.5).normalizedProgress
        let notANumber = NebliiProgressTrack(progress: .nan).normalizedProgress
        let positiveInf = NebliiProgressTrack(progress: .infinity).normalizedProgress
        let negativeInf = NebliiProgressTrack(progress: -.infinity).normalizedProgress
        XCTAssertEqual(negative, 0.0, accuracy: 0.0001)
        XCTAssertEqual(midpoint, 0.45, accuracy: 0.0001)
        XCTAssertEqual(overflow, 1.0, accuracy: 0.0001)
        XCTAssertEqual(notANumber, 0.0, accuracy: 0.0001)
        XCTAssertEqual(positiveInf, 0.0, accuracy: 0.0001)
        XCTAssertEqual(negativeInf, 0.0, accuracy: 0.0001)
    }

    @MainActor
    func testDesignSystemComponentsInstantiateCleanly() async {
        let primary = NebliiPrimaryButton(title: "Continue") {}
        let primaryDisabled = NebliiPrimaryButton(title: "Locked", isEnabled: false) {}
        let secondary = NebliiSecondaryButton(title: "Skip", leadingSystemImage: "xmark") {}
        let secondaryNoIcon = NebliiSecondaryButton(title: "Later") {}
        let badge = NebliiIconBadge(icon: "☀️", color: .butter)
        let badgeSystem = NebliiIconBadge(icon: "sparkles", isSystemImage: true, color: .lavender, size: 48)
        let header = NebliiSectionPillHeader(
            title: "Anytime",
            count: 2,
            systemImage: "sparkles",
            isExpanded: true
        ) {}
        let headerCollapsed = NebliiSectionPillHeader(
            title: "Evening",
            count: 0,
            systemImage: "moon",
            isExpanded: false
        ) {}
        let trackNegative = NebliiProgressTrack(progress: -0.5)
        let trackOverflow = NebliiProgressTrack(progress: 1.5)
        let slider = SlideToUnlockBar(title: "Slide to start") {}

        let cardStyled = Text("Card").nebliiCardStyle()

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

        for mood in NebliiOrbMood.allCases {
            let orb = NebliiOrbMascotView(mood: mood, size: 56)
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
        let darkCanvas = UIColor(NebliiColor.canvas).resolvedColor(with: darkTraits)
        let darkElevated = UIColor(NebliiColor.elevatedSurface).resolvedColor(with: darkTraits)
        let darkPill = UIColor(NebliiColor.oledElevated).resolvedColor(with: darkTraits)
        let darkAICanvas = UIColor(NebliiColor.aiCanvas).resolvedColor(with: darkTraits)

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
        let container = GlassEffectContainer(spacing: NebliiSpacing.sm) {
            Text("Pill").glassEffect(.regular.interactive(), in: Capsule())
            Image(systemName: "plus").glassEffect(.regular.interactive(), in: Circle())
        }
        _ = container
    }

    @MainActor
    func testOLEDPriorityAndSectionPillTokensInstantiateCleanly() {
        XCTAssertNotEqual(NebliiColor.priorityHighSurface, NebliiColor.priorityLowSurface)
        XCTAssertNotEqual(NebliiColor.morningPillSurface, NebliiColor.eveningPillSurface)
        XCTAssertNotEqual(NebliiColor.warmCream, NebliiColor.warmCreamSoft)

        let tintedHeader = NebliiSectionPillHeader(
            title: "Morning",
            count: 2,
            systemImage: "sunrise",
            isExpanded: true,
            tintSurface: NebliiColor.morningPillSurface,
            iconTint: NebliiColor.warmCream
        ) {}
        XCTAssertEqual(tintedHeader.count, 2)
        _ = tintedHeader.body
    }
}
