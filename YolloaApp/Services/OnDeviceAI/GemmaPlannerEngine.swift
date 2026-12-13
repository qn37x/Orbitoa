import Foundation
#if canImport(UIKit)
import UIKit
#endif

#if canImport(LiteRTLM)
@preconcurrency import LiteRTLM
#endif

/// Execution backend selected for Gemma language, vision, and audio sub-pipelines.
public enum GemmaBackendKind: String, Equatable, Sendable {
    case gpu
    case cpu
}

/// Hardware backend and conversation configuration resolved for `LiteRTLM`.
public struct GemmaRuntimeConfiguration: Equatable, Sendable {
    public let modelPath: String
    public let backend: GemmaBackendKind
    public let visionBackend: GemmaBackendKind
    public let audioBackend: GemmaBackendKind
    public let cacheDir: String
    public let enableThinking: Bool

    public init(
        modelPath: String, backend: GemmaBackendKind, visionBackend: GemmaBackendKind,
        audioBackend: GemmaBackendKind, cacheDir: String = NSTemporaryDirectory(),
        enableThinking: Bool = false
    ) {
        self.modelPath = modelPath
        self.backend = backend
        self.visionBackend = visionBackend
        self.audioBackend = audioBackend
        self.cacheDir = cacheDir
        self.enableThinking = enableThinking
    }

    /// Resolves CPU-only Simulator defaults or Metal-accelerated device defaults with optional CPU vision fallback.
    public static func resolve(
        modelPath: String,
        isSimulator: Bool,
        preferCPUForVision: Bool = false,
        cacheDir: String = NSTemporaryDirectory()
    ) -> GemmaRuntimeConfiguration {
        if isSimulator {
            return GemmaRuntimeConfiguration(
                modelPath: modelPath, backend: .cpu, visionBackend: .cpu,
                audioBackend: .cpu, cacheDir: cacheDir, enableThinking: false
            )
        }
        return GemmaRuntimeConfiguration(
            modelPath: modelPath, backend: .gpu,
            visionBackend: preferCPUForVision ? .cpu : .gpu,
            audioBackend: .cpu, cacheDir: cacheDir, enableThinking: false
        )
    }
}

/// Device RAM and simulator capability probe with memory guard recommendations.
public struct GemmaDeviceCapabilities: Equatable, Sendable {
    public static let minimumRecommendedRAMBytes: UInt64 = 6 * 1024 * 1024 * 1024

    public let physicalMemoryBytes: UInt64
    public let isSimulator: Bool

    public init(physicalMemoryBytes: UInt64, isSimulator: Bool) {
        self.physicalMemoryBytes = physicalMemoryBytes
        self.isSimulator = isSimulator
    }

    public var physicalMemoryGB: Double {
        Double(physicalMemoryBytes) / Double(1024 * 1024 * 1024)
    }

    public var isBelowRecommendedRAM: Bool {
        physicalMemoryBytes < Self.minimumRecommendedRAMBytes
    }

    public var ramWarningMessage: String? {
        guard isBelowRecommendedRAM else { return nil }
        let formattedGB = String(format: "%.1f", physicalMemoryGB)
        return "This device has \(formattedGB) GB of RAM. At least 6.0 GB is recommended for Gemma 4 E2B."
    }

    public static var current: GemmaDeviceCapabilities {
        #if targetEnvironment(simulator)
        let runningInSimulator = true
        #else
        let runningInSimulator = false
        #endif
        return GemmaDeviceCapabilities(
            physicalMemoryBytes: ProcessInfo.processInfo.physicalMemory,
            isSimulator: runningInSimulator
        )
    }
}

/// Ordered multimodal content unit sent to the inference runtime.
public enum GemmaMessagePart: Equatable, Sendable {
    case image(Data)
    case audio(Data)
    case text(String)
}

/// Multimodal user turn enforcing `[image..., audio..., text]` ordering required by Gemma 4.
public struct GemmaMultimodalRequest: Equatable, Sendable {
    public let text: String
    public let images: [Data]
    public let audioClips: [GemmaAudioClip]
    public let defaultMediaPrompt: String

    public init(
        text: String = "", images: [Data] = [], audioClips: [GemmaAudioClip] = [],
        defaultMediaPrompt: String =
            "Analiza este contenido y organiza las tareas usando las herramientas disponibles."
    ) {
        self.text = text
        self.images = images
        self.audioClips = audioClips
        self.defaultMediaPrompt = defaultMediaPrompt
    }

    /// Produces parts strictly ordered as images, then audio clips, then user text (or default prompt if media-only).
    public func orderedParts() -> [GemmaMessagePart] {
        let imageParts = images.filter { !$0.isEmpty }.map { GemmaMessagePart.image($0) }
        let audioParts = audioClips.filter { !$0.wavData.isEmpty }.map { GemmaMessagePart.audio($0.wavData) }
        let trimmedText = text.trimmingCharacters(in: .whitespacesAndNewlines)

        if imageParts.isEmpty && audioParts.isEmpty && trimmedText.isEmpty { return [] }

        var parts: [GemmaMessagePart] = []
        parts.reserveCapacity(imageParts.count + audioParts.count + 1)
        parts.append(contentsOf: imageParts)
        parts.append(contentsOf: audioParts)
        parts.append(.text(trimmedText.isEmpty ? defaultMediaPrompt : trimmedText))
        return parts
    }
}

/// Response metadata returned by `GemmaPlannerEngine` after a turn completes.
public struct GemmaInferenceResponse: Equatable, Sendable {
    public let replyText: String
    public let usedCPUFallbackForVision: Bool
    public let wasInterruptedByMemoryWarning: Bool

    public init(
        replyText: String,
        usedCPUFallbackForVision: Bool = false,
        wasInterruptedByMemoryWarning: Bool = false
    ) {
        self.replyText = replyText
        self.usedCPUFallbackForVision = usedCPUFallbackForVision
        self.wasInterruptedByMemoryWarning = wasInterruptedByMemoryWarning
    }
}

/// Errors thrown by `GemmaPlannerEngine` during model validation, setup, or inference.
public enum GemmaPlannerEngineError: Error, LocalizedError, Equatable, Sendable {
    case modelFileMissing(String)
    case emptyRequest
    case runtimeUnavailable
    case initializationFailed(String)
    case inferenceFailed(String)

    public var errorDescription: String? {
        switch self {
        case .modelFileMissing(let path):
            return "Gemma model file was not found at '\(path)'."
        case .emptyRequest:
            return "Cannot run Gemma inference on an empty request."
        case .runtimeUnavailable:
            return "On-device LiteRTLM runtime is unavailable in this build environment."
        case .initializationFailed(let message):
            return "Failed to initialize Gemma runtime: \(message)"
        case .inferenceFailed(let message):
            return "Gemma inference failed: \(message)"
        }
    }
}

/// Abstraction over `LiteRTLM` engine & conversation lifecycle for deterministic unit testing.
public protocol GemmaInferenceRuntime: Sendable {
    func initialize(configuration: GemmaRuntimeConfiguration, systemPrompt: String) async throws
    func send(parts: [GemmaMessagePart]) async throws -> String
    func resetConversation(systemPrompt: String) async throws
    func close() async
}

#if canImport(LiteRTLM)
/// Production actor runtime backed directly by `LiteRTLM.Engine` and `LiteRTLM.Conversation`.
public actor LiveLiteRTLMRuntime: GemmaInferenceRuntime {
    private var engine: Engine?
    private var conversation: Conversation?
    private var activeConfiguration: GemmaRuntimeConfiguration?

    public init() {}

    public func initialize(configuration: GemmaRuntimeConfiguration, systemPrompt: String) async throws {
        await close()

        let engineConfig = try EngineConfig(
            modelPath: configuration.modelPath,
            backend: Self.makeBackend(configuration.backend),
            visionBackend: Self.makeBackend(configuration.visionBackend),
            audioBackend: Self.makeBackend(configuration.audioBackend),
            cacheDir: configuration.cacheDir
        )
        let newEngine = Engine(engineConfig: engineConfig)
        try await newEngine.initialize()

        let newConversation = try await makeConversation(
            with: newEngine, configuration: configuration, systemPrompt: systemPrompt
        )
        self.engine = newEngine
        self.conversation = newConversation
        self.activeConfiguration = configuration
    }

    public func send(parts: [GemmaMessagePart]) async throws -> String {
        guard let conversation else { throw GemmaPlannerEngineError.runtimeUnavailable }
        let contents: [Content] = parts.map { part in
            switch part {
            case .image(let data): return .imageData(data)
            case .audio(let data): return .audioData(data)
            case .text(let value): return .text(value)
            }
        }
        let response = try await conversation.sendMessage(Message(contents: contents, role: .user))
        return response.toString
    }

    public func resetConversation(systemPrompt: String) async throws {
        guard let engine, let activeConfiguration else {
            throw GemmaPlannerEngineError.runtimeUnavailable
        }
        self.conversation = nil
        self.conversation = try await makeConversation(
            with: engine, configuration: activeConfiguration, systemPrompt: systemPrompt
        )
    }

    public func close() async {
        conversation = nil
        engine = nil
        activeConfiguration = nil
    }

    private static func makeBackend(_ kind: GemmaBackendKind) -> Backend {
        kind == .gpu ? .gpu : .cpu()
    }

    private func makeConversation(
        with engine: Engine,
        configuration: GemmaRuntimeConfiguration,
        systemPrompt: String
    ) async throws -> Conversation {
        let conversationConfig = ConversationConfig(
            systemMessage: Message(systemPrompt, role: .system),
            tools: GemmaToolCatalog.makeTools(),
            thinkingConfig: ThinkingConfig(enableThinking: configuration.enableThinking),
            automaticToolCalling: true
        )
        return try await engine.createConversation(with: conversationConfig)
    }
}
#endif

private final class MemoryWarningObserverBox: @unchecked Sendable {
    private let lock = NSLock()
    private var token: NSObjectProtocol?

    init() {}

    func startObserving(_ onWarning: @escaping @Sendable () -> Void) {
        #if canImport(UIKit)
        let createdToken = NotificationCenter.default.addObserver(
            forName: UIApplication.didReceiveMemoryWarningNotification,
            object: nil,
            queue: nil
        ) { _ in
            onWarning()
        }
        let previous = lock.withLock { () -> NSObjectProtocol? in
            let existing = token
            token = createdToken
            return existing
        }
        if let previous { NotificationCenter.default.removeObserver(previous) }
        #else
        _ = onWarning
        #endif
    }

    func invalidate() {
        let removed = lock.withLock { () -> NSObjectProtocol? in
            let existing = token
            token = nil
            return existing
        }
        if let removed { NotificationCenter.default.removeObserver(removed) }
    }

    deinit { invalidate() }
}

/// Off-main-actor inference orchestrator managing Gemma model loading, tool binding, and RAM guards.
public actor GemmaPlannerEngine {
    public let deviceCapabilities: GemmaDeviceCapabilities
    public private(set) var isSessionLoaded = false
    public private(set) var didFallbackToCPUVision = false
    public private(set) var memoryWarningCount = 0

    private let runtime: (any GemmaInferenceRuntime)?
    private let taskToolRegistry: GemmaTaskToolRegistry
    private let systemPrompt: String
    private let memoryObserver: MemoryWarningObserverBox?
    private var loadedModelPath: String?
    private var interruptedDuringActiveTurn = false

    public init(
        runtime: (any GemmaInferenceRuntime)? = nil,
        capabilities: GemmaDeviceCapabilities = .current,
        taskToolRegistry: GemmaTaskToolRegistry = .shared,
        observeMemoryWarnings: Bool = true
    ) {
        if let runtime {
            self.runtime = runtime
        } else {
            #if canImport(LiteRTLM)
            self.runtime = LiveLiteRTLMRuntime()
            #else
            self.runtime = nil
            #endif
        }
        self.deviceCapabilities = capabilities
        self.taskToolRegistry = taskToolRegistry
        self.systemPrompt = GemmaPlannerPromptBuilder.systemPrompt
        self.memoryObserver = observeMemoryWarnings ? MemoryWarningObserverBox() : nil

        if let memoryObserver {
            memoryObserver.startObserving { [weak self] in
                Task { await self?.handleMemoryWarning() }
            }
        }
    }

    deinit { memoryObserver?.invalidate() }

    /// Initializes the inference engine for `modelURL`, falling back to CPU vision on physical GPU failure.
    public func prepare(modelURL: URL) async throws {
        let canonicalPath = try Self.validatedCanonicalModelPath(for: modelURL)
        guard let runtime else { throw GemmaPlannerEngineError.runtimeUnavailable }
        if isSessionLoaded && loadedModelPath == canonicalPath { return }
        if isSessionLoaded { await releaseSession() }

        let primaryConfig = GemmaRuntimeConfiguration.resolve(
            modelPath: canonicalPath, isSimulator: deviceCapabilities.isSimulator, preferCPUForVision: false
        )
        do {
            try await runtime.initialize(configuration: primaryConfig, systemPrompt: systemPrompt)
            markLoaded(path: canonicalPath, usedCPUFallback: false)
        } catch {
            guard !deviceCapabilities.isSimulator else {
                clearLoadedState()
                throw GemmaPlannerEngineError.initializationFailed(error.localizedDescription)
            }
            let fallbackConfig = GemmaRuntimeConfiguration.resolve(
                modelPath: canonicalPath, isSimulator: false, preferCPUForVision: true
            )
            do {
                try await runtime.initialize(configuration: fallbackConfig, systemPrompt: systemPrompt)
                markLoaded(path: canonicalPath, usedCPUFallback: true)
            } catch let fallbackError {
                clearLoadedState()
                throw GemmaPlannerEngineError.initializationFailed(fallbackError.localizedDescription)
            }
        }
    }

    /// Sends a multimodal request through `runtime` while binding `taskStore` to `taskToolRegistry`.
    public func send(
        _ request: GemmaMultimodalRequest,
        modelURL: URL,
        taskStore: any GemmaTaskStoreServing
    ) async throws -> GemmaInferenceResponse {
        let parts = request.orderedParts()
        guard !parts.isEmpty else { throw GemmaPlannerEngineError.emptyRequest }
        let canonicalPath = try Self.validatedCanonicalModelPath(for: modelURL)
        if !isSessionLoaded || loadedModelPath != canonicalPath {
            try await prepare(modelURL: modelURL)
        }
        guard let runtime else { throw GemmaPlannerEngineError.runtimeUnavailable }

        interruptedDuringActiveTurn = false
        let replyText: String
        do {
            replyText = try await taskToolRegistry.withHandler(taskStore) {
                try await runtime.send(parts: parts)
            }
        } catch let engineError as GemmaPlannerEngineError {
            throw engineError
        } catch {
            throw GemmaPlannerEngineError.inferenceFailed(error.localizedDescription)
        }

        return GemmaInferenceResponse(
            replyText: replyText,
            usedCPUFallbackForVision: didFallbackToCPUVision,
            wasInterruptedByMemoryWarning: interruptedDuringActiveTurn
        )
    }

    /// Resets conversation history while keeping the underlying loaded model ready.
    public func resetConversation() async throws {
        guard let runtime, isSessionLoaded else { throw GemmaPlannerEngineError.runtimeUnavailable }
        do {
            try await runtime.resetConversation(systemPrompt: systemPrompt)
        } catch let engineError as GemmaPlannerEngineError {
            await releaseSession()
            throw engineError
        } catch {
            await releaseSession()
            throw GemmaPlannerEngineError.inferenceFailed(error.localizedDescription)
        }
    }

    /// Releases native runtime handles so memory can be reclaimed cleanly.
    public func releaseSession() async {
        await runtime?.close()
        isSessionLoaded = false
        loadedModelPath = nil
    }

    /// Responds to iOS low-memory warnings by incrementing count and releasing the runtime session.
    public func handleMemoryWarning() async {
        memoryWarningCount += 1
        interruptedDuringActiveTurn = true
        await releaseSession()
    }

    private static func validatedCanonicalModelPath(for modelURL: URL) throws -> String {
        guard modelURL.isFileURL else {
            throw GemmaPlannerEngineError.modelFileMissing(modelURL.absoluteString)
        }
        let canonicalURL = modelURL.standardizedFileURL.resolvingSymlinksInPath()
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: canonicalURL.path, isDirectory: &isDir),
              !isDir.boolValue else {
            throw GemmaPlannerEngineError.modelFileMissing(modelURL.path)
        }
        return canonicalURL.path
    }

    private func markLoaded(path: String, usedCPUFallback: Bool) {
        isSessionLoaded = true
        didFallbackToCPUVision = usedCPUFallback
        loadedModelPath = path
    }

    private func clearLoadedState() {
        isSessionLoaded = false
        didFallbackToCPUVision = false
        loadedModelPath = nil
    }
}
