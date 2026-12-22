#if canImport(CoreImage)
import CoreImage
#endif
import Foundation
#if canImport(MLX)
import MLX
#endif
#if canImport(MLXLLM)
import MLXLLM
#endif
#if canImport(MLXLMCommon)
import MLXLMCommon
#endif
#if canImport(MLXVLM)
import MLXVLM
#endif
#if canImport(UIKit)
import UIKit
#endif

/// Abstraction over on-device MLX model & chat session lifecycle for deterministic unit testing.
public protocol NebliiInferenceRuntime: Sendable {
    func initialize(configuration: NebliiRuntimeConfiguration, systemPrompt: String) async throws
    func send(parts: [NebliiMessagePart]) async throws -> String
    func resetConversation(systemPrompt: String) async throws
    func reconfigureConversation(systemPrompt: String, enableThinking: Bool) async throws
    func close() async
}

public extension NebliiInferenceRuntime {
    func reconfigureConversation(systemPrompt: String, enableThinking: Bool) async throws {
        try await resetConversation(systemPrompt: systemPrompt)
    }
}

#if (canImport(MLXVLM) || canImport(MLXLLM)) && canImport(MLXLMCommon)
/// Production actor runtime backed by `mlx-swift-lm` supporting both VLM and text-only LLM models.
public actor LiveMLXInferenceRuntime: NebliiInferenceRuntime {
    private var container: ModelContainer?
    private var session: ChatSession?
    private var activeConfiguration: NebliiRuntimeConfiguration?

    public init() {}

    public func initialize(configuration: NebliiRuntimeConfiguration, systemPrompt: String) async throws {
        await close()
        do {
            #if canImport(MLX)
            MLX.Memory.cacheLimit = configuration.modelDescriptor.gpuCacheLimitBytes
            #endif
            let modelConfig = try await Self.makeModelConfiguration(from: configuration)
            let loaded = try await Self.loadModelContainer(
                configuration: modelConfig,
                modality: configuration.modelDescriptor.modality
            )
            let chatSession = Self.makeChatSession(
                container: loaded,
                configuration: configuration,
                systemPrompt: systemPrompt
            )
            self.container = loaded
            self.session = chatSession
            self.activeConfiguration = configuration
        } catch {
            await close()
            NebliiEngineDiagnostics.logEngineFailure(stage: "initialize", configuration: configuration, error: error)
            throw error
        }
    }

    public func send(parts: [NebliiMessagePart]) async throws -> String {
        guard let session, let activeConfiguration else {
            throw NebliiPlannerEngineError.runtimeUnavailable
        }
        let supportsVision = activeConfiguration.modelDescriptor.modality.supportsVision
        var textSegments: [String] = []
        var images: [UserInput.Image] = []
        textSegments.reserveCapacity(parts.count)
        images.reserveCapacity(supportsVision ? parts.count : 0)

        for part in parts {
            switch part {
            case .text(let value):
                textSegments.append(value)
            case .image(let data):
                guard supportsVision else {
                    NebliiEngineDiagnostics.logEngineFailure(
                        stage: "send.visionSkipped",
                        configuration: activeConfiguration,
                        error: NebliiPlannerEngineError.initializationFailed(
                            "Active text-only model skipped attached image input."
                        )
                    )
                    continue
                }
                #if canImport(CoreImage)
                if let ciImage = CIImage(data: data) {
                    images.append(.ciImage(ciImage))
                } else {
                    NebliiEngineDiagnostics.logEngineFailure(
                        stage: "send.imageDecodeFailed",
                        configuration: activeConfiguration,
                        error: NebliiPlannerEngineError.initializationFailed(
                            "Failed to decode attached image data (\(data.count) bytes)."
                        )
                    )
                }
                #endif
            }
        }

        let prompt = textSegments.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !prompt.isEmpty || !images.isEmpty else {
            throw NebliiPlannerEngineError.emptyRequest
        }

        let hadImages = !images.isEmpty
        var output = ""
        output.reserveCapacity(512)
        let stream = session.streamResponse(to: prompt, images: images, videos: [])
        for try await chunk in stream {
            try Task.checkCancellation()
            output.append(chunk)
        }
        if hadImages {
            #if canImport(MLX)
            MLX.Memory.clearCache()
            #endif
        }
        return output
    }

    public func resetConversation(systemPrompt: String) async throws {
        guard let container, let activeConfiguration else {
            throw NebliiPlannerEngineError.runtimeUnavailable
        }
        self.session = nil
        #if canImport(MLX)
        MLX.Memory.clearCache()
        #endif
        self.session = Self.makeChatSession(
            container: container,
            configuration: activeConfiguration,
            systemPrompt: systemPrompt
        )
    }

    public func reconfigureConversation(systemPrompt: String, enableThinking: Bool) async throws {
        guard let container, let activeConfiguration else {
            throw NebliiPlannerEngineError.runtimeUnavailable
        }
        let updated = NebliiRuntimeConfiguration(
            modelPath: activeConfiguration.modelPath,
            modelIdentifier: activeConfiguration.modelIdentifier,
            tier: activeConfiguration.tier,
            modelDescriptor: activeConfiguration.modelDescriptor,
            backend: activeConfiguration.backend,
            visionBackend: activeConfiguration.visionBackend,
            maxNumTokens: activeConfiguration.maxNumTokens,
            cacheDir: activeConfiguration.cacheDir,
            enableThinking: enableThinking
        )
        self.session = nil
        #if canImport(MLX)
        MLX.Memory.clearCache()
        #endif
        self.session = Self.makeChatSession(
            container: container,
            configuration: updated,
            systemPrompt: systemPrompt
        )
        self.activeConfiguration = updated
    }

    public func close() async {
        session = nil
        container = nil
        activeConfiguration = nil
        #if canImport(MLX)
        MLX.Memory.clearCache()
        #endif
    }

    private static func loadModelContainer(
        configuration: MLXLMCommon.ModelConfiguration,
        modality: NebliiModelModality
    ) async throws -> ModelContainer {
        switch modality {
        case .vlm:
            #if canImport(MLXVLM)
            return try await VLMModelFactory.shared.loadContainer(configuration: configuration)
            #else
            throw NebliiPlannerEngineError.runtimeUnavailable
            #endif
        case .llm:
            #if canImport(MLXLLM)
            return try await LLMModelFactory.shared.loadContainer(configuration: configuration)
            #elseif canImport(MLXVLM)
            return try await VLMModelFactory.shared.loadContainer(configuration: configuration)
            #else
            throw NebliiPlannerEngineError.runtimeUnavailable
            #endif
        }
    }

    private static func makeModelConfiguration(
        from configuration: NebliiRuntimeConfiguration
    ) async throws -> MLXLMCommon.ModelConfiguration {
        let localURL = URL(fileURLWithPath: configuration.modelPath)
        let descriptor = configuration.modelDescriptor
        let bundleDirectory = try await NebliiModelBundlePreparer.prepareLocalBundleDirectory(
            modelURL: localURL,
            modelIdentifier: configuration.modelIdentifier,
            descriptor: descriptor
        )
        return MLXLMCommon.ModelConfiguration(
            directory: bundleDirectory,
            extraEOSTokens: descriptor.extraEOSTokens
        )
    }

    private static func makeChatSession(
        container: ModelContainer,
        configuration: NebliiRuntimeConfiguration,
        systemPrompt: String
    ) -> ChatSession {
        let descriptor = configuration.modelDescriptor
        let additionalContext: [String: any Sendable]? = descriptor.supportsThinkingToggle
            ? ["enable_thinking": configuration.enableThinking]
            : nil
        let tools = descriptor.supportsNativeToolCalling ? NebliiToolCatalog.makeMLXToolSpecs() : nil
        return ChatSession(
            container,
            instructions: systemPrompt,
            generateParameters: GenerateParameters(maxTokens: configuration.maxNumTokens),
            additionalContext: additionalContext,
            tools: tools,
            toolDispatch: descriptor.supportsNativeToolCalling
                ? { toolCall in try await NebliiToolCatalog.dispatchMLXToolCall(toolCall) }
                : nil
        )
    }
}
#endif

final class MemoryWarningObserverBox: @unchecked Sendable {
    private let lock = NSLock()
    private var token: NSObjectProtocol?

    init() {}

    func startObserving(_ onWarning: @escaping @Sendable () -> Void) {
        #if canImport(UIKit)
        let created = NotificationCenter.default.addObserver(
            forName: UIApplication.didReceiveMemoryWarningNotification, object: nil, queue: nil
        ) { _ in onWarning() }
        let previous = lock.withLock { let existing = token; token = created; return existing }
        if let previous { NotificationCenter.default.removeObserver(previous) }
        #else
        _ = onWarning
        #endif
    }

    func invalidate() {
        let removed = lock.withLock { let existing = token; token = nil; return existing }
        if let removed { NotificationCenter.default.removeObserver(removed) }
    }

    deinit { invalidate() }
}
