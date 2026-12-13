import Foundation
import SwiftData
import XCTest

@testable import YolloaApp

private enum MockRuntimeError: Error, LocalizedError {
    case visionGPUUnsupported
    case inferenceCrash

    var errorDescription: String? {
        switch self {
        case .visionGPUUnsupported:
            return "Metal vision backend unsupported."
        case .inferenceCrash:
            return "Simulated inference error."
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
    var failAllInitializations = false
    var sendError: Error?
    var resetError: Error?
    var replyToReturn = "Listo, organicé tus tareas."
    var onSendHook: (@Sendable () async throws -> Void)?

    func configure(
        failWhenVisionGPU: Bool = false, failAllInitializations: Bool = false,
        sendError: Error? = nil, resetError: Error? = nil,
        replyToReturn: String = "Listo, organicé tus tareas.",
        onSendHook: (@Sendable () async throws -> Void)? = nil
    ) {
        self.failWhenVisionGPU = failWhenVisionGPU
        self.failAllInitializations = failAllInitializations
        self.sendError = sendError
        self.resetError = resetError
        self.replyToReturn = replyToReturn
        self.onSendHook = onSendHook
    }

    func initialize(configuration: GemmaRuntimeConfiguration, systemPrompt: String) async throws {
        initializedConfigs.append(configuration)
        initializedPrompts.append(systemPrompt)
        if failAllInitializations { throw MockRuntimeError.visionGPUUnsupported }
        if failWhenVisionGPU && configuration.visionBackend == .gpu {
            throw MockRuntimeError.visionGPUUnsupported
        }
    }

    func send(parts: [GemmaMessagePart]) async throws -> String {
        sentPartsHistory.append(parts)
        if let onSendHook { try await onSendHook() }
        if let sendError { throw sendError }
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

    static func makeModelFile(in directory: URL?, named fileName: String = "gemma-4-E2B-it.litertlm") throws -> URL {
        let modelURL = try XCTUnwrap(directory).appendingPathComponent(fileName)
        try Data([0x4C, 0x54, 0x52, 0x54]).write(to: modelURL)
        return modelURL
    }

    static func makeEngine(
        runtime: (any GemmaInferenceRuntime)?, isSim: Bool = false,
        registry: GemmaTaskToolRegistry? = nil
    ) -> GemmaPlannerEngine {
        let caps = GemmaDeviceCapabilities(physicalMemoryBytes: 8 * 1024 * 1024 * 1024, isSimulator: isSim)
        return GemmaPlannerEngine(
            runtime: runtime, capabilities: caps,
            taskToolRegistry: registry ?? GemmaTaskToolRegistry(), observeMemoryWarnings: false
        )
    }

    @MainActor
    static func makeStore(suiteName: String) throws -> (ModelContext, SwiftDataGemmaTaskStore) {
        let container = try YolloaModelContainerFactory.makeContainer(inMemory: true)
        let store = SwiftDataGemmaTaskStore(
            modelContext: container.mainContext, sharedDefaults: YolloaSharedDefaults(suiteName: suiteName)
        )
        return (container.mainContext, store)
    }
}

final class GemmaPlannerConfigAndRequestTests: XCTestCase {
    func testRuntimeConfigurationAndDeviceCapabilities() {
        let simConfig = GemmaRuntimeConfiguration.resolve(
            modelPath: "/tmp/model.litertlm", isSimulator: true, cacheDir: "/tmp/cache"
        )
        XCTAssertEqual(simConfig.modelPath, "/tmp/model.litertlm")
        XCTAssertEqual(simConfig.backend, .cpu)
        XCTAssertEqual(simConfig.visionBackend, .cpu)
        XCTAssertEqual(simConfig.audioBackend, .cpu)
        XCTAssertEqual(simConfig.cacheDir, "/tmp/cache")
        XCTAssertFalse(simConfig.enableThinking)
        XCTAssertEqual(
            GemmaRuntimeConfiguration.resolve(
                modelPath: "/tmp/model.litertlm", isSimulator: true, preferCPUForVision: true
            ).visionBackend,
            .cpu
        )

        let deviceConfig = GemmaRuntimeConfiguration.resolve(modelPath: "/tmp/model.litertlm", isSimulator: false)
        XCTAssertEqual(deviceConfig.backend, .gpu)
        XCTAssertEqual(deviceConfig.visionBackend, .gpu)
        XCTAssertEqual(deviceConfig.audioBackend, .cpu)
        XCTAssertFalse(deviceConfig.enableThinking)

        let fallbackConfig = GemmaRuntimeConfiguration.resolve(
            modelPath: "/tmp/model.litertlm", isSimulator: false, preferCPUForVision: true
        )
        XCTAssertEqual(fallbackConfig.backend, .gpu)
        XCTAssertEqual(fallbackConfig.visionBackend, .cpu)
        XCTAssertEqual(fallbackConfig.audioBackend, .cpu)

        let fourGB = GemmaDeviceCapabilities(physicalMemoryBytes: 4 * 1024 * 1024 * 1024, isSimulator: false)
        XCTAssertTrue(fourGB.isBelowRecommendedRAM)
        XCTAssertEqual(fourGB.physicalMemoryGB, 4.0, accuracy: 0.001)
        XCTAssertEqual(
            fourGB.ramWarningMessage,
            "This device has 4.0 GB of RAM. At least 6.0 GB is recommended for Gemma 4 E2B."
        )

        let justBelowSixGB = GemmaDeviceCapabilities(
            physicalMemoryBytes: GemmaDeviceCapabilities.minimumRecommendedRAMBytes - 1, isSimulator: false
        )
        XCTAssertTrue(justBelowSixGB.isBelowRecommendedRAM)
        XCTAssertNotNil(justBelowSixGB.ramWarningMessage)

        let exactSixGB = GemmaDeviceCapabilities(
            physicalMemoryBytes: GemmaDeviceCapabilities.minimumRecommendedRAMBytes, isSimulator: false
        )
        XCTAssertFalse(exactSixGB.isBelowRecommendedRAM)
        XCTAssertNil(exactSixGB.ramWarningMessage)
        XCTAssertGreaterThan(GemmaDeviceCapabilities.current.physicalMemoryBytes, 0)
    }

    func testMultimodalRequestOrderedPartsAndErrorDescriptions() {
        let imageA = Data([0x01, 0x02])
        let imageB = Data([0x03, 0x04])
        let clipA = GemmaAudioClip(
            wavData: Data([0x52, 0x49, 0x46, 0x46, 0xAA]), durationSeconds: 1.0,
            sampleRate: 16_000, channelCount: 1, chunkIndex: 0, totalChunks: 1
        )
        let clipB = GemmaAudioClip(
            wavData: Data([0x52, 0x49, 0x46, 0x46, 0xBB]), durationSeconds: 1.0,
            sampleRate: 16_000, channelCount: 1, chunkIndex: 1, totalChunks: 2
        )
        let emptyClip = GemmaAudioClip(
            wavData: Data(), durationSeconds: 0, sampleRate: 16_000, channelCount: 1, chunkIndex: 0, totalChunks: 1
        )
        let fullRequest = GemmaMultimodalRequest(
            text: "  Organize my afternoon  ", images: [imageA, Data(), imageB],
            audioClips: [clipA, emptyClip, clipB]
        )
        XCTAssertEqual(
            fullRequest.orderedParts(),
            [.image(imageA), .image(imageB), .audio(clipA.wavData), .audio(clipB.wavData), .text("Organize my afternoon")]
        )

        let imageOnly = GemmaMultimodalRequest(images: [imageA])
        XCTAssertEqual(imageOnly.orderedParts(), [.image(imageA), .text(imageOnly.defaultMediaPrompt)])
        let audioOnly = GemmaMultimodalRequest(audioClips: [clipA])
        XCTAssertEqual(audioOnly.orderedParts(), [.audio(clipA.wavData), .text(audioOnly.defaultMediaPrompt)])
        let mediaBoth = GemmaMultimodalRequest(text: "  \n ", images: [imageA], audioClips: [clipA])
        XCTAssertEqual(
            mediaBoth.orderedParts(),
            [.image(imageA), .audio(clipA.wavData), .text(mediaBoth.defaultMediaPrompt)]
        )
        XCTAssertEqual(GemmaMultimodalRequest(text: "Pay bills").orderedParts(), [.text("Pay bills")])
        let emptyRequest = GemmaMultimodalRequest(text: "   \n ", images: [Data()], audioClips: [emptyClip])
        XCTAssertTrue(emptyRequest.orderedParts().isEmpty)

        let errors: [GemmaPlannerEngineError] = [
            .modelFileMissing("/tmp/missing.bin"), .emptyRequest, .runtimeUnavailable,
            .initializationFailed("bad init"), .inferenceFailed("bad send")
        ]
        let descriptions = errors.compactMap(\.errorDescription)
        XCTAssertEqual(Set(descriptions).count, 5)
        XCTAssertTrue(descriptions[0].contains("/tmp/missing.bin"))
        XCTAssertTrue(descriptions[3].contains("bad init"))
        XCTAssertTrue(descriptions[4].contains("bad send"))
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

    func testPrepareRejectsInvalidURLsAndDirectoryPaths() async throws {
        let engine = GemmaEngineTestFactory.makeEngine(runtime: MockGemmaInferenceRuntime())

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

        let missingURL = directoryURL.appendingPathComponent("missing.litertlm")
        do {
            try await engine.prepare(modelURL: missingURL)
            XCTFail("Expected modelFileMissing")
        } catch let error as GemmaPlannerEngineError {
            XCTAssertEqual(error, .modelFileMissing(missingURL.path))
        }
    }

    func testPrepareFallsBackToCPUVisionAndHandlesModelSwitching() async throws {
        let runtime = MockGemmaInferenceRuntime()
        await runtime.configure(failWhenVisionGPU: true)
        let engine = GemmaEngineTestFactory.makeEngine(runtime: runtime)
        let modelURL = try GemmaEngineTestFactory.makeModelFile(in: tempDirectory)

        try await engine.prepare(modelURL: modelURL)
        let loaded = await engine.isSessionLoaded
        let usedFallback = await engine.didFallbackToCPUVision
        let configs = await runtime.initializedConfigs
        XCTAssertTrue(loaded)
        XCTAssertTrue(usedFallback)
        XCTAssertEqual(configs.map(\.visionBackend), [.gpu, .cpu])

        try await engine.prepare(modelURL: modelURL)
        let countAfterRepeat = await runtime.initializedConfigs.count
        XCTAssertEqual(countAfterRepeat, 2)

        let secondURL = try GemmaEngineTestFactory.makeModelFile(in: tempDirectory, named: "gemma-4-E2B-alt.litertlm")
        await runtime.configure(failWhenVisionGPU: false)
        try await engine.prepare(modelURL: secondURL)
        let closesAfterSwitch = await runtime.closeCount
        let fallbackReset = await engine.didFallbackToCPUVision
        let countAfterSwitch = await runtime.initializedConfigs.count
        XCTAssertEqual(closesAfterSwitch, 1)
        XCTAssertFalse(fallbackReset)
        XCTAssertEqual(countAfterSwitch, 3)

        #if !canImport(LiteRTLM)
        do {
            try await GemmaEngineTestFactory.makeEngine(runtime: nil).prepare(modelURL: modelURL)
            XCTFail("Expected runtimeUnavailable")
        } catch let error as GemmaPlannerEngineError {
            XCTAssertEqual(error, .runtimeUnavailable)
        }
        #endif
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
        let simLoaded = await simEngine.isSessionLoaded
        let simFallback = await simEngine.didFallbackToCPUVision
        let simAttempts = await failingRuntime.initializedConfigs
        XCTAssertFalse(simLoaded)
        XCTAssertFalse(simFallback)
        XCTAssertEqual(simAttempts.map(\.visionBackend), [.cpu])

        let deviceEngine = GemmaEngineTestFactory.makeEngine(runtime: failingRuntime)
        do {
            try await deviceEngine.prepare(modelURL: modelURL)
            XCTFail("Expected initializationFailed on device when fallback also fails")
        } catch let error as GemmaPlannerEngineError {
            if case .initializationFailed = error { } else { XCTFail("Unexpected error: \(error)") }
        }
        let deviceLoaded = await deviceEngine.isSessionLoaded
        let deviceFallback = await deviceEngine.didFallbackToCPUVision
        let totalAttempts = await failingRuntime.initializedConfigs
        XCTAssertFalse(deviceLoaded)
        XCTAssertFalse(deviceFallback)
        XCTAssertEqual(totalAttempts.map(\.visionBackend), [.cpu, .gpu, .cpu])
    }
}

final class GemmaPlannerEngineTests: XCTestCase {
    private var tempDirectory: URL?
    private var suiteName = ""

    override func setUpWithError() throws {
        try super.setUpWithError()
        tempDirectory = try GemmaEngineTestFactory.makeTempDirectory()
        suiteName = "group.com.yolloa.gemmaengine.\(UUID().uuidString)"
    }

    override func tearDown() {
        if let tempDirectory { try? FileManager.default.removeItem(at: tempDirectory) }
        if !suiteName.isEmpty { UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName) }
        tempDirectory = nil
        suiteName = ""
        super.tearDown()
    }

    private func makeSampleClip() -> GemmaAudioClip {
        GemmaAudioClip(
            wavData: Data([0x52, 0x49, 0x46, 0x46, 0x11]), durationSeconds: 1.0,
            sampleRate: 16_000, channelCount: 1, chunkIndex: 0, totalChunks: 1
        )
    }

    @MainActor
    func testSendBindsTaskStoreAndRestoresHandler() async throws {
        let (context, store) = try GemmaEngineTestFactory.makeStore(suiteName: suiteName)
        let registry = GemmaTaskToolRegistry()
        let runtime = MockGemmaInferenceRuntime()
        await runtime.configure(
            failWhenVisionGPU: true, replyToReturn: "He creado la tarea.",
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
        XCTAssertFalse(response.wasInterruptedByMemoryWarning)
        let sentHistory = await runtime.sentPartsHistory
        XCTAssertEqual(sentHistory.first, [.image(image), .audio(clip.wavData), .text("Schedule this")])
        let handlerAfterTurn = await registry.currentHandler()
        XCTAssertNil(handlerAfterTurn)
        let persistedTasks = try context.fetch(FetchDescriptor<YolloaTask>())
        XCTAssertEqual(persistedTasks.map(\.title), ["Tool created task"])

        await runtime.configure(sendError: GemmaPlannerEngineError.runtimeUnavailable)
        do {
            _ = try await engine.send(GemmaMultimodalRequest(text: "Fail"), modelURL: modelURL, taskStore: store)
            XCTFail("Expected direct engine error passthrough")
        } catch let error as GemmaPlannerEngineError { XCTAssertEqual(error, .runtimeUnavailable) }
        let handlerAfterError = await registry.currentHandler()
        XCTAssertNil(handlerAfterError)

        let altURL = try GemmaEngineTestFactory.makeModelFile(in: tempDirectory, named: "gemma-alt-send.litertlm")
        await runtime.configure(failWhenVisionGPU: false, sendError: nil, replyToReturn: "Switched")
        let switched = try await engine.send(GemmaMultimodalRequest(text: "Next"), modelURL: altURL, taskStore: store)
        XCTAssertEqual(switched.replyText, "Switched")
        XCTAssertFalse(switched.usedCPUFallbackForVision)
        let closeCountAfterAlt = await runtime.closeCount
        XCTAssertEqual(closeCountAfterAlt, 1)
    }

    @MainActor
    func testMemoryWarningAndResetFailureReleaseSession() async throws {
        let (_, store) = try GemmaEngineTestFactory.makeStore(suiteName: suiteName)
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
        let closeCount = await runtime.closeCount
        XCTAssertEqual(warningCount, 1)
        XCTAssertFalse(loadedAfterWarning)
        XCTAssertEqual(closeCount, 1)

        await runtime.configure(replyToReturn: "Interrupted", onSendHook: { await engine.handleMemoryWarning() })
        let interrupted = try await engine.send(GemmaMultimodalRequest(text: "Hi"), modelURL: modelURL, taskStore: store)
        XCTAssertTrue(interrupted.wasInterruptedByMemoryWarning)
        let loadedAfterTurn = await engine.isSessionLoaded
        XCTAssertFalse(loadedAfterTurn)

        await runtime.configure(replyToReturn: "Recovered", onSendHook: nil, resetError: MockRuntimeError.inferenceCrash)
        _ = try await engine.send(GemmaMultimodalRequest(text: "Again"), modelURL: modelURL, taskStore: store)
        do {
            try await engine.resetConversation()
            XCTFail("Expected inferenceFailed from reset")
        } catch let error as GemmaPlannerEngineError {
            if case .inferenceFailed = error { } else { XCTFail("Unexpected error: \(error)") }
        }
        let loadedAfterResetCrash = await engine.isSessionLoaded
        let closesAfterResetCrash = await runtime.closeCount
        XCTAssertFalse(loadedAfterResetCrash)
        XCTAssertEqual(closesAfterResetCrash, 3)

        await runtime.configure(resetError: nil)
        _ = try await engine.send(GemmaMultimodalRequest(text: "Re-init"), modelURL: modelURL, taskStore: store)
        await runtime.configure(resetError: GemmaPlannerEngineError.runtimeUnavailable)
        do {
            try await engine.resetConversation()
            XCTFail("Expected runtimeUnavailable passthrough")
        } catch let error as GemmaPlannerEngineError { XCTAssertEqual(error, .runtimeUnavailable) }
        let loadedAfterUnavailable = await engine.isSessionLoaded
        let closesAfterUnavailable = await runtime.closeCount
        XCTAssertFalse(loadedAfterUnavailable)
        XCTAssertEqual(closesAfterUnavailable, 4)
    }
}
