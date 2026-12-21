#if canImport(CoreImage)
import CoreImage
#endif
import Foundation
#if canImport(MLX)
import MLX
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

#if canImport(MLXVLM) && canImport(MLXLMCommon)
/// Production actor runtime backed by `mlx-swift-lm` (`VLMModelFactory` and `ChatSession`).
public actor LiveMLXInferenceRuntime: NebliiInferenceRuntime {
    private static let gpuCacheLimitBytes = 32 * 1024 * 1024

    private var container: ModelContainer?
    private var session: ChatSession?
    private var activeConfiguration: NebliiRuntimeConfiguration?

    public init() {}

    public func initialize(configuration: NebliiRuntimeConfiguration, systemPrompt: String) async throws {
        await close()
        do {
            #if canImport(MLX)
            MLX.Memory.cacheLimit = Self.gpuCacheLimitBytes
            #endif
            let modelConfig = try await Self.makeModelConfiguration(from: configuration)
            let loaded = try await VLMModelFactory.shared.loadContainer(configuration: modelConfig)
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
        guard let session else { throw NebliiPlannerEngineError.runtimeUnavailable }
        var textSegments: [String] = []
        var images: [UserInput.Image] = []
        for part in parts {
            switch part {
            case .text(let value):
                textSegments.append(value)
            case .image(let data):
                #if canImport(CoreImage)
                if let ciImage = CIImage(data: data) {
                    images.append(.ciImage(ciImage))
                }
                #endif
            }
        }
        let prompt = textSegments.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !prompt.isEmpty || !images.isEmpty else {
            throw NebliiPlannerEngineError.emptyRequest
        }
        var output = ""
        let stream = session.streamResponse(to: prompt, images: images, videos: [])
        for try await chunk in stream {
            try Task.checkCancellation()
            output.append(chunk)
        }
        return output
    }

    public func resetConversation(systemPrompt: String) async throws {
        guard let container, let activeConfiguration else {
            throw NebliiPlannerEngineError.runtimeUnavailable
        }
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
            backend: activeConfiguration.backend,
            visionBackend: activeConfiguration.visionBackend,
            maxNumTokens: activeConfiguration.maxNumTokens,
            cacheDir: activeConfiguration.cacheDir,
            enableThinking: enableThinking
        )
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

    private static func makeModelConfiguration(
        from configuration: NebliiRuntimeConfiguration
    ) async throws -> MLXLMCommon.ModelConfiguration {
        let localURL = URL(fileURLWithPath: configuration.modelPath)
        let bundleDirectory = try await NebliiModelBundlePreparer.prepareLocalBundleDirectory(
            modelURL: localURL,
            modelIdentifier: configuration.modelIdentifier
        )
        return MLXLMCommon.ModelConfiguration(
            directory: bundleDirectory,
            extraEOSTokens: ["<|im_end|>"]
        )
    }

    private static func makeChatSession(
        container: ModelContainer,
        configuration: NebliiRuntimeConfiguration,
        systemPrompt: String
    ) -> ChatSession {
        ChatSession(
            container,
            instructions: systemPrompt,
            generateParameters: GenerateParameters(maxTokens: configuration.maxNumTokens),
            additionalContext: ["enable_thinking": configuration.enableThinking],
            tools: NebliiToolCatalog.makeMLXToolSpecs(),
            toolDispatch: { toolCall in
                try await NebliiToolCatalog.dispatchMLXToolCall(toolCall)
            }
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
