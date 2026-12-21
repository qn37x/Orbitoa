import Foundation
import XCTest

@testable import NebliiApp

final class NebliiModelTierSelectorTests: XCTestCase {
    private let oneGiB: UInt64 = 1024 * 1024 * 1024

    func testSelectsCompact2BForSixGBAndEightGBDevices() {
        let sixGB = 6 * oneGiB
        let eightGB = 8 * oneGiB
        let generousHeadroom = 5 * oneGiB

        XCTAssertEqual(
            NebliiModelTierSelector.selectTier(
                physicalMemoryBytes: sixGB,
                availableMemoryBytes: generousHeadroom
            ),
            .compact2B
        )
        XCTAssertEqual(
            NebliiModelTierSelector.selectTier(
                physicalMemoryBytes: eightGB,
                availableMemoryBytes: generousHeadroom
            ),
            .compact2B
        )
        XCTAssertEqual(
            NebliiModelTierSelector.selectTier(
                physicalMemoryBytes: eightGB,
                availableMemoryBytes: nil
            ),
            .compact2B
        )
    }

    func testSelectsPro4BAboveEightGBWhenHeadroomMeetsThreshold() {
        let twelveGB = 12 * oneGiB
        let exactThreshold = NebliiModelTierSelector.proMinimumAvailableMemoryBytes
        let plentyHeadroom = 6 * oneGiB

        XCTAssertEqual(
            NebliiModelTierSelector.selectTier(
                physicalMemoryBytes: twelveGB,
                availableMemoryBytes: exactThreshold
            ),
            .pro4B
        )
        XCTAssertEqual(
            NebliiModelTierSelector.selectTier(
                physicalMemoryBytes: 16 * oneGiB,
                availableMemoryBytes: plentyHeadroom
            ),
            .pro4B
        )
    }

    func testFallsBackToCompact2BWhenAvailableMemoryIsLowOrUnavailable() {
        let twelveGB = 12 * oneGiB
        let justBelowThreshold = NebliiModelTierSelector.proMinimumAvailableMemoryBytes - 1
        let sideloadedHeadroom = 2 * oneGiB

        XCTAssertEqual(
            NebliiModelTierSelector.selectTier(
                physicalMemoryBytes: twelveGB,
                availableMemoryBytes: justBelowThreshold
            ),
            .compact2B
        )
        XCTAssertEqual(
            NebliiModelTierSelector.selectTier(
                physicalMemoryBytes: twelveGB,
                availableMemoryBytes: sideloadedHeadroom
            ),
            .compact2B
        )
        XCTAssertEqual(
            NebliiModelTierSelector.selectTier(
                physicalMemoryBytes: twelveGB,
                availableMemoryBytes: nil
            ),
            .compact2B
        )
    }

    func testTierMetadataAndDeviceCapabilitiesHideInternalModelNames() {
        XCTAssertEqual(NebliiModelTier.compact2B.huggingFaceRepo, "mlx-community/Qwen3.5-2B-4bit")
        XCTAssertEqual(NebliiModelTier.pro4B.huggingFaceRepo, "mlx-community/Qwen3.5-4B-4bit")
        XCTAssertEqual(NebliiModelTier.compact2B.userFacingModeLabel, "Modo estándar")
        XCTAssertEqual(NebliiModelTier.pro4B.userFacingModeLabel, "Modo avanzado")

        let standardCaps = NebliiDeviceCapabilities(
            physicalMemoryBytes: 8 * oneGiB,
            availableMemoryBytes: 4 * oneGiB,
            isSimulator: false
        )
        XCTAssertEqual(standardCaps.selectedTier, .compact2B)
        XCTAssertEqual(standardCaps.userFacingModeLabel, "Modo estándar")

        let advancedCaps = NebliiDeviceCapabilities(
            physicalMemoryBytes: 12 * oneGiB,
            availableMemoryBytes: 4 * oneGiB,
            isSimulator: false
        )
        XCTAssertEqual(advancedCaps.selectedTier, .pro4B)
        XCTAssertEqual(advancedCaps.userFacingModeLabel, "Modo avanzado")

        let sideloadFallbackCaps = NebliiDeviceCapabilities(
            physicalMemoryBytes: 12 * oneGiB,
            availableMemoryBytes: 2 * oneGiB,
            isSimulator: false
        )
        XCTAssertEqual(sideloadFallbackCaps.selectedTier, .compact2B)
        XCTAssertEqual(sideloadFallbackCaps.userFacingModeLabel, "Modo estándar")

        for tier in NebliiModelTier.allCases {
            let uiLabel = tier.userFacingModeLabel.lowercased()
            for forbidden in ["qwen", "mlx", "2b", "4b"] {
                XCTAssertFalse(uiLabel.contains(forbidden), "UI label leaked '\(forbidden)'")
            }
            XCTAssertEqual(tier.downloadURL.scheme, "https")
            XCTAssertEqual(tier.downloadURL.host, "huggingface.co")
        }
    }
}
