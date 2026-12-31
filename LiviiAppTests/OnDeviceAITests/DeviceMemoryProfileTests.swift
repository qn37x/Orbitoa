import Foundation
import XCTest

@testable import LiviiApp

final class DeviceMemoryProfileTests: XCTestCase {
    private static let bytesPerGiB: Double = 1024 * 1024 * 1024
    private static let bytesPerMiB: Int = 1024 * 1024

    private func giB(_ value: Double) -> UInt64 {
        UInt64((value * Self.bytesPerGiB).rounded())
    }

    func testIPhone16ProWithIncreasedMemoryLimitSelectsBalanced4BAnd32MBNominal() {
        let snapshot = DeviceMemorySnapshot(
            hardwareIdentifier: "iPhone17,1",
            physicalMemoryBytes: giB(8.0),
            availableMemoryBytes: giB(5.5),
            thermalState: .nominal
        )

        let budget = DeviceMemoryPolicy.resolve(snapshot: snapshot)

        XCTAssertEqual(budget.recommendedTier, .balanced4B)
        XCTAssertEqual(budget.metalCacheLimitBytes, 32 * Self.bytesPerMiB)
        XCTAssertEqual(budget.metalCacheLimitMB, 32)
        XCTAssertEqual(budget.maxTokens, 1024)
        XCTAssertEqual(budget.maxImageLongEdge, 768)
        XCTAssertFalse(budget.clearCacheAfterEachTurn)
        XCTAssertTrue(budget.hasIncreasedMemoryHeadroom)
        XCTAssertEqual(budget.snapshot.hardwareIdentifier, "iPhone17,1")
    }

    func testIPhone16ProWithoutEntitlementFallsBackToCompact2BAnd24MBNominal() {
        let snapshot = DeviceMemorySnapshot(
            hardwareIdentifier: "iPhone17,1",
            physicalMemoryBytes: giB(8.0),
            availableMemoryBytes: giB(3.3),
            thermalState: .nominal
        )

        let budget = DeviceMemoryPolicy.resolve(snapshot: snapshot)

        XCTAssertEqual(budget.recommendedTier, .compact2B)
        XCTAssertEqual(budget.metalCacheLimitBytes, 24 * Self.bytesPerMiB)
        XCTAssertEqual(budget.metalCacheLimitMB, 24)
        XCTAssertEqual(budget.maxTokens, 768)
        XCTAssertEqual(budget.maxImageLongEdge, 768)
        XCTAssertFalse(budget.clearCacheAfterEachTurn)
        XCTAssertFalse(budget.hasIncreasedMemoryHeadroom)
    }

    func testAllFourThermalStatesApplyExpectedCacheTokensAndImageCuts() {
        let nominal = DeviceMemoryPolicy.resolve(
            snapshot: DeviceMemorySnapshot(
                hardwareIdentifier: "iPhone17,1",
                physicalMemoryBytes: giB(8.0),
                availableMemoryBytes: giB(5.5),
                thermalState: .nominal
            )
        )
        let fair = DeviceMemoryPolicy.resolve(
            snapshot: DeviceMemorySnapshot(
                hardwareIdentifier: "iPhone17,1",
                physicalMemoryBytes: giB(8.0),
                availableMemoryBytes: giB(5.5),
                thermalState: .fair
            )
        )
        let serious = DeviceMemoryPolicy.resolve(
            snapshot: DeviceMemorySnapshot(
                hardwareIdentifier: "iPhone17,1",
                physicalMemoryBytes: giB(8.0),
                availableMemoryBytes: giB(5.5),
                thermalState: .serious
            )
        )
        let critical = DeviceMemoryPolicy.resolve(
            snapshot: DeviceMemorySnapshot(
                hardwareIdentifier: "iPhone17,1",
                physicalMemoryBytes: giB(8.0),
                availableMemoryBytes: giB(5.5),
                thermalState: .critical
            )
        )

        XCTAssertEqual(nominal.recommendedTier, .balanced4B)
        XCTAssertEqual(nominal.metalCacheLimitBytes, 32 * Self.bytesPerMiB)
        XCTAssertEqual(nominal.maxTokens, 1024)
        XCTAssertEqual(nominal.maxImageLongEdge, 768)
        XCTAssertFalse(nominal.clearCacheAfterEachTurn)

        XCTAssertEqual(fair.recommendedTier, .balanced4B)
        XCTAssertEqual(fair.metalCacheLimitBytes, 24 * Self.bytesPerMiB)
        XCTAssertEqual(fair.maxTokens, 640)
        XCTAssertEqual(fair.maxImageLongEdge, 640)
        XCTAssertFalse(fair.clearCacheAfterEachTurn)

        XCTAssertEqual(serious.recommendedTier, .balanced4B)
        XCTAssertEqual(serious.metalCacheLimitBytes, 16 * Self.bytesPerMiB)
        XCTAssertEqual(serious.maxTokens, 384)
        XCTAssertEqual(serious.maxImageLongEdge, 512)
        XCTAssertTrue(serious.clearCacheAfterEachTurn)

        XCTAssertEqual(critical.recommendedTier, .compact2B)
        XCTAssertEqual(critical.metalCacheLimitBytes, 8 * Self.bytesPerMiB)
        XCTAssertEqual(critical.maxTokens, 256)
        XCTAssertEqual(critical.maxImageLongEdge, 384)
        XCTAssertTrue(critical.clearCacheAfterEachTurn)
    }

    func testLowHeadroomAndHighRAMBaseCacheBranches() {
        let lowHeadroomNominal = DeviceMemoryPolicy.resolve(
            snapshot: DeviceMemorySnapshot(
                hardwareIdentifier: "iPhone15,2",
                physicalMemoryBytes: giB(6.0),
                availableMemoryBytes: giB(2.4),
                thermalState: .nominal
            )
        )
        XCTAssertEqual(lowHeadroomNominal.recommendedTier, .compact2B)
        XCTAssertEqual(lowHeadroomNominal.metalCacheLimitMB, 16)
        XCTAssertEqual(lowHeadroomNominal.maxTokens, 768)

        let lowHeadroomFair = DeviceMemoryPolicy.resolve(
            snapshot: DeviceMemorySnapshot(
                hardwareIdentifier: "iPhone15,2",
                physicalMemoryBytes: giB(6.0),
                availableMemoryBytes: giB(2.4),
                thermalState: .fair
            )
        )
        XCTAssertEqual(lowHeadroomFair.metalCacheLimitMB, 16)
        XCTAssertEqual(lowHeadroomFair.maxTokens, 640)
        XCTAssertEqual(lowHeadroomFair.maxImageLongEdge, 640)
        XCTAssertFalse(lowHeadroomFair.clearCacheAfterEachTurn)

        let highRAMNoEntitlement = DeviceMemoryPolicy.resolve(
            snapshot: DeviceMemorySnapshot(
                hardwareIdentifier: "iPad16,3",
                physicalMemoryBytes: giB(12.0),
                availableMemoryBytes: giB(3.5),
                thermalState: .nominal
            )
        )
        XCTAssertEqual(highRAMNoEntitlement.recommendedTier, .compact2B)
        XCTAssertEqual(highRAMNoEntitlement.metalCacheLimitMB, 32)
        XCTAssertEqual(highRAMNoEntitlement.maxTokens, 768)
    }

    func testThresholdBoundariesForBalanced4B() {
        let exactPass = DeviceMemoryPolicy.resolve(
            snapshot: DeviceMemorySnapshot(
                hardwareIdentifier: "iPhone17,1",
                physicalMemoryBytes: giB(7.5),
                availableMemoryBytes: giB(4.2),
                thermalState: .nominal
            )
        )
        XCTAssertEqual(exactPass.recommendedTier, .balanced4B)

        let belowRAM = DeviceMemoryPolicy.resolve(
            snapshot: DeviceMemorySnapshot(
                hardwareIdentifier: "iPhone16,1",
                physicalMemoryBytes: giB(7.4),
                availableMemoryBytes: giB(5.5),
                thermalState: .nominal
            )
        )
        XCTAssertEqual(belowRAM.recommendedTier, .compact2B)

        let belowHeadroom = DeviceMemoryPolicy.resolve(
            snapshot: DeviceMemorySnapshot(
                hardwareIdentifier: "iPhone17,1",
                physicalMemoryBytes: giB(8.0),
                availableMemoryBytes: giB(4.1),
                thermalState: .nominal
            )
        )
        XCTAssertEqual(belowHeadroom.recommendedTier, .compact2B)
    }
}
