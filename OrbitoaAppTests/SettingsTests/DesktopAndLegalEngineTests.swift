import Foundation
import SwiftUI
import XCTest

@testable import OrbitoaApp

final class DesktopAndLegalEngineTests: XCTestCase {
    func testAppAppearancePreferenceMappings() {
        XCTAssertEqual(AppAppearancePreference.allCases.count, 3)
        XCTAssertEqual(AppAppearancePreference.system.colorScheme, nil)
        XCTAssertEqual(AppAppearancePreference.light.colorScheme, .light)
        XCTAssertEqual(AppAppearancePreference.dark.colorScheme, .dark)

        XCTAssertEqual(AppAppearancePreference.system.displayName, "System")
        XCTAssertEqual(AppAppearancePreference.light.displayName, "Light")
        XCTAssertEqual(AppAppearancePreference.dark.displayName, "Dark")

        for item in AppAppearancePreference.allCases {
            XCTAssertEqual(item.id, item.rawValue)
            XCTAssertFalse(item.systemImage.isEmpty)
        }

        XCTAssertEqual(AppAppearancePreference(rawPreference: "dark"), .dark)
        XCTAssertEqual(AppAppearancePreference(rawPreference: "unknown"), .system)
    }

    func testDesktopPairingCodeGenerationNormalizationAndValidation() {
        let baseDate = Date(timeIntervalSince1970: 1_700_000_000)
        let sessionA = DesktopPairingEngine.makeSession(seed: 123_456, now: baseDate)
        let sessionB = DesktopPairingEngine.makeSession(seed: 123_456, now: baseDate)
        let sessionZero = DesktopPairingEngine.makeSession(seed: 0, now: baseDate)

        XCTAssertEqual(sessionA, sessionB)
        XCTAssertNotEqual(sessionA.code, sessionZero.code)
        XCTAssertEqual(sessionA.code.count, 7)
        XCTAssertTrue(sessionA.code.contains("-"))
        XCTAssertTrue(DesktopPairingEngine.isValidCode(sessionA.code))
        XCTAssertTrue(DesktopPairingEngine.isValidCode(sessionZero.code))
        XCTAssertTrue(sessionA.pairURL.absoluteString.contains(sessionA.code))

        let ambiguousCharacters: Set<Character> = ["O", "0", "I", "1"]
        for seed in UInt64(0)..<UInt64(40) {
            let generated = DesktopPairingEngine.makeSession(seed: seed, now: baseDate)
            XCTAssertTrue(DesktopPairingEngine.isValidCode(generated.code))
            XCTAssertTrue(Set(generated.code).isDisjoint(with: ambiguousCharacters))
        }

        XCTAssertEqual(DesktopPairingEngine.normalizeCode(" ab3k9m "), "AB3-K9M")
        XCTAssertEqual(DesktopPairingEngine.normalizeCode("ab3-k9m"), "AB3-K9M")
        XCTAssertEqual(DesktopPairingEngine.normalizeCode("ab3"), "AB3")

        XCTAssertTrue(DesktopPairingEngine.isValidCode("ab3k9m"))
        XCTAssertTrue(DesktopPairingEngine.isValidCode("AB3-K9M"))
        XCTAssertFalse(DesktopPairingEngine.isValidCode("OB3-K9M"))
        XCTAssertFalse(DesktopPairingEngine.isValidCode("AB0-K9M"))
        XCTAssertFalse(DesktopPairingEngine.isValidCode("ABI-K9M"))
        XCTAssertFalse(DesktopPairingEngine.isValidCode("AB1-K9M"))
        XCTAssertFalse(DesktopPairingEngine.isValidCode("AB3-K9"))
        XCTAssertFalse(DesktopPairingEngine.isValidCode("AB3-K9M2"))
    }

    func testDesktopPairingSessionExpirationBoundaries() {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let session = DesktopPairingEngine.makeSession(seed: 77, now: start)

        XCTAssertFalse(session.isExpired(at: start))
        XCTAssertEqual(DesktopPairingEngine.remainingMinutes(for: session, at: start), 15)

        let oneMinuteLeft = session.expiresAt.addingTimeInterval(-60)
        XCTAssertFalse(session.isExpired(at: oneMinuteLeft))
        XCTAssertEqual(DesktopPairingEngine.remainingMinutes(for: session, at: oneMinuteLeft), 1)

        let oneSecondLeft = session.expiresAt.addingTimeInterval(-1)
        XCTAssertFalse(session.isExpired(at: oneSecondLeft))
        XCTAssertEqual(DesktopPairingEngine.remainingMinutes(for: session, at: oneSecondLeft), 1)

        XCTAssertTrue(session.isExpired(at: session.expiresAt))
        XCTAssertEqual(DesktopPairingEngine.remainingMinutes(for: session, at: session.expiresAt), 0)

        let past = session.expiresAt.addingTimeInterval(120)
        XCTAssertTrue(session.isExpired(at: past))
        XCTAssertEqual(DesktopPairingEngine.remainingMinutes(for: session, at: past), 0)
    }

    @MainActor
    func testSettingsViewModelDesktopVerificationWorkflow() {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let session = DesktopPairingEngine.makeSession(seed: 99, now: start)
        let viewModel = SettingsViewModel(now: start, initialSession: session)

        XCTAssertFalse(viewModel.verifyEnteredPairingCode("BAD", at: start))
        XCTAssertNotNil(viewModel.errorMessage)

        let wrongCode = session.code == "AAA-222" ? "BBB-333" : "AAA-222"
        XCTAssertFalse(viewModel.verifyEnteredPairingCode(wrongCode, at: start))
        XCTAssertEqual(viewModel.errorMessage, "Code does not match your active desktop session.")

        let compactLowercase = session.code.replacingOccurrences(of: "-", with: "").lowercased()
        XCTAssertTrue(viewModel.verifyEnteredPairingCode(compactLowercase, at: start))
        XCTAssertNil(viewModel.errorMessage)
        XCTAssertEqual(viewModel.pairingCodeInput, session.code)

        XCTAssertFalse(
            viewModel.verifyEnteredPairingCode(
                session.code,
                at: session.expiresAt.addingTimeInterval(1)
            )
        )
        XCTAssertEqual(
            viewModel.errorMessage,
            "This pairing code has expired. Generate a new code to continue."
        )

        viewModel.generateDesktopPairingSession(now: start.addingTimeInterval(2_000))
        XCTAssertFalse(viewModel.desktopSession.isExpired(at: start.addingTimeInterval(2_000)))
        XCTAssertNil(viewModel.errorMessage)
    }

    func testLegalDocumentCatalogCompleteness() {
        XCTAssertEqual(LegalDocumentKind.allCases.count, 4)

        for kind in LegalDocumentKind.allCases {
            XCTAssertEqual(kind.id, kind.rawValue)
            XCTAssertFalse(kind.title.isEmpty)
            XCTAssertFalse(kind.subtitle.isEmpty)
            XCTAssertFalse(kind.systemImage.isEmpty)
            XCTAssertFalse(kind.lastUpdated.isEmpty)
            XCTAssertFalse(kind.sections.isEmpty)

            let sectionIDs = kind.sections.map(\.id)
            XCTAssertEqual(Set(sectionIDs).count, sectionIDs.count)

            for section in kind.sections {
                XCTAssertFalse(section.heading.isEmpty)
                XCTAssertFalse(section.body.isEmpty)
            }
        }
    }
}
