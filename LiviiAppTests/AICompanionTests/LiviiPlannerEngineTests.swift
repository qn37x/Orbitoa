import Foundation
import SwiftData
import XCTest

@testable import LiviiApp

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

private actor MockLiviiInferenceRuntime: LiviiInferenceRuntime {
    private(set) var initializedConfigs: [LiviiRuntimeConfiguration] = []
    private(set) var initializedPrompts: [String] = []
    private(set) var sentPartsHistory: [[LiviiMessagePart]] = []
    private(set) var resetCount = 0
    private(set) var closeCount = 0

    var failWhenVisionGPU = false
    var failWhenGPUBackend = false
    var failAllInitializations = false
    var sendError: Error?
    var resetError: Error?
    var replyQueue: [String] = []
    var replyToReturn = "Done, I organized your tasks."
    var onSendHook: (@Sendable () async throws -> Void)?

    func configure(
        failWhenVisionGPU: Bool = false, failWhenGPUBackend: Bool = false,
        failAllInitializations: Bool = false, sendError: Error? = nil, resetError: Error? = nil,
        replyToReturn: String = "Done, I organized your tasks.", replyQueue: [String] = [],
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

    func initialize(configuration: LiviiRuntimeConfiguration, systemPrompt: String) async throws {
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

    func send(parts: [LiviiMessagePart]) async throws -> String {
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

private enum LiviiEngineTestFactory {
    static func makeTempDirectory() throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("livii-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    static func makeModelFile(
        in directory: URL?, named fileName: String = "livii-standard-vlm.safetensors",
        bytes: Data = Data([0x4E, 0x42, 0x4C, 0x49])
    ) throws -> URL {
        let modelURL = try XCTUnwrap(directory).appendingPathComponent(fileName)
        try bytes.write(to: modelURL)
        return modelURL
    }

    static func makeEngine(
        runtime: (any LiviiInferenceRuntime)?, isSim: Bool = false, registry: LiviiTaskToolRegistry? = nil,
        minimumModelBytes: Int64 = 1, cacheDirectoryOverride: String? = nil
    ) -> LiviiPlannerEngine {
        let caps = LiviiDeviceCapabilities(physicalMemoryBytes: 8 * 1024 * 1024 * 1024, isSimulator: isSim)
        return LiviiPlannerEngine(
            runtime: runtime, capabilities: caps, taskToolRegistry: registry ?? LiviiTaskToolRegistry(),
            observeMemoryWarnings: false, minimumModelBytes: minimumModelBytes,
            cacheDirectoryOverride: cacheDirectoryOverride
        )
    }

    struct StoreHarness {
        let container: ModelContainer
        let context: ModelContext
        let store: SwiftDataLiviiTaskStore
    }

    @MainActor
    static func makeStore(suiteName: String) throws -> StoreHarness {
        let container = try LiviiModelContainerFactory.makeContainer(inMemory: true)
        let store = SwiftDataLiviiTaskStore(
            modelContext: container.mainContext, sharedDefaults: LiviiSharedDefaults(suiteName: suiteName)
        )
        return StoreHarness(container: container, context: container.mainContext, store: store)
    }
}

final class LiviiPlannerConfigAndRequestTests: XCTestCase {
    func testRuntimeConfigurationAndDeviceCapabilities() throws {
        let tempCacheRoot = try LiviiEngineTestFactory.makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: tempCacheRoot) }

        let resolvedCache = LiviiRuntimeConfiguration.resolveEngineCacheDirectory(cachesDirectoryURL: tempCacheRoot)
        XCTAssertTrue(resolvedCache.hasSuffix(LiviiRuntimeConfiguration.engineCacheDirectoryName))
        XCTAssertTrue(FileManager.default.fileExists(atPath: resolvedCache))

        let customSimCache = tempCacheRoot.appendingPathComponent("custom-cache").path
        let simConfig = LiviiRuntimeConfiguration.resolve(
            modelPath: "/tmp/model.safetensors", isSimulator: true, cacheDir: customSimCache
        )
        XCTAssertEqual(simConfig.backend, .cpu)
        XCTAssertEqual(simConfig.visionBackend, .cpu)
        XCTAssertEqual(simConfig.maxNumTokens, LiviiRuntimeConfiguration.defaultMaxNumTokens)
        XCTAssertEqual(simConfig.cacheDir, customSimCache)
        XCTAssertFalse(simConfig.enableThinking)

        let clampedConfig = LiviiRuntimeConfiguration(
            modelPath: "/tmp/model.safetensors", backend: .gpu, visionBackend: .gpu, maxNumTokens: 64
        )
        XCTAssertEqual(clampedConfig.maxNumTokens, 256)
        XCTAssertTrue(clampedConfig.cacheDir.contains(LiviiRuntimeConfiguration.engineCacheDirectoryName))

        let deviceConfig = LiviiRuntimeConfiguration.resolve(modelPath: "/tmp/model.safetensors", isSimulator: false)
        XCTAssertEqual(deviceConfig.backend, .gpu)
        XCTAssertEqual(deviceConfig.visionBackend, .gpu)

        let forcedCPU = LiviiRuntimeConfiguration.resolve(
            modelPath: "/tmp/model.safetensors",
            options: LiviiBackendSelectionOptions(isSimulator: false, forceCPUBackend: true, maxNumTokens: 1024)
        )
        XCTAssertEqual(forcedCPU.backend, .cpu)
        XCTAssertEqual(forcedCPU.visionBackend, .cpu)
        XCTAssertEqual(forcedCPU.maxNumTokens, 1024)

        let fourGB = LiviiDeviceCapabilities(physicalMemoryBytes: 4 * 1024 * 1024 * 1024, isSimulator: false)
        XCTAssertTrue(fourGB.isBelowRecommendedRAM)
        XCTAssertEqual(fourGB.physicalMemoryGB, 4.0, accuracy: 0.001)
        XCTAssertEqual(
            fourGB.ramWarningMessage, "This device has 4.0 GB of memory. Livii works best with at least 6.0 GB."
        )
        let exactSixGB = LiviiDeviceCapabilities(
            physicalMemoryBytes: LiviiDeviceCapabilities.minimumRecommendedRAMBytes, isSimulator: false
        )
        XCTAssertFalse(exactSixGB.isBelowRecommendedRAM)
        XCTAssertNil(exactSixGB.ramWarningMessage)
        XCTAssertGreaterThan(LiviiDeviceCapabilities.current.physicalMemoryBytes, 0)
    }

    func testMultimodalRequestErrorCopyAndDiagnostics() {
        let imageA = Data([0x01, 0x02])
        let fullRequest = LiviiMultimodalRequest(
            text: "  Organize my afternoon  ", images: [imageA, Data()]
        )
        XCTAssertEqual(fullRequest.orderedParts(), [.image(imageA), .text("Organize my afternoon")])

        let mediaOnly = LiviiMultimodalRequest(text: "  \n ", images: [imageA])
        XCTAssertEqual(mediaOnly.orderedParts(), [.image(imageA), .text(mediaOnly.defaultMediaPrompt)])
        XCTAssertTrue(LiviiMultimodalRequest(text: "  ", images: [Data()]).orderedParts().isEmpty)

        let errors: [LiviiPlannerEngineError] = [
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
            for forbidden in ["qwen", "mlx", "2b", "4b", "runtime"] {
                XCTAssertFalse(lower.contains(forbidden))
            }
        }

        XCTAssertEqual(LiviiEngineDiagnostics.extractStatusCode(from: MockRuntimeError.visionGPUUnsupported), -13)
        XCTAssertEqual(LiviiEngineDiagnostics.extractStatusCode(from: NSError(domain: "LiviiTest", code: -42)), -42)
        XCTAssertFalse(LiviiInferenceResponse(replyText: "ok").usedCPUBackendFallback)
    }
}

final class LiviiPlannerPreparationTests: XCTestCase {
    private var tempDirectory: URL?

    override func setUpWithError() throws {
        try super.setUpWithError()
        tempDirectory = try LiviiEngineTestFactory.makeTempDirectory()
    }

    override func tearDown() {
        if let tempDirectory { try? FileManager.default.removeItem(at: tempDirectory) }
        tempDirectory = nil
        super.tearDown()
    }

    func testPrepareValidatesFileSizeAndDeletesCorruptedFiles() async throws {
        XCTAssertEqual(LiviiModelFileValidator.defaultMinimumValidBytes, 100_000_000)
        let engine = LiviiEngineTestFactory.makeEngine(runtime: MockLiviiInferenceRuntime(), minimumModelBytes: 16)

        let remoteURL = try XCTUnwrap(URL(string: "https://example.com/model.safetensors"))
        do {
            try await engine.prepare(modelURL: remoteURL)
            XCTFail("Expected modelFileMissing for non-file URL")
        } catch let error as LiviiPlannerEngineError {
            XCTAssertEqual(error, .modelFileMissing(remoteURL.absoluteString))
        }

        let directoryURL = try XCTUnwrap(tempDirectory)
        do {
            try await engine.prepare(modelURL: directoryURL)
            XCTFail("Expected modelFileCorrupted for empty directory URL")
        } catch let error as LiviiPlannerEngineError {
            XCTAssertEqual(error, .modelFileCorrupted(directoryURL.standardizedFileURL.resolvingSymlinksInPath().path))
        }

        let truncatedURL = try LiviiEngineTestFactory.makeModelFile(
            in: tempDirectory, named: "truncated.safetensors", bytes: Data([0x4E, 0x42, 0x4C, 0x49])
        )
        do {
            try await engine.prepare(modelURL: truncatedURL)
            XCTFail("Expected modelFileCorrupted for truncated file")
        } catch let error as LiviiPlannerEngineError {
            XCTAssertEqual(error, .modelFileCorrupted(truncatedURL.standardizedFileURL.resolvingSymlinksInPath().path))
        }
        XCTAssertFalse(FileManager.default.fileExists(atPath: truncatedURL.path))
    }

    func testPrepareFallbacksToCPUVisionAndFullCPUBackend() async throws {
        let runtime = MockLiviiInferenceRuntime()
        await runtime.configure(failWhenVisionGPU: true)
        let engine = LiviiEngineTestFactory.makeEngine(runtime: runtime)
        let modelURL = try LiviiEngineTestFactory.makeModelFile(in: tempDirectory)

        try await engine.prepare(modelURL: modelURL)
        let visionFallback = await engine.didFallbackToCPUVision
        let backendFallback = await engine.didFallbackToCPUBackend
        let configs = await runtime.initializedConfigs
        XCTAssertTrue(visionFallback)
        XCTAssertFalse(backendFallback)
        XCTAssertEqual(configs.map(\.visionBackend), [.gpu, .cpu])

        let cpuFallbackRuntime = MockLiviiInferenceRuntime()
        await cpuFallbackRuntime.configure(failWhenGPUBackend: true)
        let cpuFallbackEngine = LiviiEngineTestFactory.makeEngine(runtime: cpuFallbackRuntime)
        try await cpuFallbackEngine.prepare(modelURL: modelURL)
        let didUseCPUVision = await cpuFallbackEngine.didFallbackToCPUVision
        let didUseCPUBackend = await cpuFallbackEngine.didFallbackToCPUBackend
        let attempts = await cpuFallbackRuntime.initializedConfigs
        XCTAssertTrue(didUseCPUVision)
        XCTAssertTrue(didUseCPUBackend)
        XCTAssertEqual(attempts.map(\.backend), [.gpu, .gpu, .cpu])
        XCTAssertEqual(attempts.map(\.visionBackend), [.gpu, .cpu, .cpu])

        let secondURL = try LiviiEngineTestFactory.makeModelFile(
            in: tempDirectory, named: "livii-advanced-vlm.safetensors"
        )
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
        let modelURL = try LiviiEngineTestFactory.makeModelFile(in: tempDirectory)
        let failingRuntime = MockLiviiInferenceRuntime()
        await failingRuntime.configure(failAllInitializations: true)

        let simEngine = LiviiEngineTestFactory.makeEngine(runtime: failingRuntime, isSim: true)
        do {
            try await simEngine.prepare(modelURL: modelURL)
            XCTFail("Expected initializationFailed on simulator")
        } catch let error as LiviiPlannerEngineError {
            if case .initializationFailed = error { } else { XCTFail("Unexpected error: \(error)") }
        }
        let simAttempts = await failingRuntime.initializedConfigs
        XCTAssertEqual(simAttempts.map(\.visionBackend), [.cpu])

        let deviceEngine = LiviiEngineTestFactory.makeEngine(runtime: failingRuntime)
        do {
            try await deviceEngine.prepare(modelURL: modelURL)
            XCTFail("Expected initializationFailed on device when all candidates fail")
        } catch let error as LiviiPlannerEngineError {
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

final class LiviiPlannerEngineTests: XCTestCase {
    private var tempDirectory: URL?
    private var suiteName = ""

    override func setUpWithError() throws {
        try super.setUpWithError()
        tempDirectory = try LiviiEngineTestFactory.makeTempDirectory()
        suiteName = "group.com.livii.engine.\(UUID().uuidString)"
    }

    override func tearDown() {
        if let tempDirectory { try? FileManager.default.removeItem(at: tempDirectory) }
        if !suiteName.isEmpty { UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName) }
        tempDirectory = nil
        suiteName = ""
        super.tearDown()
    }

    @MainActor
    func testSendBindsTaskStoreWithImagesAndToolCallingAndPropagatesFallbackFlags() async throws {
        let harness = try LiviiEngineTestFactory.makeStore(suiteName: suiteName)
        let context = harness.context
        let store = harness.store
        let registry = LiviiTaskToolRegistry()
        let runtime = MockLiviiInferenceRuntime()
        await runtime.configure(
            failWhenGPUBackend: true, replyToReturn: "<think>Creating task</think>He creado la tarea.",
            onSendHook: {
                let activeStore = try await registry.requireHandler()
                let created = try await activeStore.createTask(LiviiCreateTaskInput(title: "Tool created task"))
                _ = try await activeStore.addSubtasks(taskID: created.taskID, steps: ["Paso 1"])
                let today = try await activeStore.listTodayTasks()
                XCTAssertEqual(today.count, 1)
            }
        )
        let engine = LiviiEngineTestFactory.makeEngine(runtime: runtime, registry: registry)
        let modelURL = try LiviiEngineTestFactory.makeModelFile(in: tempDirectory)

        do {
            _ = try await engine.send(LiviiMultimodalRequest(), modelURL: modelURL, taskStore: store)
            XCTFail("Expected emptyRequest")
        } catch let error as LiviiPlannerEngineError { XCTAssertEqual(error, .emptyRequest) }

        let image = Data([0xAA, 0xBB])
        let response = try await engine.send(
            LiviiMultimodalRequest(text: "Schedule this", images: [image]),
            modelURL: modelURL, taskStore: store
        )
        XCTAssertEqual(response.replyText, "He creado la tarea.")
        XCTAssertTrue(response.usedCPUFallbackForVision)
        XCTAssertTrue(response.usedCPUBackendFallback)
        XCTAssertFalse(response.wasInterruptedByMemoryWarning)
        let sentHistory = await runtime.sentPartsHistory
        XCTAssertEqual(sentHistory, [[.image(image), .text("Schedule this")]])
        let handlerAfterTurn = await registry.currentHandler()
        XCTAssertNil(handlerAfterTurn)
        let persistedTasks = try context.fetch(FetchDescriptor<LiviiTask>())
        XCTAssertEqual(persistedTasks.map(\.title), ["Tool created task"])
        XCTAssertEqual(persistedTasks.first?.subtasks.count, 1)

        await runtime.configure(sendError: LiviiPlannerEngineError.runtimeUnavailable)
        do {
            _ = try await engine.send(LiviiMultimodalRequest(text: "Fail"), modelURL: modelURL, taskStore: store)
            XCTFail("Expected direct engine error passthrough")
        } catch let error as LiviiPlannerEngineError { XCTAssertEqual(error, .runtimeUnavailable) }
        let handlerAfterError = await registry.currentHandler()
        XCTAssertNil(handlerAfterError)
    }

    @MainActor
    func testMemoryWarningAndResetFailureReleaseSession() async throws {
        let harness = try LiviiEngineTestFactory.makeStore(suiteName: suiteName)
        let store = harness.store
        let runtime = MockLiviiInferenceRuntime()
        let engine = LiviiEngineTestFactory.makeEngine(runtime: runtime)
        let modelURL = try LiviiEngineTestFactory.makeModelFile(in: tempDirectory)

        do {
            try await engine.resetConversation()
            XCTFail("Expected runtimeUnavailable before prepare")
        } catch let error as LiviiPlannerEngineError { XCTAssertEqual(error, .runtimeUnavailable) }

        _ = try await engine.send(LiviiMultimodalRequest(text: "First"), modelURL: modelURL, taskStore: store)
        try await engine.resetConversation()
        let resets = await runtime.resetCount
        XCTAssertEqual(resets, 1)

        await engine.handleMemoryWarning()
        let warningCount = await engine.memoryWarningCount
        let loadedAfterWarning = await engine.isSessionLoaded
        XCTAssertEqual(warningCount, 1)
        XCTAssertFalse(loadedAfterWarning)

        await runtime.configure(replyToReturn: "Interrupted", onSendHook: { await engine.handleMemoryWarning() })
        let interrupted = try await engine.send(LiviiMultimodalRequest(text: "Hi"), modelURL: modelURL, taskStore: store)
        XCTAssertTrue(interrupted.wasInterruptedByMemoryWarning)
        let loadedAfterDeferredWarning = await engine.isSessionLoaded
        XCTAssertFalse(loadedAfterDeferredWarning)

        await runtime.configure(
            sendError: LiviiPlannerEngineError.runtimeUnavailable,
            onSendHook: { await engine.handleMemoryWarning() }
        )
        do {
            _ = try await engine.send(LiviiMultimodalRequest(text: "MemRace"), modelURL: modelURL, taskStore: store)
            XCTFail("Expected memoryPressure when runtimeUnavailable follows active-turn memory warning")
        } catch let error as LiviiPlannerEngineError {
            if case .memoryPressure = error { } else { XCTFail("Expected memoryPressure, got \(error)") }
        }
        await runtime.configure(sendError: nil, onSendHook: nil)

        await runtime.configure(resetError: MockRuntimeError.inferenceCrash, replyToReturn: "Recovered", onSendHook: nil)
        _ = try await engine.send(LiviiMultimodalRequest(text: "Again"), modelURL: modelURL, taskStore: store)
        do {
            try await engine.resetConversation()
            XCTFail("Expected sessionResetFailed from reset")
        } catch let error as LiviiPlannerEngineError {
            if case .sessionResetFailed = error { } else { XCTFail("Unexpected error: \(error)") }
        }
        let loadedAfterResetCrash = await engine.isSessionLoaded
        XCTAssertFalse(loadedAfterResetCrash)
    }
}
