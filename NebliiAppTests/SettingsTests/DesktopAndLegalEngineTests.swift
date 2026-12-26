import Foundation
import SwiftUI
import XCTest

@testable import NebliiApp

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
