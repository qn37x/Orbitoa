import SwiftUI
#if canImport(UIKit)
import UIKit
#endif
import XCTest

@testable import OrbitoaApp

final class OrbitoaDesignSystemTests: XCTestCase {
    func testBadgeColorPaletteHasAllEightCasesAndUniqueHexValues() throws {
        XCTAssertEqual(OrbitoaBadgeColor.allCases.count, 8)
        let hexValues = Set(OrbitoaBadgeColor.allCases.map(\.hexValue))
        XCTAssertEqual(hexValues.count, 5)
        let displayNames = Set(OrbitoaBadgeColor.allCases.map(\.displayName))
        XCTAssertEqual(displayNames.count, 8)

        for badge in OrbitoaBadgeColor.allCases {
            XCTAssertEqual(badge.id, badge.rawValue)
            XCTAssertFalse(badge.displayName.isEmpty)
            XCTAssertTrue(badge.hexValue.hasPrefix("#"))
            XCTAssertEqual(badge.hexValue.count, 7)
            XCTAssertEqual(badge.fillColor, OrbitoaColor.hex(badge.hexValue))
            XCTAssertEqual(badge.foregroundColor, OrbitoaColor.hex("#111111"))

            let encoded = try JSONEncoder().encode(badge)
            let decoded = try JSONDecoder().decode(OrbitoaBadgeColor.self, from: encoded)
            XCTAssertEqual(decoded, badge)
        }
    }

    func testColorHexParsingSupportsValidAndInvalidFormats() {
        XCTAssertEqual(OrbitoaColor.hex("#8B78FF"), OrbitoaColor.hex("8b78ff"))
        XCTAssertEqual(OrbitoaColor.hex("  #8B78FF \n"), OrbitoaColor.hex("#8B78FF"))
        XCTAssertEqual(Color(hex: "#FF0000"), OrbitoaColor.hex("#FF0000"))

        XCTAssertEqual(
            OrbitoaColor.hex("#FF0000"),
            Color(.sRGB, red: 1.0, green: 0.0, blue: 0.0, opacity: 1.0)
        )
        XCTAssertEqual(
            OrbitoaColor.hex("#00FF00"),
            Color(.sRGB, red: 0.0, green: 1.0, blue: 0.0, opacity: 1.0)
        )
        XCTAssertEqual(
            OrbitoaColor.hex("#0000FF"),
            Color(.sRGB, red: 0.0, green: 0.0, blue: 1.0, opacity: 1.0)
        )
        XCTAssertEqual(OrbitoaColor.hex("#8B78FF"), OrbitoaColor.hex("#8B78FFFF"))
        XCTAssertNotEqual(OrbitoaColor.hex("#8B78FFFF"), OrbitoaColor.hex("#8B78FF00"))
        XCTAssertEqual(
            OrbitoaColor.hex("#FF000080"),
            Color(.sRGB, red: 1.0, green: 0.0, blue: 0.0, opacity: 128.0 / 255.0)
        )
        XCTAssertEqual(
            OrbitoaColor.hex("#00FF00FF"),
            Color(.sRGB, red: 0.0, green: 1.0, blue: 0.0, opacity: 1.0)
        )
        XCTAssertEqual(
            OrbitoaColor.hex("#0000FFFF"),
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
            XCTAssertEqual(OrbitoaColor.hex(invalid), fallback, "Expected fallback for '\(invalid)'")
        }
        XCTAssertNotEqual(fallback, OrbitoaColor.hex("#000000"))
    }

    func testSemanticColorAndTypographyTokensExist() {
        XCTAssertNotEqual(OrbitoaColor.destructive, OrbitoaColor.success)
        XCTAssertNotEqual(OrbitoaColor.canvas, OrbitoaColor.aiCanvas)
        XCTAssertNotEqual(OrbitoaColor.primaryInk, OrbitoaColor.invertedInk)

        let typographyTokens: [Font] = [
            OrbitoaTypography.displayTitle,
            OrbitoaTypography.editorialHeadline,
            OrbitoaTypography.timerDigits,
            OrbitoaTypography.sectionPill,
            OrbitoaTypography.cardTitle,
            OrbitoaTypography.cardSubtitle,
            OrbitoaTypography.caption,
            OrbitoaTypography.ctaLabel
        ]
        XCTAssertEqual(typographyTokens.count, 8)
    }

    func testSpacingAndRadiusScalesAreStrictlyIncreasing() {
        let spacings = [
            OrbitoaSpacing.xxs,
            OrbitoaSpacing.xs,
            OrbitoaSpacing.sm,
            OrbitoaSpacing.md,
            OrbitoaSpacing.lg,
            OrbitoaSpacing.xl,
            OrbitoaSpacing.xxl
        ]
        for index in 1..<spacings.count {
            XCTAssertGreaterThan(spacings[index], spacings[index - 1])
        }

        let radii = [
            OrbitoaRadius.sm,
            OrbitoaRadius.md,
            OrbitoaRadius.card,
            OrbitoaRadius.sheet,
            OrbitoaRadius.pill
        ]
        for index in 1..<radii.count {
            XCTAssertGreaterThan(radii[index], radii[index - 1])
        }
    }

    func testOrbMoodCasesCoverAllExpressions() {
        XCTAssertEqual(OrbitoaOrbMood.allCases, [.idle, .happy, .thinking, .waving])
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
        let negative = OrbitoaProgressTrack(progress: -0.5).normalizedProgress
        let midpoint = OrbitoaProgressTrack(progress: 0.45).normalizedProgress
        let overflow = OrbitoaProgressTrack(progress: 1.5).normalizedProgress
        let notANumber = OrbitoaProgressTrack(progress: .nan).normalizedProgress
        let positiveInf = OrbitoaProgressTrack(progress: .infinity).normalizedProgress
        let negativeInf = OrbitoaProgressTrack(progress: -.infinity).normalizedProgress
        XCTAssertEqual(negative, 0.0, accuracy: 0.0001)
        XCTAssertEqual(midpoint, 0.45, accuracy: 0.0001)
        XCTAssertEqual(overflow, 1.0, accuracy: 0.0001)
        XCTAssertEqual(notANumber, 0.0, accuracy: 0.0001)
        XCTAssertEqual(positiveInf, 0.0, accuracy: 0.0001)
        XCTAssertEqual(negativeInf, 0.0, accuracy: 0.0001)
    }

    @MainActor
    func testDesignSystemComponentsInstantiateCleanly() async {
        let primary = OrbitoaPrimaryButton(title: "Continue") {}
        let primaryDisabled = OrbitoaPrimaryButton(title: "Locked", isEnabled: false) {}
        let secondary = OrbitoaSecondaryButton(title: "Skip", leadingSystemImage: "xmark") {}
        let secondaryNoIcon = OrbitoaSecondaryButton(title: "Later") {}
        let badge = OrbitoaIconBadge(icon: "☀️", color: .butter)
        let badgeSystem = OrbitoaIconBadge(icon: "sparkles", isSystemImage: true, color: .lavender, size: 48)
        let header = OrbitoaSectionPillHeader(
            title: "Anytime",
            count: 2,
            systemImage: "sparkles",
            isExpanded: true
        ) {}
        let headerCollapsed = OrbitoaSectionPillHeader(
            title: "Evening",
            count: 0,
            systemImage: "moon",
            isExpanded: false
        ) {}
        let trackNegative = OrbitoaProgressTrack(progress: -0.5)
        let trackOverflow = OrbitoaProgressTrack(progress: 1.5)
        let slider = SlideToUnlockBar(title: "Slide to start") {}

        let defaultGlass = OrbitoaGlassSurfaceModifier()
        let customGlass = OrbitoaGlassSurfaceModifier(cornerRadius: OrbitoaRadius.sm)
        let cardStyled = Text("Card").orbitoaCardStyle()
        let glassStyled = Text("Glass").orbitoaGlassSurface()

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
        XCTAssertEqual(defaultGlass.cornerRadius, OrbitoaRadius.card)
        XCTAssertEqual(customGlass.cornerRadius, OrbitoaRadius.sm)

        for mood in OrbitoaOrbMood.allCases {
            let orb = OrbitoaOrbMascotView(mood: mood, size: 56)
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
        _ = glassStyled
    }

    #if canImport(UIKit)
    func testOLEDDarkModeSurfacesHavePureNeutralBlackAndGrayTones() {
        let darkTraits = UITraitCollection(userInterfaceStyle: .dark)
        let darkCanvas = UIColor(OrbitoaColor.canvas).resolvedColor(with: darkTraits)
        let darkElevated = UIColor(OrbitoaColor.elevatedSurface).resolvedColor(with: darkTraits)
        let darkPill = UIColor(OrbitoaColor.oledElevated).resolvedColor(with: darkTraits)
        let darkAICanvas = UIColor(OrbitoaColor.aiCanvas).resolvedColor(with: darkTraits)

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
    func testLiquidGlassModifiersAndContainerInstantiateCleanly() {
        let interactiveSurface = OrbitoaGlassSurfaceModifier(cornerRadius: OrbitoaRadius.sheet, isInteractive: true)
        let capsuleModifier = OrbitoaGlassShapeModifier(shape: Capsule(), isInteractive: true)
        let circleModifier = OrbitoaGlassShapeModifier(shape: Circle(), isInteractive: false)
        let container = OrbitoaGlassEffectContainer(spacing: OrbitoaSpacing.sm) {
            Text("Pill").orbitoaGlassCapsule(isInteractive: true)
            Image(systemName: "plus").orbitoaGlassCircle(isInteractive: true)
        }
        XCTAssertTrue(interactiveSurface.isInteractive)
        XCTAssertTrue(capsuleModifier.isInteractive)
        XCTAssertFalse(circleModifier.isInteractive)
        XCTAssertEqual(container.spacing, OrbitoaSpacing.sm)
        _ = container.body
    }

    @MainActor
    func testOLEDPriorityAndSectionPillTokensInstantiateCleanly() {
        XCTAssertNotEqual(OrbitoaColor.priorityHighSurface, OrbitoaColor.priorityLowSurface)
        XCTAssertNotEqual(OrbitoaColor.morningPillSurface, OrbitoaColor.eveningPillSurface)
        XCTAssertNotEqual(OrbitoaColor.warmCream, OrbitoaColor.warmCreamSoft)

        let tintedHeader = OrbitoaSectionPillHeader(
            title: "Morning",
            count: 2,
            systemImage: "sunrise",
            isExpanded: true,
            tintSurface: OrbitoaColor.morningPillSurface,
            iconTint: OrbitoaColor.warmCream
        ) {}
        XCTAssertEqual(tintedHeader.count, 2)
        _ = tintedHeader.body
    }
}
