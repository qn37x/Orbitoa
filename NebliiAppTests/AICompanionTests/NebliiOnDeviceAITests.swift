import Foundation
import SwiftData
import SwiftUI
import XCTest

@testable import NebliiApp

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

private actor OnDeviceAITestRuntime: NebliiInferenceRuntime {
    private(set) var initializedConfigs: [NebliiRuntimeConfiguration] = []
    var failWhenGPU = false
    var replyText = "Neblii organized your day."
    var sendError: Error?
    var onSend: (@Sendable () async throws -> Void)?

    func configure(
        failWhenGPU: Bool = false, replyText: String = "Neblii organized your day.",
        sendError: Error? = nil, onSend: (@Sendable () async throws -> Void)? = nil
    ) {
        self.failWhenGPU = failWhenGPU
        self.replyText = replyText
        self.sendError = sendError
        self.onSend = onSend
    }

    func initialize(configuration: NebliiRuntimeConfiguration, systemPrompt: String) async throws {
        initializedConfigs.append(configuration)
        if failWhenGPU && (configuration.backend == .gpu || configuration.visionBackend == .gpu) {
            throw NSError(domain: "NebliiRuntime", code: -5, userInfo: [NSLocalizedDescriptionKey: "GPU init failed (status -5)"])
        }
    }

    func send(parts: [NebliiMessagePart]) async throws -> String {
        if let onSend { try await onSend() }
        if let sendError { throw sendError }
        return replyText
    }

    func resetConversation(systemPrompt: String) async throws {}
    func close() async {}
}

final class NebliiOnDeviceAITests: XCTestCase {
    private var tempDirectories: [URL] = []

    override func tearDown() {
        tempDirectories.forEach { try? FileManager.default.removeItem(at: $0) }
        tempDirectories = []
        super.tearDown()
    }

    private func makeTempDirectory() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("neblii-ondevice-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        tempDirectories.append(dir)
        return dir
    }

    @MainActor
    func testTruncatedModelValidationAndServiceReset() async throws {
        let truncatedURL = try makeTempDirectory().appendingPathComponent("truncated.safetensors")
        try Data([0x01, 0x02, 0x03, 0x04]).write(to: truncatedURL)
        XCTAssertThrowsError(
            try NebliiModelFileValidator.validatedCanonicalPath(for: truncatedURL, minimumBytes: 1024)
        ) { error in
            guard case NebliiPlannerEngineError.modelFileCorrupted = error else {
                return XCTFail("Expected modelFileCorrupted, got \(error)")
            }
        }
        XCTAssertFalse(FileManager.default.fileExists(atPath: truncatedURL.path))
        XCTAssertTrue(NebliiCompanionService().downloadManager === NebliiModelDownloadManager.shared)

        let modelDir = try makeTempDirectory()
        let modelURL = try ModelStorageLocator.modelFileURL(tier: .compact2B, baseDirectory: modelDir)
        try Data([0x4E, 0x42, 0x4C, 0x49]).write(to: modelURL)
        let manager = NebliiModelDownloadManager(
            tier: .compact2B, baseDirectory: modelDir, transport: OnDeviceAITestTransport(), minimumValidModelBytes: 1
        )
        let caps = NebliiDeviceCapabilities(physicalMemoryBytes: 8 * 1024 * 1024 * 1024, isSimulator: false)
        let engine = NebliiPlannerEngine(
            runtime: OnDeviceAITestRuntime(), capabilities: caps,
            taskToolRegistry: NebliiTaskToolRegistry(), observeMemoryWarnings: false, minimumModelBytes: 1024
        )
        let service = NebliiCompanionService(downloadManager: manager, engine: engine, deviceCapabilities: caps)
        let container = try NebliiModelContainerFactory.makeContainer(inMemory: true)
        let defaults = NebliiSharedDefaults(suiteName: "group.neblii.test.\(UUID().uuidString)")

        do {
            _ = try await service.sendTurn(text: "Plan", modelContext: container.mainContext, sharedDefaults: defaults)
            XCTFail("Expected modelFileCorrupted")
        } catch let error as NebliiPlannerEngineError {
            guard case .modelFileCorrupted = error else { return XCTFail("Unexpected error: \(error)") }
        }
        XCTAssertFalse(FileManager.default.fileExists(atPath: modelURL.path))
        XCTAssertEqual(manager.state, .notDownloaded)

        try Data([0x4E, 0x42, 0x4C, 0x49]).write(to: modelURL)
        manager.refreshState()
        XCTAssertTrue(manager.state.isReady)
        try FileManager.default.removeItem(at: modelURL)
        do {
            _ = try await service.sendTurn(text: "Plan", modelContext: container.mainContext, sharedDefaults: defaults)
            XCTFail("Expected modelFileMissing")
        } catch let error as NebliiPlannerEngineError {
            guard case .modelFileMissing = error else { return XCTFail("Unexpected error: \(error)") }
        }
        XCTAssertEqual(manager.state, .notDownloaded)
    }

    func testEngineCacheDirectoryAndTokenBudget() throws {
        let customCachePath = NebliiRuntimeConfiguration.resolveEngineCacheDirectory(
            cachesDirectoryURL: try makeTempDirectory()
        )
        XCTAssertTrue(customCachePath.hasSuffix("/\(NebliiRuntimeConfiguration.engineCacheDirectoryName)"))
        XCTAssertTrue(FileManager.default.fileExists(atPath: customCachePath))
        XCTAssertFalse(customCachePath.contains("group.com.neblii.shared"))

        let defaultCachePath = NebliiRuntimeConfiguration.resolveEngineCacheDirectory()
        XCTAssertTrue(defaultCachePath.hasSuffix("/NebliiEngineCache"))
        XCTAssertTrue(FileManager.default.fileExists(atPath: defaultCachePath))

        let resolved = NebliiRuntimeConfiguration.resolve(modelPath: "/tmp/model.safetensors", isSimulator: false)
        XCTAssertEqual(resolved.cacheDir, defaultCachePath)
        XCTAssertTrue((1024...2048).contains(NebliiRuntimeConfiguration.defaultMaxNumTokens))
    }

    @MainActor
    func testBackgroundURLSessionConfigResumeDataAndCoordinator() async throws {
        let config = URLSessionModelDownloadTransport.makeBackgroundConfiguration(bundleIdentifier: "com.neblii.test")
        XCTAssertEqual(config.identifier, "com.neblii.test.model-download")
        XCTAssertFalse(config.isDiscretionary)
        XCTAssertTrue(config.sessionSendsLaunchEvents)

        let transport = OnDeviceAITestTransport()
        let pauseData = Data("pause-resume".utf8)
        let failData = Data("failure-resume".utf8)
        transport.setPauseData(pauseData)

        let manager = NebliiModelDownloadManager(
            tier: .compact2B, baseDirectory: try makeTempDirectory(), transport: transport, minimumValidModelBytes: 1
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
    }

    @MainActor
    func testMascotBrandingAuditExcludesInternalModelTerms() {
        let forbiddenTerms = ["qwen", "mlx", "2b", "4b", "runtime"]
        let engineErrors: [NebliiPlannerEngineError] = [
            .modelFileMissing("path"), .modelFileCorrupted("path"), .emptyRequest,
            .runtimeUnavailable, .initializationFailed("init"), .inferenceTimeout("timeout"),
            .tokenLimitReached("tokens"), .emptyResponse("empty"), .metalBackendFailed("metal"),
            .memoryPressure("oom"), .thermalThrottle("hot"), .sessionResetFailed("reset"),
            .inferenceFailed("infer")
        ]
        let downloadErrors: [ModelDownloadError] = [
            .insecureURL, .invalidHTTPStatus(500), .emptyDownloadedFile,
            .corruptedDownloadedFile, .storageUnavailable, .transferFailed("offline")
        ]
        let toolErrors: [NebliiTaskToolError] = [
            .noActiveTaskStore, .emptyTitle, .invalidTaskID("bad"),
            .taskNotFound("missing"), .emptySteps, .persistenceFailed("disk")
        ]

        var userFacingTexts = [
            NebliiPlannerPromptBuilder.systemPrompt,
            NebliiModelTier.compact2B.userFacingModeLabel,
            NebliiModelTier.pro4B.userFacingModeLabel
        ]
        userFacingTexts.append(contentsOf: engineErrors.map(\.localizedDescription))
        userFacingTexts.append(contentsOf: downloadErrors.map(\.localizedDescription))
        userFacingTexts.append(contentsOf: toolErrors.map(\.localizedDescription))
        let ramWarning = NebliiDeviceCapabilities(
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
    }
}

final class NebliiOnDeviceAIRecoveryTests: XCTestCase {
    private var tempDirectories: [URL] = []

    override func tearDown() {
        tempDirectories.forEach { try? FileManager.default.removeItem(at: $0) }
        tempDirectories = []
        super.tearDown()
    }

    private func makeTempDirectory() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("neblii-recovery-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        tempDirectories.append(dir)
        return dir
    }

    func testConciseNebliiSystemPromptAndZeroEngineBranding() {
        let prompt = NebliiPlannerPromptBuilder.systemPrompt
        let lowered = prompt.lowercased()
        XCTAssertTrue(lowered.contains("neblii"))
        XCTAssertTrue(lowered.contains("1 a 3 frases"))
        XCTAssertTrue(lowered.contains("create_task"))
        XCTAssertTrue(lowered.contains("list_today_tasks"))
        XCTAssertTrue(lowered.contains("add_subtasks_to_task"))
        XCTAssertTrue(lowered.contains("create_action_plan"))
        for forbidden in ["qwen", "mlx", "2b", "4b"] {
            XCTAssertFalse(lowered.contains(forbidden))
        }
    }

    func testEngineFallbackAndRuntimeConfigurationHardening() async throws {
        let tempDir = try makeTempDirectory()
        let wrongExtURL = tempDir.appendingPathComponent("not-a-model.txt")
        try Data(repeating: 0x41, count: 64).write(to: wrongExtURL)
        XCTAssertThrowsError(
            try NebliiModelFileValidator.validatedCanonicalPath(for: wrongExtURL, minimumBytes: 16)
        ) { error in
            guard case NebliiPlannerEngineError.modelFileCorrupted = error else {
                return XCTFail("Expected modelFileCorrupted for invalid extension, got \(error)")
            }
        }
        XCTAssertFalse(FileManager.default.fileExists(atPath: wrongExtURL.path))

        let htmlURL = tempDir.appendingPathComponent("error-page.safetensors")
        try Data("<!DOCTYPE html><html><body>401 Unauthorized</body></html>".utf8).write(to: htmlURL)
        XCTAssertThrowsError(
            try NebliiModelFileValidator.validatedCanonicalPath(for: htmlURL, minimumBytes: 16)
        ) { error in
            guard case NebliiPlannerEngineError.modelFileCorrupted = error else {
                return XCTFail("Expected modelFileCorrupted for HTML payload, got \(error)")
            }
        }
        XCTAssertFalse(FileManager.default.fileExists(atPath: htmlURL.path))

        let validModelURL = tempDir.appendingPathComponent("neblii-standard-vlm.safetensors")
        try Data([0x4E, 0x42, 0x4C, 0x49, 0x01, 0x02, 0x03, 0x04]).write(to: validModelURL)
        let runtime = OnDeviceAITestRuntime()
        await runtime.configure(failWhenGPU: true)
        let caps = NebliiDeviceCapabilities(physicalMemoryBytes: 8 * 1024 * 1024 * 1024, isSimulator: false)
        let engine = NebliiPlannerEngine(
            runtime: runtime, capabilities: caps, taskToolRegistry: NebliiTaskToolRegistry(),
            observeMemoryWarnings: false, minimumModelBytes: 4
        )
        try await engine.prepare(modelURL: validModelURL)
        let usedCPUBackend = await engine.didFallbackToCPUBackend
        let usedCPUVision = await engine.didFallbackToCPUVision
        let attempts = await runtime.initializedConfigs
        XCTAssertTrue(usedCPUBackend)
        XCTAssertTrue(usedCPUVision)
        XCTAssertEqual(attempts.map(\.backend), [.gpu, .gpu, .cpu])
    }

    @MainActor
    func testTaskCreationRecoversFromEmptyDegradedAndPostToolErrors() async throws {
        let modelDir = try makeTempDirectory()
        let modelURL = try ModelStorageLocator.modelFileURL(tier: .compact2B, baseDirectory: modelDir)
        try Data([0x4E, 0x42, 0x4C, 0x49, 0x01, 0x02, 0x03, 0x04]).write(to: modelURL)
        let manager = NebliiModelDownloadManager(
            tier: .compact2B, baseDirectory: modelDir, transport: OnDeviceAITestTransport(), minimumValidModelBytes: 4
        )
        let runtime = OnDeviceAITestRuntime()
        let registry = NebliiTaskToolRegistry()
        let caps = NebliiDeviceCapabilities(physicalMemoryBytes: 8 * 1024 * 1024 * 1024, isSimulator: false)
        let engine = NebliiPlannerEngine(
            runtime: runtime, capabilities: caps, taskToolRegistry: registry,
            observeMemoryWarnings: false, minimumModelBytes: 4
        )
        let service = NebliiCompanionService(downloadManager: manager, engine: engine, deviceCapabilities: caps)
        let container = try NebliiModelContainerFactory.makeContainer(inMemory: true)
        let defaults = NebliiSharedDefaults(suiteName: "group.neblii.recovery.\(UUID().uuidString)")
        let viewModel = AICompanionViewModel(sharedDefaults: defaults, companionService: service)

        await runtime.configure(replyText: "   \n ", sendError: nil, onSend: {
            _ = try await NebliiToolExecutor.executeCreateTask(title: "Morning stretch", emoji: "🧘", registry: registry)
        })
        viewModel.draftText = "Add morning stretch"
        await viewModel.submitMultimodalTurn(existingTasks: [], in: container.mainContext)
        XCTAssertNil(viewModel.voiceErrorMessage)
        XCTAssertEqual(viewModel.orbMood, .happy)
        XCTAssertEqual(viewModel.statusMessage, "Added \"Morning stretch\"")
        XCTAssertTrue(viewModel.messages.last?.text.contains("Morning stretch") == true)

        let postToolError = NSError(domain: "NebliiRuntime", code: -13, userInfo: [NSLocalizedDescriptionKey: "Post-tool error"])
        await runtime.configure(replyText: "", sendError: postToolError, onSend: {
            _ = try await NebliiToolExecutor.executeCreateTask(title: "Prepare slides", emoji: "📊", registry: registry)
        })
        viewModel.draftText = "Prepare slides"
        await viewModel.submitMultimodalTurn(existingTasks: [], in: container.mainContext)
        XCTAssertNil(viewModel.voiceErrorMessage)
        XCTAssertEqual(viewModel.orbMood, .happy)
        XCTAssertEqual(viewModel.statusMessage, "Added \"Prepare slides\"")
        let saved = try container.mainContext.fetch(FetchDescriptor<NebliiTask>())
        XCTAssertEqual(saved.count, 2)
    }
}
