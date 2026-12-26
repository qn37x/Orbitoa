import Foundation
import SwiftData
import XCTest

@testable import NebliiApp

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

private actor MockNebliiInferenceRuntime: NebliiInferenceRuntime {
    private(set) var initializedConfigs: [NebliiRuntimeConfiguration] = []
    private(set) var initializedPrompts: [String] = []
    private(set) var sentPartsHistory: [[NebliiMessagePart]] = []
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

    func initialize(configuration: NebliiRuntimeConfiguration, systemPrompt: String) async throws {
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

    func send(parts: [NebliiMessagePart]) async throws -> String {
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

private enum NebliiEngineTestFactory {
    static func makeTempDirectory() throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("neblii-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    static func makeModelFile(
        in directory: URL?, named fileName: String = "neblii-standard-vlm.safetensors",
        bytes: Data = Data([0x4E, 0x42, 0x4C, 0x49])
    ) throws -> URL {
        let modelURL = try XCTUnwrap(directory).appendingPathComponent(fileName)
        try bytes.write(to: modelURL)
        return modelURL
    }

    static func makeEngine(
        runtime: (any NebliiInferenceRuntime)?, isSim: Bool = false, registry: NebliiTaskToolRegistry? = nil,
        minimumModelBytes: Int64 = 1, cacheDirectoryOverride: String? = nil
    ) -> NebliiPlannerEngine {
        let caps = NebliiDeviceCapabilities(physicalMemoryBytes: 8 * 1024 * 1024 * 1024, isSimulator: isSim)
        return NebliiPlannerEngine(
            runtime: runtime, capabilities: caps, taskToolRegistry: registry ?? NebliiTaskToolRegistry(),
            observeMemoryWarnings: false, minimumModelBytes: minimumModelBytes,
            cacheDirectoryOverride: cacheDirectoryOverride
        )
    }

    struct StoreHarness {
        let container: ModelContainer
        let context: ModelContext
        let store: SwiftDataNebliiTaskStore
    }

    @MainActor
    static func makeStore(suiteName: String) throws -> StoreHarness {
        let container = try NebliiModelContainerFactory.makeContainer(inMemory: true)
        let store = SwiftDataNebliiTaskStore(
            modelContext: container.mainContext, sharedDefaults: NebliiSharedDefaults(suiteName: suiteName)
        )
        return StoreHarness(container: container, context: container.mainContext, store: store)
    }
}

final class NebliiPlannerConfigAndRequestTests: XCTestCase {
    func testRuntimeConfigurationAndDeviceCapabilities() throws {
        let tempCacheRoot = try NebliiEngineTestFactory.makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: tempCacheRoot) }

        let resolvedCache = NebliiRuntimeConfiguration.resolveEngineCacheDirectory(cachesDirectoryURL: tempCacheRoot)
        XCTAssertTrue(resolvedCache.hasSuffix(NebliiRuntimeConfiguration.engineCacheDirectoryName))
        XCTAssertTrue(FileManager.default.fileExists(atPath: resolvedCache))

        let customSimCache = tempCacheRoot.appendingPathComponent("custom-cache").path
        let simConfig = NebliiRuntimeConfiguration.resolve(
            modelPath: "/tmp/model.safetensors", isSimulator: true, cacheDir: customSimCache
        )
        XCTAssertEqual(simConfig.backend, .cpu)
        XCTAssertEqual(simConfig.visionBackend, .cpu)
        XCTAssertEqual(simConfig.maxNumTokens, NebliiRuntimeConfiguration.defaultMaxNumTokens)
        XCTAssertEqual(simConfig.cacheDir, customSimCache)
        XCTAssertFalse(simConfig.enableThinking)

        let clampedConfig = NebliiRuntimeConfiguration(
            modelPath: "/tmp/model.safetensors", backend: .gpu, visionBackend: .gpu, maxNumTokens: 64
        )
        XCTAssertEqual(clampedConfig.maxNumTokens, 256)
        XCTAssertTrue(clampedConfig.cacheDir.contains(NebliiRuntimeConfiguration.engineCacheDirectoryName))

        let deviceConfig = NebliiRuntimeConfiguration.resolve(modelPath: "/tmp/model.safetensors", isSimulator: false)
        XCTAssertEqual(deviceConfig.backend, .gpu)
        XCTAssertEqual(deviceConfig.visionBackend, .gpu)

        let forcedCPU = NebliiRuntimeConfiguration.resolve(
            modelPath: "/tmp/model.safetensors",
            options: NebliiBackendSelectionOptions(isSimulator: false, forceCPUBackend: true, maxNumTokens: 1024)
        )
        XCTAssertEqual(forcedCPU.backend, .cpu)
        XCTAssertEqual(forcedCPU.visionBackend, .cpu)
        XCTAssertEqual(forcedCPU.maxNumTokens, 1024)

        let fourGB = NebliiDeviceCapabilities(physicalMemoryBytes: 4 * 1024 * 1024 * 1024, isSimulator: false)
        XCTAssertTrue(fourGB.isBelowRecommendedRAM)
        XCTAssertEqual(fourGB.physicalMemoryGB, 4.0, accuracy: 0.001)
        XCTAssertEqual(
            fourGB.ramWarningMessage, "This device has 4.0 GB of memory. Neblii works best with at least 6.0 GB."
        )
        let exactSixGB = NebliiDeviceCapabilities(
            physicalMemoryBytes: NebliiDeviceCapabilities.minimumRecommendedRAMBytes, isSimulator: false
        )
        XCTAssertFalse(exactSixGB.isBelowRecommendedRAM)
        XCTAssertNil(exactSixGB.ramWarningMessage)
        XCTAssertGreaterThan(NebliiDeviceCapabilities.current.physicalMemoryBytes, 0)
    }

    func testMultimodalRequestErrorCopyAndDiagnostics() {
        let imageA = Data([0x01, 0x02])
        let fullRequest = NebliiMultimodalRequest(
            text: "  Organize my afternoon  ", images: [imageA, Data()]
        )
        XCTAssertEqual(fullRequest.orderedParts(), [.image(imageA), .text("Organize my afternoon")])

        let mediaOnly = NebliiMultimodalRequest(text: "  \n ", images: [imageA])
        XCTAssertEqual(mediaOnly.orderedParts(), [.image(imageA), .text(mediaOnly.defaultMediaPrompt)])
        XCTAssertTrue(NebliiMultimodalRequest(text: "  ", images: [Data()]).orderedParts().isEmpty)

        let errors: [NebliiPlannerEngineError] = [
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

        XCTAssertEqual(NebliiEngineDiagnostics.extractStatusCode(from: MockRuntimeError.visionGPUUnsupported), -13)
        XCTAssertEqual(NebliiEngineDiagnostics.extractStatusCode(from: NSError(domain: "NebliiTest", code: -42)), -42)
        XCTAssertFalse(NebliiInferenceResponse(replyText: "ok").usedCPUBackendFallback)
    }
}

final class NebliiPlannerPreparationTests: XCTestCase {
    private var tempDirectory: URL?

    override func setUpWithError() throws {
        try super.setUpWithError()
        tempDirectory = try NebliiEngineTestFactory.makeTempDirectory()
    }

    override func tearDown() {
        if let tempDirectory { try? FileManager.default.removeItem(at: tempDirectory) }
        tempDirectory = nil
        super.tearDown()
    }

    func testPrepareValidatesFileSizeAndDeletesCorruptedFiles() async throws {
        XCTAssertEqual(NebliiModelFileValidator.defaultMinimumValidBytes, 100_000_000)
        let engine = NebliiEngineTestFactory.makeEngine(runtime: MockNebliiInferenceRuntime(), minimumModelBytes: 16)

        let remoteURL = try XCTUnwrap(URL(string: "https://example.com/model.safetensors"))
        do {
            try await engine.prepare(modelURL: remoteURL)
            XCTFail("Expected modelFileMissing for non-file URL")
        } catch let error as NebliiPlannerEngineError {
            XCTAssertEqual(error, .modelFileMissing(remoteURL.absoluteString))
        }

        let directoryURL = try XCTUnwrap(tempDirectory)
        do {
            try await engine.prepare(modelURL: directoryURL)
            XCTFail("Expected modelFileCorrupted for empty directory URL")
        } catch let error as NebliiPlannerEngineError {
            XCTAssertEqual(error, .modelFileCorrupted(directoryURL.standardizedFileURL.resolvingSymlinksInPath().path))
        }

        let truncatedURL = try NebliiEngineTestFactory.makeModelFile(
            in: tempDirectory, named: "truncated.safetensors", bytes: Data([0x4E, 0x42, 0x4C, 0x49])
        )
        do {
            try await engine.prepare(modelURL: truncatedURL)
            XCTFail("Expected modelFileCorrupted for truncated file")
        } catch let error as NebliiPlannerEngineError {
            XCTAssertEqual(error, .modelFileCorrupted(truncatedURL.standardizedFileURL.resolvingSymlinksInPath().path))
        }
        XCTAssertFalse(FileManager.default.fileExists(atPath: truncatedURL.path))
    }

    func testPrepareFallbacksToCPUVisionAndFullCPUBackend() async throws {
        let runtime = MockNebliiInferenceRuntime()
        await runtime.configure(failWhenVisionGPU: true)
        let engine = NebliiEngineTestFactory.makeEngine(runtime: runtime)
        let modelURL = try NebliiEngineTestFactory.makeModelFile(in: tempDirectory)

        try await engine.prepare(modelURL: modelURL)
        let visionFallback = await engine.didFallbackToCPUVision
        let backendFallback = await engine.didFallbackToCPUBackend
        let configs = await runtime.initializedConfigs
        XCTAssertTrue(visionFallback)
        XCTAssertFalse(backendFallback)
        XCTAssertEqual(configs.map(\.visionBackend), [.gpu, .cpu])

        let cpuFallbackRuntime = MockNebliiInferenceRuntime()
        await cpuFallbackRuntime.configure(failWhenGPUBackend: true)
        let cpuFallbackEngine = NebliiEngineTestFactory.makeEngine(runtime: cpuFallbackRuntime)
        try await cpuFallbackEngine.prepare(modelURL: modelURL)
        let didUseCPUVision = await cpuFallbackEngine.didFallbackToCPUVision
        let didUseCPUBackend = await cpuFallbackEngine.didFallbackToCPUBackend
        let attempts = await cpuFallbackRuntime.initializedConfigs
        XCTAssertTrue(didUseCPUVision)
        XCTAssertTrue(didUseCPUBackend)
        XCTAssertEqual(attempts.map(\.backend), [.gpu, .gpu, .cpu])
        XCTAssertEqual(attempts.map(\.visionBackend), [.gpu, .cpu, .cpu])

        let secondURL = try NebliiEngineTestFactory.makeModelFile(
            in: tempDirectory, named: "neblii-advanced-vlm.safetensors"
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
        let modelURL = try NebliiEngineTestFactory.makeModelFile(in: tempDirectory)
        let failingRuntime = MockNebliiInferenceRuntime()
        await failingRuntime.configure(failAllInitializations: true)

        let simEngine = NebliiEngineTestFactory.makeEngine(runtime: failingRuntime, isSim: true)
        do {
            try await simEngine.prepare(modelURL: modelURL)
            XCTFail("Expected initializationFailed on simulator")
        } catch let error as NebliiPlannerEngineError {
            if case .initializationFailed = error { } else { XCTFail("Unexpected error: \(error)") }
        }
        let simAttempts = await failingRuntime.initializedConfigs
        XCTAssertEqual(simAttempts.map(\.visionBackend), [.cpu])

        let deviceEngine = NebliiEngineTestFactory.makeEngine(runtime: failingRuntime)
        do {
            try await deviceEngine.prepare(modelURL: modelURL)
            XCTFail("Expected initializationFailed on device when all candidates fail")
        } catch let error as NebliiPlannerEngineError {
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

final class NebliiPlannerEngineTests: XCTestCase {
    private var tempDirectory: URL?
    private var suiteName = ""

    override func setUpWithError() throws {
        try super.setUpWithError()
        tempDirectory = try NebliiEngineTestFactory.makeTempDirectory()
        suiteName = "group.com.neblii.engine.\(UUID().uuidString)"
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
        let harness = try NebliiEngineTestFactory.makeStore(suiteName: suiteName)
        let context = harness.context
        let store = harness.store
        let registry = NebliiTaskToolRegistry()
        let runtime = MockNebliiInferenceRuntime()
        await runtime.configure(
            failWhenGPUBackend: true, replyToReturn: "<think>Creating task</think>He creado la tarea.",
            onSendHook: {
                let activeStore = try await registry.requireHandler()
                let created = try await activeStore.createTask(NebliiCreateTaskInput(title: "Tool created task"))
                _ = try await activeStore.addSubtasks(taskID: created.taskID, steps: ["Paso 1"])
                let today = try await activeStore.listTodayTasks()
                XCTAssertEqual(today.count, 1)
            }
        )
        let engine = NebliiEngineTestFactory.makeEngine(runtime: runtime, registry: registry)
        let modelURL = try NebliiEngineTestFactory.makeModelFile(in: tempDirectory)

        do {
            _ = try await engine.send(NebliiMultimodalRequest(), modelURL: modelURL, taskStore: store)
            XCTFail("Expected emptyRequest")
        } catch let error as NebliiPlannerEngineError { XCTAssertEqual(error, .emptyRequest) }

        let image = Data([0xAA, 0xBB])
        let response = try await engine.send(
            NebliiMultimodalRequest(text: "Schedule this", images: [image]),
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
        let persistedTasks = try context.fetch(FetchDescriptor<NebliiTask>())
        XCTAssertEqual(persistedTasks.map(\.title), ["Tool created task"])
        XCTAssertEqual(persistedTasks.first?.subtasks.count, 1)

        await runtime.configure(sendError: NebliiPlannerEngineError.runtimeUnavailable)
        do {
            _ = try await engine.send(NebliiMultimodalRequest(text: "Fail"), modelURL: modelURL, taskStore: store)
            XCTFail("Expected direct engine error passthrough")
        } catch let error as NebliiPlannerEngineError { XCTAssertEqual(error, .runtimeUnavailable) }
        let handlerAfterError = await registry.currentHandler()
        XCTAssertNil(handlerAfterError)
    }

    @MainActor
    func testMemoryWarningAndResetFailureReleaseSession() async throws {
        let harness = try NebliiEngineTestFactory.makeStore(suiteName: suiteName)
        let store = harness.store
        let runtime = MockNebliiInferenceRuntime()
        let engine = NebliiEngineTestFactory.makeEngine(runtime: runtime)
        let modelURL = try NebliiEngineTestFactory.makeModelFile(in: tempDirectory)

        do {
            try await engine.resetConversation()
            XCTFail("Expected runtimeUnavailable before prepare")
        } catch let error as NebliiPlannerEngineError { XCTAssertEqual(error, .runtimeUnavailable) }

        _ = try await engine.send(NebliiMultimodalRequest(text: "First"), modelURL: modelURL, taskStore: store)
        try await engine.resetConversation()
        let resets = await runtime.resetCount
        XCTAssertEqual(resets, 1)

        await engine.handleMemoryWarning()
        let warningCount = await engine.memoryWarningCount
        let loadedAfterWarning = await engine.isSessionLoaded
        XCTAssertEqual(warningCount, 1)
        XCTAssertFalse(loadedAfterWarning)

        await runtime.configure(replyToReturn: "Interrupted", onSendHook: { await engine.handleMemoryWarning() })
        let interrupted = try await engine.send(NebliiMultimodalRequest(text: "Hi"), modelURL: modelURL, taskStore: store)
        XCTAssertTrue(interrupted.wasInterruptedByMemoryWarning)
        let loadedAfterDeferredWarning = await engine.isSessionLoaded
        XCTAssertFalse(loadedAfterDeferredWarning)

        await runtime.configure(
            sendError: NebliiPlannerEngineError.runtimeUnavailable,
            onSendHook: { await engine.handleMemoryWarning() }
        )
        do {
            _ = try await engine.send(NebliiMultimodalRequest(text: "MemRace"), modelURL: modelURL, taskStore: store)
            XCTFail("Expected memoryPressure when runtimeUnavailable follows active-turn memory warning")
        } catch let error as NebliiPlannerEngineError {
            if case .memoryPressure = error { } else { XCTFail("Expected memoryPressure, got \(error)") }
        }
        await runtime.configure(sendError: nil, onSendHook: nil)

        await runtime.configure(resetError: MockRuntimeError.inferenceCrash, replyToReturn: "Recovered", onSendHook: nil)
        _ = try await engine.send(NebliiMultimodalRequest(text: "Again"), modelURL: modelURL, taskStore: store)
        do {
            try await engine.resetConversation()
            XCTFail("Expected sessionResetFailed from reset")
        } catch let error as NebliiPlannerEngineError {
            if case .sessionResetFailed = error { } else { XCTFail("Unexpected error: \(error)") }
        }
        let loadedAfterResetCrash = await engine.isSessionLoaded
        XCTAssertFalse(loadedAfterResetCrash)
    }
}
