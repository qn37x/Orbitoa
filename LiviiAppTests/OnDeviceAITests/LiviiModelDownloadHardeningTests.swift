import Foundation
import XCTest

@testable import LiviiApp

private actor MockBundlePreparationState {
    var shouldFail = true
    var callCount = 0
    var receivedTier: LiviiModelTier?
    var gateContinuation: CheckedContinuation<Void, Never>?

    func setShouldFail(_ value: Bool) { shouldFail = value }

    func waitForGateIfNeeded(hold: Bool) async {
        guard hold else { return }
        await withCheckedContinuation { continuation in
            gateContinuation = continuation
        }
    }

    func releaseGate() {
        gateContinuation?.resume()
        gateContinuation = nil
    }

    func prepare(modelURL: URL, tier: LiviiModelTier, hold: Bool) async throws -> URL {
        callCount += 1
        receivedTier = tier
        await waitForGateIfNeeded(hold: hold)
        if shouldFail {
            throw ModelDownloadError.invalidHTTPStatus(503)
        }
        return LiviiModelBundlePreparer.bundleDirectoryURL(for: modelURL)
    }
}

private final class MockHardeningDownloadTransport: ModelDownloadTransport, @unchecked Sendable {
    private(set) var startCount = 0
    private(set) var lastResumeData: Data?
    private var eventCallback: (@Sendable (ModelDownloadEvent) -> Void)?

    func startDownload(
        from sourceURL: URL,
        resumeData: Data?,
        destinationURL: URL,
        onEvent: @escaping @Sendable (ModelDownloadEvent) -> Void
    ) {
        _ = (sourceURL, destinationURL)
        startCount += 1
        lastResumeData = resumeData
        eventCallback = onEvent
    }

    func emit(_ event: ModelDownloadEvent) {
        eventCallback?(event)
    }

    func pauseDownload(completion: @escaping @Sendable (Data?) -> Void) {
        completion(Data("resume-token".utf8))
    }

    func cancelDownload() {}
}

@MainActor
final class LiviiModelDownloadHardeningTests: XCTestCase {
    private var tempDir: URL = FileManager.default.temporaryDirectory

    override func setUpWithError() throws {
        try super.setUpWithError()
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("livii-dl-hardening-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: tempDir)
        try super.tearDownWithError()
    }

    func testInsufficientDiskSpacePreFlightBlocksDownloadBeforeTransportStarts() {
        let transport = MockHardeningDownloadTransport()
        let manager = LiviiModelDownloadManager(
            tier: .compact2B,
            baseDirectory: tempDir,
            transport: transport,
            minimumValidModelBytes: 64,
            requiredDiskBytes: 2_000_000_000,
            availableDiskSpaceProvider: { _ in 50_000_000 }
        )

        manager.startDownload()

        XCTAssertEqual(transport.startCount, 0)
        if case .failed(let message) = manager.state {
            XCTAssertTrue(message.localizedCaseInsensitiveContains("storage"))
        } else {
            XCTFail("Expected insufficient disk space failure, got \(manager.state)")
        }
    }

    func testStreamingSHA256VerificationAcceptsMatchingAndPurgesMismatchedModel() async throws {
        let modelURL = try ModelStorageLocator.modelFileURL(tier: .compact2B, baseDirectory: tempDir)
        let payload = Data(repeating: 0x5A, count: 256)
        try payload.write(to: modelURL)
        let expectedDigest = try LiviiModelIntegrityVerifier.sha256Hex(of: modelURL)
        XCTAssertEqual(expectedDigest.count, 64)

        // Matching SHA-256 validates cleanly
        let validTransport = MockHardeningDownloadTransport()
        let validManager = LiviiModelDownloadManager(
            tier: .compact2B,
            baseDirectory: tempDir,
            transport: validTransport,
            minimumValidModelBytes: 64,
            expectedSHA256: expectedDigest,
            requiredDiskBytes: 128,
            availableDiskSpaceProvider: { _ in 10_000_000_000 }
        )
        XCTAssertEqual(validManager.state, .ready(modelURL: modelURL))

        // Mismatched SHA-256 purges corrupted file and reports checksumMismatch on completion
        let badTransport = MockHardeningDownloadTransport()
        let badManager = LiviiModelDownloadManager(
            tier: .compact2B,
            baseDirectory: tempDir,
            transport: badTransport,
            minimumValidModelBytes: 64,
            expectedSHA256: String(repeating: "0", count: 64),
            requiredDiskBytes: 128,
            availableDiskSpaceProvider: { _ in 10_000_000_000 }
        )
        XCTAssertEqual(badManager.state, .notDownloaded)
        XCTAssertFalse(FileManager.default.fileExists(atPath: modelURL.path))

        badManager.startDownload()
        try payload.write(to: modelURL)
        badTransport.emit(.completed(fileURL: modelURL))
        try await Task.sleep(for: .milliseconds(50))

        XCTAssertFalse(FileManager.default.fileExists(atPath: modelURL.path))
        XCTAssertEqual(badManager.state, .failed(ModelDownloadError.checksumMismatch.localizedDescription))
    }

    func testBackgroundConfigurationSupportsConnectivityRecoveryAndResumeData() async throws {
        let config = URLSessionModelDownloadTransport.makeBackgroundConfiguration(bundleIdentifier: "com.livii.app")
        XCTAssertEqual(config.identifier, "com.livii.app.model-download")
        XCTAssertFalse(config.isDiscretionary)
        XCTAssertTrue(config.sessionSendsLaunchEvents)
        XCTAssertTrue(config.waitsForConnectivity)
        XCTAssertTrue(config.allowsCellularAccess)

        let transport = MockHardeningDownloadTransport()
        let manager = LiviiModelDownloadManager(
            tier: .compact2B,
            baseDirectory: tempDir,
            transport: transport,
            minimumValidModelBytes: 64,
            requiredDiskBytes: 128,
            availableDiskSpaceProvider: { _ in 10_000_000_000 }
        )

        manager.startDownload()
        let resumeBlob = Data("wifi-drop-resume-data".utf8)
        transport.emit(.failed(message: "Connection lost", resumeData: resumeBlob))
        try await Task.sleep(for: .milliseconds(50))

        XCTAssertTrue(manager.hasResumeData)
        manager.resumeDownload()
        XCTAssertEqual(transport.startCount, 2)
        XCTAssertEqual(transport.lastResumeData, resumeBlob)
    }

    func testMetadataFailureBlocksReadyPreservesWeightsAndRetriesCleanly() async throws {
        let modelURL = try ModelStorageLocator.modelFileURL(tier: .compact2B, baseDirectory: tempDir)
        let transport = MockHardeningDownloadTransport()
        let prepState = MockBundlePreparationState()
        let manager = LiviiModelDownloadManager(
            tier: .compact2B,
            baseDirectory: tempDir,
            transport: transport,
            minimumValidModelBytes: 64,
            requiredDiskBytes: 128,
            availableDiskSpaceProvider: { _ in 10_000_000_000 },
            bundlePreparer: { url, tier in
                try await prepState.prepare(modelURL: url, tier: tier, hold: false)
            }
        )

        manager.startDownload()
        XCTAssertEqual(transport.startCount, 1)
        try Data(repeating: 0x3C, count: 128).write(to: modelURL, options: .atomic)
        transport.emit(.completed(fileURL: modelURL))
        try await Task.sleep(for: .milliseconds(60))

        XCTAssertFalse(manager.state.isReady)
        XCTAssertNotNil(manager.state.errorMessage)
        XCTAssertTrue(FileManager.default.fileExists(atPath: modelURL.path))
        let failedCalls = await prepState.callCount
        XCTAssertEqual(failedCalls, 1)

        await prepState.setShouldFail(false)
        manager.retryDownload()
        XCTAssertEqual(transport.startCount, 1)
        try await Task.sleep(for: .milliseconds(60))

        XCTAssertEqual(manager.state, .ready(modelURL: modelURL))
        let totalCalls = await prepState.callCount
        XCTAssertEqual(totalCalls, 2)
    }

    func testReadyWaitsUntilBundlePreparationFinishes() async throws {
        let modelURL = try ModelStorageLocator.modelFileURL(tier: .compact2B, baseDirectory: tempDir)
        let transport = MockHardeningDownloadTransport()
        let prepState = MockBundlePreparationState()
        await prepState.setShouldFail(false)
        let manager = LiviiModelDownloadManager(
            tier: .compact2B,
            baseDirectory: tempDir,
            transport: transport,
            minimumValidModelBytes: 64,
            requiredDiskBytes: 128,
            availableDiskSpaceProvider: { _ in 10_000_000_000 },
            bundlePreparer: { url, tier in
                try await prepState.prepare(modelURL: url, tier: tier, hold: true)
            }
        )

        manager.startDownload()
        try Data(repeating: 0x4D, count: 128).write(to: modelURL, options: .atomic)
        transport.emit(.completed(fileURL: modelURL))
        try await Task.sleep(for: .milliseconds(60))

        XCTAssertTrue(manager.state.isDownloading)
        XCTAssertFalse(manager.state.isReady)
        XCTAssertEqual(manager.state.progress, 0.99, accuracy: 0.001)

        await prepState.releaseGate()
        try await Task.sleep(for: .milliseconds(60))

        XCTAssertEqual(manager.state, .ready(modelURL: modelURL))
        let capturedTier = await prepState.receivedTier
        XCTAssertEqual(capturedTier, .compact2B)
    }
}
