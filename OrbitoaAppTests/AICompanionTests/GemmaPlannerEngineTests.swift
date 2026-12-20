import Foundation
import SwiftData
import XCTest

@testable import OrbitoaApp

private enum MockRuntimeError: Error, LocalizedError {
    case visionGPUUnsupported
    case gpuBackendUnsupported
    case inferenceCrash

    var errorDescription: String? {
        switch self {
        case .visionGPUUnsupported: return "Metal vision backend unsupported (status -13)."
        case .gpuBackendUnsupported: return "GPU backend init failed (status -5)."
        case .inferenceCrash: return "Simulated inference error."
        }
    }
}

private actor MockGemmaInferenceRuntime: GemmaInferenceRuntime {
    private(set) var initializedConfigs: [GemmaRuntimeConfiguration] = []
    private(set) var initializedPrompts: [String] = []
    private(set) var sentPartsHistory: [[GemmaMessagePart]] = []
    private(set) var resetCount = 0
    private(set) var closeCount = 0

    var failWhenVisionGPU = false
    var failWhenGPUBackend = false
    var failAllInitializations = false
    var sendError: Error?
    var resetError: Error?
    var replyQueue: [String] = []
    var replyToReturn = "Listo, organicé tus tareas."
    var onSendHook: (@Sendable () async throws -> Void)?

    func configure(
        failWhenVisionGPU: Bool = false, failWhenGPUBackend: Bool = false,
        failAllInitializations: Bool = false, sendError: Error? = nil, resetError: Error? = nil,
        replyToReturn: String = "Listo, organicé tus tareas.", replyQueue: [String] = [],
        onSendHook: (@Sendable () async throws -> Void)? = nil
    ) {
        self.failWhenVisionGPU = failWhenVisionGPU
        self.failWhenGPUBackend = failWhenGPUBackend
        self.failAllInitializations = failAllInitializations
        self.sendError = sendError
        self.resetError = resetError
        self.replyToReturn = replyToReturn
        self.replyQueue = replyQueue
        self.onSendHook = onSendHook
    }

    func initialize(configuration: GemmaRuntimeConfiguration, systemPrompt: String) async throws {
        initializedConfigs.append(configuration)
        initializedPrompts.append(systemPrompt)
        if failAllInitializations { throw MockRuntimeError.visionGPUUnsupported }
        if failWhenGPUBackend && (configuration.backend == .gpu || configuration.visionBackend == .gpu) {
            throw MockRuntimeError.gpuBackendUnsupported
        }
        if failWhenVisionGPU && configuration.visionBackend == .gpu {
            throw MockRuntimeError.visionGPUUnsupported
        }
    }

    func send(parts: [GemmaMessagePart]) async throws -> String {
        sentPartsHistory.append(parts)
        if let onSendHook { try await onSendHook() }
        if let sendError { throw sendError }
        if !replyQueue.isEmpty { return replyQueue.removeFirst() }
        return replyToReturn
    }

    func resetConversation(systemPrompt: String) async throws {
        resetCount += 1
        initializedPrompts.append(systemPrompt)
        if let resetError { throw resetError }
    }

    func close() async { closeCount += 1 }
}

private enum GemmaEngineTestFactory {
    static func makeTempDirectory() throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("gemma-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    static func makeModelFile(
        in directory: URL?, named fileName: String = "gemma-4-E2B-it.litertlm",
        bytes: Data = Data([0x4C, 0x54, 0x52, 0x54])
    ) throws -> URL {
        let modelURL = try XCTUnwrap(directory).appendingPathComponent(fileName)
        try bytes.write(to: modelURL)
        return modelURL
    }

    static func makeEngine(
        runtime: (any GemmaInferenceRuntime)?, isSim: Bool = false, registry: GemmaTaskToolRegistry? = nil,
        minimumModelBytes: Int64 = 1, cacheDirectoryOverride: String? = nil
    ) -> GemmaPlannerEngine {
        let caps = GemmaDeviceCapabilities(physicalMemoryBytes: 8 * 1024 * 1024 * 1024, isSimulator: isSim)
        return GemmaPlannerEngine(
            runtime: runtime, capabilities: caps, taskToolRegistry: registry ?? GemmaTaskToolRegistry(),
            observeMemoryWarnings: false, minimumModelBytes: minimumModelBytes,
            cacheDirectoryOverride: cacheDirectoryOverride
        )
    }

    struct StoreHarness {
        let container: ModelContainer; let context: ModelContext; let store: SwiftDataGemmaTaskStore
    }

    @MainActor
    static func makeStore(suiteName: String) throws -> StoreHarness {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let store = SwiftDataGemmaTaskStore(
            modelContext: container.mainContext, sharedDefaults: OrbitoaSharedDefaults(suiteName: suiteName)
        )
        return StoreHarness(container: container, context: container.mainContext, store: store)
    }
}

final class GemmaPlannerConfigAndRequestTests: XCTestCase {
    func testRuntimeConfigurationAndDeviceCapabilities() throws {
        let tempCacheRoot = try GemmaEngineTestFactory.makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: tempCacheRoot) }

        let resolvedCache = GemmaRuntimeConfiguration.resolveEngineCacheDirectory(cachesDirectoryURL: tempCacheRoot)
        XCTAssertTrue(resolvedCache.hasSuffix(GemmaRuntimeConfiguration.engineCacheDirectoryName))
        XCTAssertTrue(FileManager.default.fileExists(atPath: resolvedCache))

        let customSimCache = tempCacheRoot.appendingPathComponent("custom-cache").path
        let simConfig = GemmaRuntimeConfiguration.resolve(
            modelPath: "/tmp/model.litertlm", isSimulator: true, cacheDir: customSimCache
        )
        XCTAssertEqual(simConfig.backend, .cpu)
        XCTAssertEqual(simConfig.visionBackend, .cpu)
        XCTAssertEqual(simConfig.audioBackend, .cpu)
        XCTAssertEqual(simConfig.maxNumTokens, GemmaRuntimeConfiguration.defaultMaxNumTokens)
        XCTAssertEqual(simConfig.cacheDir, customSimCache)
        XCTAssertFalse(simConfig.enableThinking)

        let clampedConfig = GemmaRuntimeConfiguration(
            modelPath: "/tmp/model.litertlm", backend: .gpu, visionBackend: .gpu, audioBackend: .cpu, maxNumTokens: 64
        )
        XCTAssertEqual(clampedConfig.maxNumTokens, 256)
        XCTAssertTrue(clampedConfig.cacheDir.contains(GemmaRuntimeConfiguration.engineCacheDirectoryName))

        let deviceConfig = GemmaRuntimeConfiguration.resolve(modelPath: "/tmp/model.litertlm", isSimulator: false)
        XCTAssertEqual(deviceConfig.backend, .gpu)
        XCTAssertEqual(deviceConfig.visionBackend, .gpu)
        XCTAssertEqual(deviceConfig.audioBackend, .cpu)

        let forcedCPU = GemmaRuntimeConfiguration.resolve(
            modelPath: "/tmp/model.litertlm",
            options: GemmaBackendSelectionOptions(isSimulator: false, forceCPUBackend: true, maxNumTokens: 1024)
        )
        XCTAssertEqual(forcedCPU.backend, .cpu)
        XCTAssertEqual(forcedCPU.visionBackend, .cpu)
        XCTAssertEqual(forcedCPU.audioBackend, .cpu)
        XCTAssertEqual(forcedCPU.maxNumTokens, 1024)

        let fourGB = GemmaDeviceCapabilities(physicalMemoryBytes: 4 * 1024 * 1024 * 1024, isSimulator: false)
        XCTAssertTrue(fourGB.isBelowRecommendedRAM)
        XCTAssertEqual(fourGB.physicalMemoryGB, 4.0, accuracy: 0.001)
        XCTAssertEqual(
            fourGB.ramWarningMessage, "This device has 4.0 GB of memory. Orbitoa works best with at least 6.0 GB."
        )
        let exactSixGB = GemmaDeviceCapabilities(
            physicalMemoryBytes: GemmaDeviceCapabilities.minimumRecommendedRAMBytes, isSimulator: false
        )
        XCTAssertFalse(exactSixGB.isBelowRecommendedRAM)
        XCTAssertNil(exactSixGB.ramWarningMessage)
        XCTAssertGreaterThan(GemmaDeviceCapabilities.current.physicalMemoryBytes, 0)
    }

    func testMultimodalRequestErrorCopyAndDiagnostics() {
        let imageA = Data([0x01, 0x02])
        let clipA = GemmaAudioClip(
            wavData: Data([0x52, 0x49, 0x46, 0x46, 0xAA]), durationSeconds: 1.0,
            sampleRate: 16_000, channelCount: 1, chunkIndex: 0, totalChunks: 1
        )
        let emptyClip = GemmaAudioClip(
            wavData: Data(), durationSeconds: 0, sampleRate: 16_000, channelCount: 1, chunkIndex: 0, totalChunks: 1
        )
        let fullRequest = GemmaMultimodalRequest(
            text: "  Organize my afternoon  ", images: [imageA, Data()], audioClips: [clipA, emptyClip]
        )
        XCTAssertEqual(
            fullRequest.orderedParts(), [.image(imageA), .audio(clipA.wavData), .text("Organize my afternoon")]
        )
        let mediaOnly = GemmaMultimodalRequest(text: "  \n ", images: [imageA], audioClips: [clipA])
        XCTAssertEqual(
            mediaOnly.orderedParts(), [.image(imageA), .audio(clipA.wavData), .text(mediaOnly.defaultMediaPrompt)]
        )
        XCTAssertTrue(GemmaMultimodalRequest(text: "  ", images: [Data()], audioClips: [emptyClip]).orderedParts().isEmpty)

        let errors: [GemmaPlannerEngineError] = [
            .modelFileMissing("/tmp/missing.bin"), .modelFileCorrupted("/tmp/bad.bin"),
            .emptyRequest, .runtimeUnavailable, .initializationFailed("status -13"),
            .inferenceTimeout("deadline exceeded"), .tokenLimitReached("max_tokens"),
            .emptyResponse("no output"), .metalBackendFailed("metal shader"),
            .memoryPressure("oom"), .thermalThrottle("thermal critical"),
            .sessionResetFailed("reset"), .inferenceFailed("status -5")
        ]
        let descriptions = errors.compactMap(\.errorDescription)
        XCTAssertEqual(descriptions.count, 13)
        XCTAssertEqual(Set(descriptions).count, 13)
        for text in descriptions {
            let lower = text.lowercased()
            XCTAssertFalse(text.isEmpty)
            XCTAssertFalse(lower.contains("gemma"))
            XCTAssertFalse(lower.contains("2b"))
            XCTAssertFalse(lower.contains("litert"))
            XCTAssertFalse(lower.contains("runtime"))
        }

        XCTAssertEqual(OrbitoaEngineDiagnostics.extractStatusCode(from: MockRuntimeError.visionGPUUnsupported), -13)
        XCTAssertEqual(OrbitoaEngineDiagnostics.extractStatusCode(from: NSError(domain: "OrbitoaTest", code: -42)), -42)
        XCTAssertEqual(
            OrbitoaEngineDiagnostics.extractStatusCode(from: MockRuntimeError.inferenceCrash),
            (MockRuntimeError.inferenceCrash as NSError).code
        )
        XCTAssertFalse(GemmaInferenceResponse(replyText: "ok").usedCPUBackendFallback)
    }
}

final class GemmaPlannerPreparationTests: XCTestCase {
    private var tempDirectory: URL?

    override func setUpWithError() throws {
        try super.setUpWithError()
        tempDirectory = try GemmaEngineTestFactory.makeTempDirectory()
    }

    override func tearDown() {
        if let tempDirectory { try? FileManager.default.removeItem(at: tempDirectory) }
        tempDirectory = nil
        super.tearDown()
    }

    func testPrepareValidatesFileSizeAndDeletesCorruptedFiles() async throws {
        XCTAssertEqual(GemmaModelFileValidator.defaultMinimumValidBytes, 100_000_000)
        let engine = GemmaEngineTestFactory.makeEngine(runtime: MockGemmaInferenceRuntime(), minimumModelBytes: 16)

        let remoteURL = try XCTUnwrap(URL(string: "https://example.com/model.litertlm"))
        do {
            try await engine.prepare(modelURL: remoteURL)
            XCTFail("Expected modelFileMissing for non-file URL")
        } catch let error as GemmaPlannerEngineError {
            XCTAssertEqual(error, .modelFileMissing(remoteURL.absoluteString))
        }

        let directoryURL = try XCTUnwrap(tempDirectory)
        do {
            try await engine.prepare(modelURL: directoryURL)
            XCTFail("Expected modelFileMissing for directory URL")
        } catch let error as GemmaPlannerEngineError {
            XCTAssertEqual(error, .modelFileMissing(directoryURL.path))
        }

        let truncatedURL = try GemmaEngineTestFactory.makeModelFile(
            in: tempDirectory, named: "truncated.litertlm", bytes: Data([0x4C, 0x54, 0x52, 0x54])
        )
        do {
            try await engine.prepare(modelURL: truncatedURL)
            XCTFail("Expected modelFileCorrupted for truncated file")
        } catch let error as GemmaPlannerEngineError {
            XCTAssertEqual(error, .modelFileCorrupted(truncatedURL.standardizedFileURL.resolvingSymlinksInPath().path))
        }
        XCTAssertFalse(FileManager.default.fileExists(atPath: truncatedURL.path))
    }

    func testPrepareFallbacksToCPUVisionAndFullCPUBackend() async throws {
        let runtime = MockGemmaInferenceRuntime()
        await runtime.configure(failWhenVisionGPU: true)
        let engine = GemmaEngineTestFactory.makeEngine(runtime: runtime)
        let modelURL = try GemmaEngineTestFactory.makeModelFile(in: tempDirectory)

        try await engine.prepare(modelURL: modelURL)
        let visionFallback = await engine.didFallbackToCPUVision
        let backendFallback = await engine.didFallbackToCPUBackend
        let configs = await runtime.initializedConfigs
        XCTAssertTrue(visionFallback)
        XCTAssertFalse(backendFallback)
        XCTAssertEqual(configs.map(\.visionBackend), [.gpu, .cpu])

        let cpuFallbackRuntime = MockGemmaInferenceRuntime()
        await cpuFallbackRuntime.configure(failWhenGPUBackend: true)
        let cpuFallbackEngine = GemmaEngineTestFactory.makeEngine(runtime: cpuFallbackRuntime)
        try await cpuFallbackEngine.prepare(modelURL: modelURL)
        let didUseCPUVision = await cpuFallbackEngine.didFallbackToCPUVision
        let didUseCPUBackend = await cpuFallbackEngine.didFallbackToCPUBackend
        let attempts = await cpuFallbackRuntime.initializedConfigs
        XCTAssertTrue(didUseCPUVision)
        XCTAssertTrue(didUseCPUBackend)
        XCTAssertEqual(attempts.map(\.backend), [.gpu, .gpu, .cpu])
        XCTAssertEqual(attempts.map(\.visionBackend), [.gpu, .cpu, .cpu])

        let secondURL = try GemmaEngineTestFactory.makeModelFile(in: tempDirectory, named: "gemma-4-E2B-alt.litertlm")
        await cpuFallbackRuntime.configure(failWhenGPUBackend: false)
        try await cpuFallbackEngine.prepare(modelURL: secondURL)
        let closesAfterSwitch = await cpuFallbackRuntime.closeCount
        let resetBackendFallback = await cpuFallbackEngine.didFallbackToCPUBackend
        XCTAssertEqual(closesAfterSwitch, 1)
        XCTAssertFalse(resetBackendFallback)

        try await cpuFallbackEngine.prepare(modelURL: secondURL)
        let countAfterRepeat = await cpuFallbackRuntime.initializedConfigs.count
        XCTAssertEqual(countAfterRepeat, 4)
    }

    func testPrepareFailurePathsOnDeviceAndSimulator() async throws {
        let modelURL = try GemmaEngineTestFactory.makeModelFile(in: tempDirectory)
        let failingRuntime = MockGemmaInferenceRuntime()
        await failingRuntime.configure(failAllInitializations: true)

        let simEngine = GemmaEngineTestFactory.makeEngine(runtime: failingRuntime, isSim: true)
        do {
            try await simEngine.prepare(modelURL: modelURL)
            XCTFail("Expected initializationFailed on simulator")
        } catch let error as GemmaPlannerEngineError {
            if case .initializationFailed = error { } else { XCTFail("Unexpected error: \(error)") }
        }
        let simAttempts = await failingRuntime.initializedConfigs
        XCTAssertEqual(simAttempts.map(\.visionBackend), [.cpu])

        let deviceEngine = GemmaEngineTestFactory.makeEngine(runtime: failingRuntime)
        do {
            try await deviceEngine.prepare(modelURL: modelURL)
            XCTFail("Expected initializationFailed on device when all candidates fail")
        } catch let error as GemmaPlannerEngineError {
            if case .initializationFailed = error { } else { XCTFail("Unexpected error: \(error)") }
        }
        let deviceLoaded = await deviceEngine.isSessionLoaded
        let deviceBackendFallback = await deviceEngine.didFallbackToCPUBackend
        let totalAttempts = await failingRuntime.initializedConfigs
        XCTAssertFalse(deviceLoaded)
        XCTAssertFalse(deviceBackendFallback)
        XCTAssertEqual(totalAttempts.map(\.backend), [.cpu, .gpu, .gpu, .cpu])
        XCTAssertEqual(totalAttempts.map(\.visionBackend), [.cpu, .gpu, .cpu, .cpu])
    }
}

final class GemmaPlannerEngineTests: XCTestCase {
    private var tempDirectory: URL?
    private var suiteName = ""

    override func setUpWithError() throws {
        try super.setUpWithError()
        tempDirectory = try GemmaEngineTestFactory.makeTempDirectory()
        suiteName = "group.com.orbitoa.gemmaengine.\(UUID().uuidString)"
    }

    override func tearDown() {
        if let tempDirectory { try? FileManager.default.removeItem(at: tempDirectory) }
        if !suiteName.isEmpty { UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName) }
        tempDirectory = nil
        suiteName = ""
        super.tearDown()
    }

    private func makeSampleClip(byte: UInt8 = 0x11, index: Int = 0, total: Int = 1) -> GemmaAudioClip {
        GemmaAudioClip(
            wavData: Data([0x52, 0x49, 0x46, 0x46, byte]), durationSeconds: 1.0,
            sampleRate: 16_000, channelCount: 1, chunkIndex: index, totalChunks: total
        )
    }

    @MainActor
    func testSendBindsTaskStoreAndPropagatesFallbackFlags() async throws {
        let harness = try GemmaEngineTestFactory.makeStore(suiteName: suiteName)
        let context = harness.context; let store = harness.store
        let registry = GemmaTaskToolRegistry()
        let runtime = MockGemmaInferenceRuntime()
        await runtime.configure(
            failWhenGPUBackend: true, replyToReturn: "He creado la tarea.",
            onSendHook: {
                let activeStore = try await registry.requireHandler()
                _ = try await activeStore.createTask(GemmaCreateTaskInput(title: "Tool created task"))
            }
        )
        let engine = GemmaEngineTestFactory.makeEngine(runtime: runtime, registry: registry)
        let modelURL = try GemmaEngineTestFactory.makeModelFile(in: tempDirectory)

        do {
            _ = try await engine.send(GemmaMultimodalRequest(), modelURL: modelURL, taskStore: store)
            XCTFail("Expected emptyRequest")
        } catch let error as GemmaPlannerEngineError { XCTAssertEqual(error, .emptyRequest) }

        let image = Data([0xAA, 0xBB])
        let clip = makeSampleClip()
        let response = try await engine.send(
            GemmaMultimodalRequest(text: "Schedule this", images: [image], audioClips: [clip]),
            modelURL: modelURL, taskStore: store
        )
        XCTAssertEqual(response.replyText, "He creado la tarea.")
        XCTAssertTrue(response.usedCPUFallbackForVision)
        XCTAssertTrue(response.usedCPUBackendFallback)
        XCTAssertFalse(response.wasInterruptedByMemoryWarning)
        let sentHistory = await runtime.sentPartsHistory
        XCTAssertEqual(sentHistory, [[.image(image), .audio(clip.wavData), .text("Schedule this")]])
        let handlerAfterTurn = await registry.currentHandler()
        XCTAssertNil(handlerAfterTurn)
        let persistedTasks = try context.fetch(FetchDescriptor<OrbitoaTask>())
        XCTAssertEqual(persistedTasks.map(\.title), ["Tool created task"])

        await runtime.configure(sendError: GemmaPlannerEngineError.runtimeUnavailable)
        do {
            _ = try await engine.send(GemmaMultimodalRequest(text: "Fail"), modelURL: modelURL, taskStore: store)
            XCTFail("Expected direct engine error passthrough")
        } catch let error as GemmaPlannerEngineError { XCTAssertEqual(error, .runtimeUnavailable) }
        let handlerAfterError = await registry.currentHandler()
        XCTAssertNil(handlerAfterError)
    }

    @MainActor
    func testSendProcessesMultiChunkAudioSequentiallyWithBoundedContext() async throws {
        let harness = try GemmaEngineTestFactory.makeStore(suiteName: suiteName)
        let store = harness.store
        let registry = GemmaTaskToolRegistry()
        let runtime = MockGemmaInferenceRuntime()
        await runtime.configure(replyQueue: ["Buy groceries at 5 PM.", "Call dentist at 9 AM.", "All organized!"])
        let engine = GemmaEngineTestFactory.makeEngine(runtime: runtime, registry: registry)
        let modelURL = try GemmaEngineTestFactory.makeModelFile(in: tempDirectory)

        let image = Data([0xCC, 0xDD])
        let clip1 = makeSampleClip(byte: 0x01, index: 0, total: 3)
        let clip2 = makeSampleClip(byte: 0x02, index: 1, total: 3)
        let clip3 = makeSampleClip(byte: 0x03, index: 2, total: 3)
        let response = try await engine.send(
            GemmaMultimodalRequest(text: "Plan tomorrow", images: [image], audioClips: [clip1, clip2, clip3]),
            modelURL: modelURL, taskStore: store
        )

        XCTAssertEqual(response.replyText, "All organized!")
        let resets = await runtime.resetCount
        XCTAssertEqual(resets, 2)
        let history = await runtime.sentPartsHistory
        XCTAssertEqual(history.count, 3)
        let suffix = "list EVERY task, deliverable, subtask, milestone, "
            + "and timing detail mentioned as concise bullet points without omitting items."
        XCTAssertEqual(history[0], [.audio(clip1.wavData), .text("Audio part 1 of 3: \(suffix)")])
        XCTAssertEqual(history[1], [.audio(clip2.wavData), .text("Audio part 2 of 3: \(suffix)")])
        XCTAssertEqual(history[2].count, 3)
        XCTAssertEqual(history[2][0], .image(image))
        XCTAssertEqual(history[2][1], .audio(clip3.wavData))
        if case .text(let finalPrompt) = history[2][2] {
            XCTAssertTrue(finalPrompt.contains("Buy groceries at 5 PM."))
            XCTAssertTrue(finalPrompt.contains("Call dentist at 9 AM."))
            XCTAssertTrue(finalPrompt.contains("Plan tomorrow"))
        } else { XCTFail("Expected text part at end of final chunk") }
        let handlerAfter = await registry.currentHandler()
        XCTAssertNil(handlerAfter)
    }

    @MainActor
    func testMemoryWarningAndResetFailureReleaseSession() async throws {
        let harness = try GemmaEngineTestFactory.makeStore(suiteName: suiteName)
        let store = harness.store
        let runtime = MockGemmaInferenceRuntime()
        let engine = GemmaEngineTestFactory.makeEngine(runtime: runtime)
        let modelURL = try GemmaEngineTestFactory.makeModelFile(in: tempDirectory)

        do {
            try await engine.resetConversation()
            XCTFail("Expected runtimeUnavailable before prepare")
        } catch let error as GemmaPlannerEngineError { XCTAssertEqual(error, .runtimeUnavailable) }

        _ = try await engine.send(GemmaMultimodalRequest(text: "First"), modelURL: modelURL, taskStore: store)
        try await engine.resetConversation()
        let resets = await runtime.resetCount
        XCTAssertEqual(resets, 1)

        await engine.handleMemoryWarning()
        let warningCount = await engine.memoryWarningCount
        let loadedAfterWarning = await engine.isSessionLoaded
        XCTAssertEqual(warningCount, 1)
        XCTAssertFalse(loadedAfterWarning)

        await runtime.configure(replyToReturn: "Interrupted", onSendHook: { await engine.handleMemoryWarning() })
        let interrupted = try await engine.send(GemmaMultimodalRequest(text: "Hi"), modelURL: modelURL, taskStore: store)
        XCTAssertTrue(interrupted.wasInterruptedByMemoryWarning)

        await runtime.configure(resetError: MockRuntimeError.inferenceCrash, replyToReturn: "Recovered", onSendHook: nil)
        _ = try await engine.send(GemmaMultimodalRequest(text: "Again"), modelURL: modelURL, taskStore: store)
        do {
            try await engine.resetConversation()
            XCTFail("Expected sessionResetFailed from reset")
        } catch let error as GemmaPlannerEngineError {
            if case .sessionResetFailed = error { } else { XCTFail("Unexpected error: \(error)") }
        }
        let loadedAfterResetCrash = await engine.isSessionLoaded
        XCTAssertFalse(loadedAfterResetCrash)
    }
}
