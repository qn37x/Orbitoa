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
public protocol LiviiInferenceRuntime: Sendable {
    func initialize(configuration: LiviiRuntimeConfiguration, systemPrompt: String) async throws
    func send(parts: [LiviiMessagePart]) async throws -> String
    func resetConversation(systemPrompt: String) async throws
    func reconfigureConversation(systemPrompt: String, enableThinking: Bool) async throws
    func completeOneShot(systemPrompt: String, userPrompt: String, maxTokens: Int) async throws -> String
    func close() async
}

public extension LiviiInferenceRuntime {
    func reconfigureConversation(systemPrompt: String, enableThinking: Bool) async throws {
        try await resetConversation(systemPrompt: systemPrompt)
    }

    func completeOneShot(systemPrompt: String, userPrompt: String, maxTokens: Int) async throws -> String {
        _ = (systemPrompt, maxTokens)
        return try await send(parts: [.text(userPrompt)])
    }
}

/// Adaptive GPU memory, token, and vision resolution limits derived from device thermal state.
public struct LiviiThermalBudget: Equatable, Sendable {
    public let gpuCacheLimitBytes: Int
    public let maxTokens: Int
    public let maxImageLongEdge: Double
    public let shouldClearCacheAfterTurn: Bool

    public init(
        gpuCacheLimitBytes: Int,
        maxTokens: Int,
        maxImageLongEdge: Double,
        shouldClearCacheAfterTurn: Bool
    ) {
        self.gpuCacheLimitBytes = gpuCacheLimitBytes
        self.maxTokens = maxTokens
        self.maxImageLongEdge = maxImageLongEdge
        self.shouldClearCacheAfterTurn = shouldClearCacheAfterTurn
    }
}

/// Pure resource-management policy for thermal throttling and VLM image downscaling.
public enum LiviiInferenceResourcePolicy: Sendable {
    private static let minCacheBytes = 8 * 1024 * 1024
    private static let fairMinCacheBytes = 12 * 1024 * 1024
    public static let multimodalCacheLimitCapBytes = 16 * 1024 * 1024

    /// Caps per-image long edge progressively as more photos are sent in one turn to prevent iOS Jetsam OOM.
    public static func effectiveImageLongEdge(baseLongEdge: Double, imageCount: Int) -> Double {
        let safeBase = max(256, baseLongEdge)
        switch imageCount {
        case ...1: return safeBase
        case 2: return min(safeBase, 512)
        case 3...4: return min(safeBase, 384)
        default: return min(safeBase, 336)
        }
    }

    public static func budget(
        for thermalState: ProcessInfo.ThermalState,
        baseCacheLimitBytes: Int,
        baseMaxTokens: Int
    ) -> LiviiThermalBudget {
        let safeCache = max(minCacheBytes, baseCacheLimitBytes)
        let safeTokens = max(256, baseMaxTokens)
        switch thermalState {
        case .nominal:
            return LiviiThermalBudget(
                gpuCacheLimitBytes: safeCache,
                maxTokens: safeTokens,
                maxImageLongEdge: 768,
                shouldClearCacheAfterTurn: false
            )
        case .fair:
            return LiviiThermalBudget(
                gpuCacheLimitBytes: max(fairMinCacheBytes, (safeCache * 3) / 4),
                maxTokens: min(safeTokens, 1536),
                maxImageLongEdge: 640,
                shouldClearCacheAfterTurn: false
            )
        case .serious:
            return LiviiThermalBudget(
                gpuCacheLimitBytes: max(minCacheBytes, safeCache / 2),
                maxTokens: min(safeTokens, 768),
                maxImageLongEdge: 512,
                shouldClearCacheAfterTurn: true
            )
        case .critical:
            return LiviiThermalBudget(
                gpuCacheLimitBytes: minCacheBytes,
                maxTokens: min(safeTokens, 384),
                maxImageLongEdge: 384,
                shouldClearCacheAfterTurn: true
            )
        @unknown default:
            return LiviiThermalBudget(
                gpuCacheLimitBytes: max(fairMinCacheBytes, (safeCache * 3) / 4),
                maxTokens: min(safeTokens, 1024),
                maxImageLongEdge: 512,
                shouldClearCacheAfterTurn: true
            )
        }
    }

    /// Computes aspect-preserving target dimensions without upscaling smaller images.
    public static func scaledDimensions(
        width: Double,
        height: Double,
        maxLongEdge: Double
    ) -> (width: Double, height: Double) {
        guard width > 0, height > 0, maxLongEdge > 0 else {
            return (max(0, width), max(0, height))
        }
        let longEdge = max(width, height)
        guard longEdge > maxLongEdge else {
            return (width, height)
        }
        let scale = maxLongEdge / longEdge
        return (width * scale, height * scale)
    }

    #if canImport(CoreImage)
    /// Decodes image data respecting EXIF orientation and downscales oversized photos before VLM encoding.
    public static func downscaledCIImage(from data: Data, maxLongEdge: Double) -> CIImage? {
        guard let image = CIImage(data: data, options: [.applyOrientationProperty: true]) else {
            return nil
        }
        let extent = image.extent
        let longEdge = max(Double(extent.width), Double(extent.height))
        guard longEdge > 0, longEdge > maxLongEdge, maxLongEdge > 0 else {
            return image
        }
        let scale = maxLongEdge / longEdge
        let scaled: CIImage
        if let filter = CIFilter(name: "CILanczosScaleTransform") {
            filter.setValue(image, forKey: kCIInputImageKey)
            filter.setValue(scale, forKey: kCIInputScaleKey)
            filter.setValue(1.0, forKey: kCIInputAspectRatioKey)
            scaled = filter.outputImage ?? image.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        } else {
            scaled = image.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        }
        let origin = scaled.extent.origin
        if origin.x != 0 || origin.y != 0 {
            return scaled.transformed(by: CGAffineTransform(translationX: -origin.x, y: -origin.y))
        }
        return scaled
    }
    #endif
}

#if (canImport(MLXVLM) || canImport(MLXLLM)) && canImport(MLXLMCommon)
/// Production actor runtime backed by `mlx-swift-lm` supporting both VLM and text-only LLM models.
public actor LiveMLXInferenceRuntime: LiviiInferenceRuntime {
    var container: ModelContainer?
    var session: ChatSession?
    var activeConfiguration: LiviiRuntimeConfiguration?
    private let memoryWarningObserver = MemoryWarningObserverBox()
    private let foregroundGate = LiviiForegroundExecutionGate()

    public init() {}

    public func initialize(configuration: LiviiRuntimeConfiguration, systemPrompt: String) async throws {
        await close()
        do {
            let budget = Self.currentBudget(for: configuration)
            #if canImport(MLX)
            MLX.Memory.cacheLimit = budget.gpuCacheLimitBytes
            memoryWarningObserver.startObserving { MLX.Memory.clearCache() }
            #endif
            let modelConfig = try await Self.makeModelConfiguration(from: configuration)
            let loaded = try await Self.loadModelContainer(
                configuration: modelConfig,
                modality: configuration.modelDescriptor.modality
            )
            let chatSession = Self.makeChatSession(
                container: loaded,
                configuration: configuration,
                systemPrompt: systemPrompt,
                maxTokens: budget.maxTokens
            )
            self.container = loaded
            self.session = chatSession
            self.activeConfiguration = configuration
        } catch {
            await close()
            LiviiEngineDiagnostics.logEngineFailure(stage: "initialize", configuration: configuration, error: error)
            throw error
        }
    }

    public func send(parts: [LiviiMessagePart]) async throws -> String {
        guard let session, let activeConfiguration else {
            throw LiviiPlannerEngineError.runtimeUnavailable
        }
        let budget = Self.currentBudget(for: activeConfiguration)
        let supportsVision = activeConfiguration.modelDescriptor.modality.supportsVision
        var textSegments: [String] = []
        var rawImageDatas: [Data] = []
        for part in parts {
            switch part {
            case .text(let value): textSegments.append(value)
            case .image(let data) where supportsVision: rawImageDatas.append(data)
            case .image: break
            }
        }
        let prompt = textSegments.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !prompt.isEmpty || !rawImageDatas.isEmpty else {
            throw LiviiPlannerEngineError.emptyRequest
        }
        if LiviiInferenceResourcePolicy.shouldUseBatchedVision(imageCount: rawImageDatas.count) {
            return try await sendBatchedVisionTurn(prompt: prompt, imageDatas: rawImageDatas, budget: budget)
        }

        let effectiveLongEdge = LiviiInferenceResourcePolicy.effectiveImageLongEdge(
            baseLongEdge: budget.maxImageLongEdge,
            imageCount: rawImageDatas.count
        )
        #if canImport(MLX)
        MLX.Memory.cacheLimit = rawImageDatas.isEmpty
            ? budget.gpuCacheLimitBytes
            : min(budget.gpuCacheLimitBytes, LiviiInferenceResourcePolicy.multimodalCacheLimitCapBytes)
        if !rawImageDatas.isEmpty { MLX.Memory.clearCache() }
        #endif

        var images: [UserInput.Image] = []
        images.reserveCapacity(rawImageDatas.count)
        #if canImport(CoreImage)
        for data in rawImageDatas {
            let decoded: CIImage? = autoreleasepool {
                LiviiInferenceResourcePolicy.downscaledCIImage(from: data, maxLongEdge: effectiveLongEdge)
            }
            if let ciImage = decoded {
                images.append(.ciImage(ciImage))
            } else {
                LiviiEngineDiagnostics.logEngineFailure(
                    stage: "send.imageDecodeFailed",
                    configuration: activeConfiguration,
                    error: LiviiPlannerEngineError.initializationFailed(
                        "Failed to decode attached image data (\(data.count) bytes)."
                    )
                )
            }
        }
        #endif
        guard !prompt.isEmpty || !images.isEmpty else {
            throw LiviiPlannerEngineError.emptyRequest
        }

        let hadImages = !images.isEmpty
        defer {
            if hadImages || budget.shouldClearCacheAfterTurn {
                #if canImport(MLX)
                MLX.Memory.clearCache()
                #endif
            }
        }
        var output = ""
        output.reserveCapacity(512)
        try await foregroundGate.waitUntilForeground()
        let stream = session.streamResponse(to: prompt, images: images, videos: [])
        for try await chunk in stream {
            try await foregroundGate.waitUntilForeground()
            output.append(chunk)
        }
        return output
    }

    public func resetConversation(systemPrompt: String) async throws {
        guard let container, let activeConfiguration else {
            throw LiviiPlannerEngineError.runtimeUnavailable
        }
        let budget = Self.currentBudget(for: activeConfiguration)
        self.session = nil
        #if canImport(MLX)
        MLX.Memory.cacheLimit = budget.gpuCacheLimitBytes
        MLX.Memory.clearCache()
        #endif
        self.session = Self.makeChatSession(
            container: container,
            configuration: activeConfiguration,
            systemPrompt: systemPrompt,
            maxTokens: budget.maxTokens
        )
    }

    public func reconfigureConversation(systemPrompt: String, enableThinking: Bool) async throws {
        guard let container, let activeConfiguration else {
            throw LiviiPlannerEngineError.runtimeUnavailable
        }
        let updated = LiviiRuntimeConfiguration(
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
        let budget = Self.currentBudget(for: updated)
        self.session = nil
        #if canImport(MLX)
        MLX.Memory.cacheLimit = budget.gpuCacheLimitBytes
        MLX.Memory.clearCache()
        #endif
        self.session = Self.makeChatSession(
            container: container,
            configuration: updated,
            systemPrompt: systemPrompt,
            maxTokens: budget.maxTokens
        )
        self.activeConfiguration = updated
    }

    public func completeOneShot(
        systemPrompt: String,
        userPrompt: String,
        maxTokens: Int
    ) async throws -> String {
        guard let container, let activeConfiguration else {
            throw LiviiPlannerEngineError.runtimeUnavailable
        }
        let trimmedPrompt = userPrompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedPrompt.isEmpty else { throw LiviiPlannerEngineError.emptyRequest }

        let budget = Self.currentBudget(for: activeConfiguration)
        #if canImport(MLX)
        MLX.Memory.cacheLimit = budget.gpuCacheLimitBytes
        #endif
        let tokenCap = max(64, min(maxTokens, budget.maxTokens))
        let descriptor = activeConfiguration.modelDescriptor
        let additionalContext: [String: any Sendable]? = descriptor.supportsThinkingToggle
            ? ["enable_thinking": false]
            : nil
        let ephemeralSession = ChatSession(
            container,
            instructions: systemPrompt,
            generateParameters: GenerateParameters(maxTokens: tokenCap),
            additionalContext: additionalContext
        )
        var output = ""
        output.reserveCapacity(256)
        try await foregroundGate.waitUntilForeground()
        let stream = ephemeralSession.streamResponse(to: trimmedPrompt, images: [], videos: [])
        for try await chunk in stream {
            try await foregroundGate.waitUntilForeground()
            output.append(chunk)
        }
        if budget.shouldClearCacheAfterTurn {
            #if canImport(MLX)
            MLX.Memory.clearCache()
            #endif
        }
        return output
    }

    public func close() async {
        memoryWarningObserver.invalidate()
        session = nil
        container = nil
        activeConfiguration = nil
        #if canImport(MLX)
        MLX.Memory.clearCache()
        #endif
    }

    private static func currentBudget(for configuration: LiviiRuntimeConfiguration) -> LiviiThermalBudget {
        LiviiInferenceResourcePolicy.budget(
            for: ProcessInfo.processInfo.thermalState,
            baseCacheLimitBytes: configuration.modelDescriptor.gpuCacheLimitBytes,
            baseMaxTokens: configuration.maxNumTokens
        )
    }

    private static func loadModelContainer(
        configuration: MLXLMCommon.ModelConfiguration,
        modality: LiviiModelModality
    ) async throws -> ModelContainer {
        switch modality {
        case .vlm:
            #if canImport(MLXVLM)
            return try await VLMModelFactory.shared.loadContainer(configuration: configuration)
            #else
            throw LiviiPlannerEngineError.runtimeUnavailable
            #endif
        case .llm:
            #if canImport(MLXLLM)
            return try await LLMModelFactory.shared.loadContainer(configuration: configuration)
            #elseif canImport(MLXVLM)
            return try await VLMModelFactory.shared.loadContainer(configuration: configuration)
            #else
            throw LiviiPlannerEngineError.runtimeUnavailable
            #endif
        }
    }

    private static func makeModelConfiguration(
        from configuration: LiviiRuntimeConfiguration
    ) async throws -> MLXLMCommon.ModelConfiguration {
        let localURL = URL(fileURLWithPath: configuration.modelPath)
        let descriptor = configuration.modelDescriptor
        let bundleDirectory = try await LiviiModelBundlePreparer.prepareLocalBundleDirectory(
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
        configuration: LiviiRuntimeConfiguration,
        systemPrompt: String,
        maxTokens: Int
    ) -> ChatSession {
        let descriptor = configuration.modelDescriptor
        let additionalContext: [String: any Sendable]? = descriptor.supportsThinkingToggle
            ? ["enable_thinking": configuration.enableThinking]
            : nil
        if descriptor.supportsNativeToolCalling {
            return ChatSession(
                container,
                instructions: systemPrompt,
                generateParameters: GenerateParameters(maxTokens: maxTokens),
                additionalContext: additionalContext,
                tools: LiviiToolCatalog.makeMLXToolSpecs(),
                toolDispatch: { toolCall in
                    try await LiviiToolCatalog.dispatchMLXToolCall(toolCall)
                }
            )
        }
        return ChatSession(
            container,
            instructions: systemPrompt,
            generateParameters: GenerateParameters(maxTokens: maxTokens),
            additionalContext: additionalContext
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
