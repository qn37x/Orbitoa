import Foundation
#if canImport(UIKit)
import UIKit
#endif

#if canImport(LiteRTLM)
@preconcurrency import LiteRTLM
#endif

/// Abstraction over `LiteRTLM` engine & conversation lifecycle for deterministic unit testing.
public protocol GemmaInferenceRuntime: Sendable {
    func initialize(configuration: GemmaRuntimeConfiguration, systemPrompt: String) async throws
    func send(parts: [GemmaMessagePart]) async throws -> String
    func resetConversation(systemPrompt: String) async throws
    func reconfigureConversation(systemPrompt: String, enableThinking: Bool) async throws
    func reconfigureConversation(systemPrompt: String, enableThinking: Bool, includeTools: Bool) async throws
    func close() async
}

public extension GemmaInferenceRuntime {
    func reconfigureConversation(systemPrompt: String, enableThinking: Bool) async throws {
        try await resetConversation(systemPrompt: systemPrompt)
    }

    func reconfigureConversation(
        systemPrompt: String, enableThinking: Bool, includeTools: Bool
    ) async throws {
        _ = includeTools
        try await reconfigureConversation(systemPrompt: systemPrompt, enableThinking: enableThinking)
    }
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
        do {
            let engineConfig = try EngineConfig(
                modelPath: configuration.modelPath, backend: Self.makeBackend(configuration.backend),
                visionBackend: Self.makeBackend(configuration.visionBackend),
                audioBackend: Self.makeBackend(configuration.audioBackend),
                maxNumTokens: configuration.maxNumTokens, cacheDir: configuration.cacheDir
            )
            let newEngine = Engine(engineConfig: engineConfig)
            try await newEngine.initialize()
            let conv = try await makeConversation(with: newEngine, configuration: configuration, systemPrompt: systemPrompt)
            self.engine = newEngine; self.conversation = conv; self.activeConfiguration = configuration
        } catch {
            await close()
            OrbitoaEngineDiagnostics.logEngineFailure(stage: "initialize", configuration: configuration, error: error)
            throw error
        }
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
        return try await conversation.sendMessage(Message(contents: contents, role: .user)).toString
    }

    public func resetConversation(systemPrompt: String) async throws {
        guard let engine, let activeConfiguration else { throw GemmaPlannerEngineError.runtimeUnavailable }
        let replacement = try await makeConversation(
            with: engine, configuration: activeConfiguration, systemPrompt: systemPrompt
        )
        self.conversation = replacement
    }

    public func reconfigureConversation(systemPrompt: String, enableThinking: Bool) async throws {
        try await reconfigureConversation(
            systemPrompt: systemPrompt, enableThinking: enableThinking, includeTools: true
        )
    }

    public func reconfigureConversation(
        systemPrompt: String, enableThinking: Bool, includeTools: Bool
    ) async throws {
        guard let engine, let activeConfiguration else { throw GemmaPlannerEngineError.runtimeUnavailable }
        let updated = GemmaRuntimeConfiguration(
            modelPath: activeConfiguration.modelPath, backend: activeConfiguration.backend,
            visionBackend: activeConfiguration.visionBackend, audioBackend: activeConfiguration.audioBackend,
            maxNumTokens: activeConfiguration.maxNumTokens, cacheDir: activeConfiguration.cacheDir,
            enableThinking: enableThinking
        )
        let replacement = try await makeConversation(
            with: engine, configuration: updated, systemPrompt: systemPrompt, includeTools: includeTools
        )
        self.conversation = replacement
        self.activeConfiguration = updated
    }

    public func close() async { conversation = nil; engine = nil; activeConfiguration = nil }
    private static func makeBackend(_ kind: GemmaBackendKind) -> Backend { kind == .gpu ? .gpu : .cpu() }

    private func makeConversation(
        with engine: Engine,
        configuration: GemmaRuntimeConfiguration,
        systemPrompt: String,
        includeTools: Bool = true
    ) async throws -> Conversation {
        let config = ConversationConfig(
            systemMessage: Message(systemPrompt, role: .system),
            tools: includeTools ? GemmaToolCatalog.makeTools() : [],
            thinkingConfig: ThinkingConfig(enableThinking: configuration.enableThinking),
            automaticToolCalling: includeTools
        )
        return try await engine.createConversation(with: config)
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
