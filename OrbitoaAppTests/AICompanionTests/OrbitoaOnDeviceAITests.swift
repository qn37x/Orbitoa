import Foundation
import SwiftData
import SwiftUI
import XCTest

@testable import OrbitoaApp

private final class OnDeviceAITestTransport: ModelDownloadTransport, @unchecked Sendable {
    private let lock = NSLock()
    private var _resumeDataHistory: [Data?] = []
    private var _pauseData: Data?
    private var _onEvent: (@Sendable (ModelDownloadEvent) -> Void)?

    var resumeDataHistory: [Data?] { lock.withLock { _resumeDataHistory } }
    func setPauseData(_ data: Data?) { lock.withLock { _pauseData = data } }
    func emit(_ event: ModelDownloadEvent) { lock.withLock { _onEvent }?(event) }

    func startDownload(
        from sourceURL: URL, resumeData: Data?, destinationURL: URL,
        onEvent: @escaping @Sendable (ModelDownloadEvent) -> Void
    ) {
        lock.withLock { _resumeDataHistory.append(resumeData); _onEvent = onEvent }
    }

    func pauseDownload(completion: @escaping @Sendable (Data?) -> Void) {
        completion(lock.withLock { _pauseData })
    }

    func cancelDownload() {}
}

private actor OnDeviceAITestRuntime: GemmaInferenceRuntime {
    func initialize(configuration: GemmaRuntimeConfiguration, systemPrompt: String) async throws {}
    func send(parts: [GemmaMessagePart]) async throws -> String { "Orbitoa organized your day." }
    func resetConversation(systemPrompt: String) async throws {}
    func close() async {}
}

final class OrbitoaOnDeviceAITests: XCTestCase {
    private var tempDirectories: [URL] = []

    override func tearDown() {
        tempDirectories.forEach { try? FileManager.default.removeItem(at: $0) }
        tempDirectories = []
        super.tearDown()
    }

    private func makeTempDirectory() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("orbitoa-ondevice-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        tempDirectories.append(dir)
        return dir
    }

    @MainActor
    func testTruncatedModelValidationAndServiceReset() async throws {
        let truncatedURL = try makeTempDirectory().appendingPathComponent("truncated.litertlm")
        try Data([0x01, 0x02, 0x03, 0x04]).write(to: truncatedURL)
        XCTAssertThrowsError(
            try GemmaModelFileValidator.validatedCanonicalPath(for: truncatedURL, minimumBytes: 1024)
        ) { error in
            guard case GemmaPlannerEngineError.modelFileCorrupted = error else {
                return XCTFail("Expected modelFileCorrupted, got \(error)")
            }
        }
        XCTAssertFalse(FileManager.default.fileExists(atPath: truncatedURL.path))
        XCTAssertTrue(GemmaCompanionService().downloadManager === ModelDownloadManager.shared)

        let modelDir = try makeTempDirectory()
        let modelURL = try ModelStorageLocator.modelFileURL(baseDirectory: modelDir)
        try Data([0x4C, 0x54, 0x52, 0x54]).write(to: modelURL)
        let manager = ModelDownloadManager(
            baseDirectory: modelDir, transport: OnDeviceAITestTransport(), minimumValidModelBytes: 1
        )
        let caps = GemmaDeviceCapabilities(physicalMemoryBytes: 8 * 1024 * 1024 * 1024, isSimulator: false)
        let engine = GemmaPlannerEngine(
            runtime: OnDeviceAITestRuntime(), capabilities: caps,
            taskToolRegistry: GemmaTaskToolRegistry(), observeMemoryWarnings: false, minimumModelBytes: 1024
        )
        let service = GemmaCompanionService(downloadManager: manager, engine: engine, deviceCapabilities: caps)
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let defaults = OrbitoaSharedDefaults(suiteName: "group.orbitoa.test.\(UUID().uuidString)")

        do {
            _ = try await service.sendTurn(text: "Plan", modelContext: container.mainContext, sharedDefaults: defaults)
            XCTFail("Expected modelFileCorrupted")
        } catch let error as GemmaPlannerEngineError {
            guard case .modelFileCorrupted = error else { return XCTFail("Unexpected error: \(error)") }
        }
        XCTAssertFalse(FileManager.default.fileExists(atPath: modelURL.path))
        XCTAssertEqual(manager.state, .notDownloaded)

        try Data([0x4C, 0x54, 0x52, 0x54]).write(to: modelURL)
        manager.refreshState()
        XCTAssertTrue(manager.state.isReady)
        try FileManager.default.removeItem(at: modelURL)
        do {
            _ = try await service.sendTurn(text: "Plan", modelContext: container.mainContext, sharedDefaults: defaults)
            XCTFail("Expected modelFileMissing")
        } catch let error as GemmaPlannerEngineError {
            guard case .modelFileMissing = error else { return XCTFail("Unexpected error: \(error)") }
        }
        XCTAssertEqual(manager.state, .notDownloaded)
    }

    func testEngineCacheDirectoryAndTokenBudget() throws {
        let customCachePath = GemmaRuntimeConfiguration.resolveEngineCacheDirectory(
            cachesDirectoryURL: try makeTempDirectory()
        )
        XCTAssertTrue(customCachePath.hasSuffix("/\(GemmaRuntimeConfiguration.engineCacheDirectoryName)"))
        XCTAssertTrue(FileManager.default.fileExists(atPath: customCachePath))
        XCTAssertFalse(customCachePath.contains("group.com.orbitoa.shared"))

        let defaultCachePath = GemmaRuntimeConfiguration.resolveEngineCacheDirectory()
        XCTAssertTrue(defaultCachePath.hasSuffix("/OrbitoaEngineCache"))
        XCTAssertTrue(FileManager.default.fileExists(atPath: defaultCachePath))
        XCTAssertFalse(defaultCachePath.contains("group.com.orbitoa.shared"))

        let resolved = GemmaRuntimeConfiguration.resolve(modelPath: "/tmp/model.litertlm", isSimulator: false)
        XCTAssertEqual(resolved.cacheDir, defaultCachePath)
        XCTAssertTrue((1024...2048).contains(GemmaRuntimeConfiguration.defaultMaxNumTokens))
    }

    func testAudioChunkFrameRangesForShortExactAndLongNotes() {
        let rate = 16_000
        XCTAssertEqual(
            GemmaAudioWAVProcessor.computeChunkFrameRanges(
                totalFrames: 10 * rate, sampleRate: rate, chunkDurationSeconds: 28, overlapSeconds: 1.0
            ),
            [GemmaAudioChunkRange(startFrame: 0, frameCount: 160_000, chunkIndex: 0, totalChunks: 1)]
        )
        XCTAssertEqual(
            GemmaAudioWAVProcessor.computeChunkFrameRanges(
                totalFrames: 28 * rate, sampleRate: rate, chunkDurationSeconds: 28, overlapSeconds: 1.0
            ),
            [GemmaAudioChunkRange(startFrame: 0, frameCount: 448_000, chunkIndex: 0, totalChunks: 1)]
        )
        XCTAssertEqual(
            GemmaAudioWAVProcessor.computeChunkFrameRanges(
                totalFrames: 65 * rate, sampleRate: rate, chunkDurationSeconds: 28, overlapSeconds: 1.0
            ),
            [
                GemmaAudioChunkRange(startFrame: 0, frameCount: 448_000, chunkIndex: 0, totalChunks: 3),
                GemmaAudioChunkRange(startFrame: 432_000, frameCount: 448_000, chunkIndex: 1, totalChunks: 3),
                GemmaAudioChunkRange(startFrame: 864_000, frameCount: 176_000, chunkIndex: 2, totalChunks: 3)
            ]
        )
        XCTAssertEqual(
            GemmaAudioWAVProcessor.computeChunkFrameRanges(
                totalFrames: 65 * rate, sampleRate: rate, chunkDurationSeconds: 28, overlapSeconds: 0.0
            ),
            [
                GemmaAudioChunkRange(startFrame: 0, frameCount: 448_000, chunkIndex: 0, totalChunks: 3),
                GemmaAudioChunkRange(startFrame: 448_000, frameCount: 448_000, chunkIndex: 1, totalChunks: 3),
                GemmaAudioChunkRange(startFrame: 896_000, frameCount: 144_000, chunkIndex: 2, totalChunks: 3)
            ]
        )
    }

    @MainActor
    func testBackgroundURLSessionConfigResumeDataAndCoordinator() async throws {
        let config = URLSessionModelDownloadTransport.makeBackgroundConfiguration(bundleIdentifier: "com.orbitoa.test")
        XCTAssertEqual(config.identifier, "com.orbitoa.test.model-download")
        XCTAssertFalse(config.isDiscretionary)
        XCTAssertTrue(config.sessionSendsLaunchEvents)

        let transport = OnDeviceAITestTransport()
        let pauseData = Data("pause-resume".utf8)
        let failData = Data("failure-resume".utf8)
        transport.setPauseData(pauseData)

        let manager = ModelDownloadManager(
            baseDirectory: try makeTempDirectory(), transport: transport, minimumValidModelBytes: 1
        )
        manager.startDownload()
        manager.pauseDownload()
        try await Task.sleep(nanoseconds: 30_000_000)
        XCTAssertTrue(manager.state.isPaused)
        XCTAssertTrue(manager.hasResumeData)

        manager.resumeDownload()
        XCTAssertEqual(transport.resumeDataHistory.last ?? nil, pauseData)

        transport.emit(.failed(message: "Connection lost", resumeData: failData))
        try await Task.sleep(nanoseconds: 30_000_000)
        XCTAssertEqual(manager.state, .failed("Connection lost"))
        XCTAssertTrue(manager.hasResumeData)

        manager.retryDownload()
        XCTAssertEqual(transport.resumeDataHistory.last ?? nil, failData)

        let coordinator = BackgroundDownloadSessionCoordinator()
        var handlerCount = 0
        coordinator.handleEvents(for: "com.orbitoa.test.model-download") { handlerCount += 1 }
        XCTAssertEqual(coordinator.pendingHandlerCount, 1)
        XCTAssertEqual(handlerCount, 0)
        coordinator.finishEvents(for: "com.orbitoa.test.model-download")
        XCTAssertEqual(coordinator.pendingHandlerCount, 0)
        XCTAssertEqual(handlerCount, 1)
    }

    @MainActor
    func testMascotBrandingAuditAndInputBarElapsedDisplay() {
        let forbiddenTerms = ["gemma", "2b", "litert", "runtime"]
        let engineErrors: [GemmaPlannerEngineError] = [
            .modelFileMissing("path"), .modelFileCorrupted("path"), .emptyRequest,
            .runtimeUnavailable, .initializationFailed("init"), .inferenceFailed("infer")
        ]
        let downloadErrors: [ModelDownloadError] = [
            .insecureURL, .invalidHTTPStatus(500), .emptyDownloadedFile,
            .corruptedDownloadedFile, .storageUnavailable, .transferFailed("offline")
        ]
        let toolErrors: [GemmaTaskToolError] = [
            .noActiveTaskStore, .emptyTitle, .invalidTaskID("bad"),
            .taskNotFound("missing"), .emptySteps, .persistenceFailed("disk")
        ]

        var userFacingTexts = [GemmaPlannerPromptBuilder.systemPrompt]
        userFacingTexts.append(contentsOf: engineErrors.map(\.localizedDescription))
        userFacingTexts.append(contentsOf: downloadErrors.map(\.localizedDescription))
        userFacingTexts.append(contentsOf: toolErrors.map(\.localizedDescription))
        let ramWarning = GemmaDeviceCapabilities(
            physicalMemoryBytes: 4 * 1024 * 1024 * 1024, isSimulator: false
        ).ramWarningMessage
        XCTAssertNotNil(ramWarning)
        if let ramWarning { userFacingTexts.append(ramWarning) }

        for text in userFacingTexts {
            let lowered = text.lowercased()
            for term in forbiddenTerms {
                XCTAssertFalse(lowered.contains(term), "Found forbidden term '\(term)' in: \(text)")
            }
        }

        var draft = ""
        let binding = Binding<String>(get: { draft }, set: { draft = $0 })
        let bar = AICompanionInputBar(
            draftText: binding, isListeningVoice: false, isThinking: false, canSend: false,
            onToggleVoice: {}, onSend: {}, isRecordingAudioClip: true,
            audioCountdownSeconds: 535, audioElapsedSeconds: 65
        )
        _ = bar.body
        XCTAssertEqual(bar.audioElapsedSeconds, 65)
        XCTAssertEqual(GemmaAudioRecorder.formattedDuration(65), "1:05")
    }
}
