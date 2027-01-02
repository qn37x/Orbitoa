import Foundation
import XCTest

@testable import LiviiApp

final class LiviiModelTierSelectorTests: XCTestCase {
    private let oneGiB: UInt64 = 1024 * 1024 * 1024

    func testSelectsCompact2BForSixGBAndLowHeadroomDevices() {
        let sixGB = 6 * oneGiB
        let eightGB = 8 * oneGiB
        let generousHeadroom = 5 * oneGiB
        let noEntitlementHeadroom = UInt64(3.3 * Double(oneGiB))

        XCTAssertEqual(
            LiviiModelTierSelector.selectTier(
                physicalMemoryBytes: sixGB,
                availableMemoryBytes: generousHeadroom
            ),
            .compact2B
        )
        XCTAssertEqual(
            LiviiModelTierSelector.selectTier(
                physicalMemoryBytes: eightGB,
                availableMemoryBytes: noEntitlementHeadroom
            ),
            .compact2B
        )
        XCTAssertEqual(
            LiviiModelTierSelector.selectTier(
                physicalMemoryBytes: eightGB,
                availableMemoryBytes: nil
            ),
            .compact2B
        )
    }

    func testSelectsBalanced4BWhenPhysicalRAMAndHeadroomMeetThresholds() {
        let eightGB = 8 * oneGiB
        let twelveGB = 12 * oneGiB
        let exactThreshold = LiviiModelTierSelector.balancedMinimumAvailableMemoryBytes
        let plentyHeadroom = 6 * oneGiB

        XCTAssertEqual(
            LiviiModelTierSelector.selectTier(
                physicalMemoryBytes: eightGB,
                availableMemoryBytes: UInt64(5.5 * Double(oneGiB))
            ),
            .balanced4B
        )
        XCTAssertEqual(
            LiviiModelTierSelector.selectTier(
                physicalMemoryBytes: twelveGB,
                availableMemoryBytes: exactThreshold
            ),
            .balanced4B
        )
        XCTAssertEqual(
            LiviiModelTierSelector.selectTier(
                physicalMemoryBytes: 16 * oneGiB,
                availableMemoryBytes: plentyHeadroom
            ),
            .balanced4B
        )
    }

    func testFallsBackToCompact2BWhenAvailableMemoryIsLowOrThermalIsCritical() {
        let twelveGB = 12 * oneGiB
        let justBelowThreshold = LiviiModelTierSelector.balancedMinimumAvailableMemoryBytes - 1024
        let sideloadedHeadroom = 2 * oneGiB

        XCTAssertEqual(
            LiviiModelTierSelector.selectTier(
                physicalMemoryBytes: twelveGB,
                availableMemoryBytes: justBelowThreshold
            ),
            .compact2B
        )
        XCTAssertEqual(
            LiviiModelTierSelector.selectTier(
                physicalMemoryBytes: twelveGB,
                availableMemoryBytes: sideloadedHeadroom
            ),
            .compact2B
        )
        XCTAssertEqual(
            LiviiModelTierSelector.selectTier(
                physicalMemoryBytes: twelveGB,
                availableMemoryBytes: 6 * oneGiB,
                thermalState: .critical
            ),
            .compact2B
        )
    }

    func testTierMetadataAndDeviceCapabilitiesHideInternalModelNames() {
        XCTAssertEqual(LiviiModelTier.compact2B.huggingFaceRepo, "qn37x/livii-qwen35-4b-v4-1-mlx-4bit")
        XCTAssertEqual(LiviiModelTier.balanced4B.huggingFaceRepo, "qn37x/livii-qwen35-4b-v4-1-mlx-4bit")
        XCTAssertEqual(LiviiModelTier.compact2B.userFacingModeLabel, "Standard mode")
        XCTAssertEqual(LiviiModelTier.balanced4B.userFacingModeLabel, "Advanced mode")

        let standardCaps = LiviiDeviceCapabilities(
            physicalMemoryBytes: 8 * oneGiB,
            availableMemoryBytes: UInt64(3.3 * Double(oneGiB)),
            isSimulator: false
        )
        XCTAssertEqual(standardCaps.selectedTier, .compact2B)
        XCTAssertEqual(standardCaps.userFacingModeLabel, "Standard mode")

        let advancedCaps = LiviiDeviceCapabilities(
            physicalMemoryBytes: 8 * oneGiB,
            availableMemoryBytes: UInt64(5.5 * Double(oneGiB)),
            isSimulator: false
        )
        XCTAssertEqual(advancedCaps.selectedTier, .balanced4B)
        XCTAssertEqual(advancedCaps.userFacingModeLabel, "Advanced mode")

        let sideloadFallbackCaps = LiviiDeviceCapabilities(
            physicalMemoryBytes: 12 * oneGiB,
            availableMemoryBytes: 2 * oneGiB,
            isSimulator: false
        )
        XCTAssertEqual(sideloadFallbackCaps.selectedTier, .compact2B)
        XCTAssertEqual(sideloadFallbackCaps.userFacingModeLabel, "Standard mode")

        for tier in LiviiModelTier.allCases {
            let uiLabel = tier.userFacingModeLabel.lowercased()
            for forbidden in ["qwen", "mlx", "2b", "4b"] {
                XCTAssertFalse(uiLabel.contains(forbidden), "UI label leaked '\(forbidden)'")
            }
            XCTAssertEqual(tier.downloadURL.scheme, "https")
            XCTAssertEqual(tier.downloadURL.host, "huggingface.co")
        }
    }
}
