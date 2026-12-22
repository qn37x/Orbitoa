import Foundation

/// Execution modality supported by an on-device MLX model.
public enum NebliiModelModality: String, Codable, Equatable, Sendable {
    /// Vision-language model loaded via `MLXVLM.VLMModelFactory`.
    case vlm
    /// Text-only language model loaded via `MLXLLM.LLMModelFactory`.
    case llm

    public var supportsVision: Bool {
        self == .vlm
    }
}

/// Optional Hugging Face `preprocessor_config.json` patch needed only by specific VLM architectures.
public struct NebliiProcessorPatch: Equatable, Sendable {
    public let processorClass: String
    public let imageProcessorType: String

    public init(processorClass: String, imageProcessorType: String) {
        self.processorClass = processorClass
        self.imageProcessorType = imageProcessorType
    }

    public static let qwen3VL = NebliiProcessorPatch(
        processorClass: "Qwen3VLProcessor",
        imageProcessorType: "Qwen2VLImageProcessor"
    )
}

/// Self-contained specification for a single on-device MLX model (VLM or text LLM).
public struct NebliiModelDescriptor: Equatable, Sendable {
    public let id: String
    public let huggingFaceRepo: String
    public let modality: NebliiModelModality
    public let weightsFileName: String
    public let expectedApproximateBytes: Int64
    public let approximateSizeLabel: String
    public let supportsNativeToolCalling: Bool
    public let supportsThinkingToggle: Bool
    public let stripsThinkBlocks: Bool
    public let extraEOSTokens: Set<String>
    public let gpuCacheLimitBytes: Int
    public let defaultMaxTokens: Int
    public let processorPatch: NebliiProcessorPatch?

    public init(
        id: String,
        huggingFaceRepo: String,
        modality: NebliiModelModality,
        weightsFileName: String = "model.safetensors",
        expectedApproximateBytes: Int64,
        approximateSizeLabel: String,
        supportsNativeToolCalling: Bool = true,
        supportsThinkingToggle: Bool = false,
        stripsThinkBlocks: Bool = false,
        extraEOSTokens: Set<String> = ["<|im_end|>"],
        gpuCacheLimitBytes: Int = 24 * 1024 * 1024,
        defaultMaxTokens: Int = 2048,
        processorPatch: NebliiProcessorPatch? = nil
    ) {
        self.id = id
        self.huggingFaceRepo = huggingFaceRepo
        self.modality = modality
        self.weightsFileName = weightsFileName
        self.expectedApproximateBytes = expectedApproximateBytes
        self.approximateSizeLabel = approximateSizeLabel
        self.supportsNativeToolCalling = supportsNativeToolCalling
        self.supportsThinkingToggle = supportsThinkingToggle
        self.stripsThinkBlocks = stripsThinkBlocks
        self.extraEOSTokens = extraEOSTokens
        self.gpuCacheLimitBytes = max(8 * 1024 * 1024, gpuCacheLimitBytes)
        self.defaultMaxTokens = max(256, defaultMaxTokens)
        self.processorPatch = processorPatch
    }

    /// Isolated local storage folder name derived from `id` so switching models never collides on disk.
    public var localDirectoryName: String {
        let allowed = id.lowercased().map { char -> Character in
            (char.isLetter || char.isNumber || char == "-") ? char : "-"
        }
        let cleaned = String(allowed).trimmingCharacters(in: CharacterSet(charactersIn: "-"))
        return cleaned.isEmpty ? "neblii-mlx-model" : "neblii-\(cleaned)"
    }

    /// Direct Hugging Face download URL for the descriptor's primary weights file.
    public var downloadURL: URL {
        var components = URLComponents()
        components.scheme = "https"
        components.host = "huggingface.co"
        components.path = "/\(huggingFaceRepo)/resolve/main/\(weightsFileName)"
        return components.url ?? URL(fileURLWithPath: "/")
    }
}

/// Paired compact/pro model profile so Neblii scales cleanly across device RAM tiers.
public struct NebliiModelProfile: Equatable, Sendable {
    public let compact: NebliiModelDescriptor
    public let pro: NebliiModelDescriptor

    public init(compact: NebliiModelDescriptor, pro: NebliiModelDescriptor) {
        self.compact = compact
        self.pro = pro
    }

    public init(single: NebliiModelDescriptor) {
        self.compact = single
        self.pro = single
    }

    public func descriptor(for tier: NebliiModelTier) -> NebliiModelDescriptor {
        switch tier {
        case .compact2B: return compact
        case .pro4B: return pro
        }
    }
}

public extension NebliiModelProfile {
    /// Default multimodal Qwen 3.5 4-bit VLM profile (2B compact / 4B pro).
    static let qwen35 = NebliiModelProfile(
        compact: NebliiModelDescriptor(
            id: "qwen35-2b-4bit",
            huggingFaceRepo: "mlx-community/Qwen3.5-2B-4bit",
            modality: .vlm,
            expectedApproximateBytes: 1_600_000_000,
            approximateSizeLabel: "1.6 GB",
            supportsNativeToolCalling: true,
            supportsThinkingToggle: true,
            stripsThinkBlocks: true,
            extraEOSTokens: ["<|im_end|>"],
            gpuCacheLimitBytes: 24 * 1024 * 1024,
            processorPatch: .qwen3VL
        ),
        pro: NebliiModelDescriptor(
            id: "qwen35-4b-4bit",
            huggingFaceRepo: "mlx-community/Qwen3.5-4B-4bit",
            modality: .vlm,
            expectedApproximateBytes: 2_900_000_000,
            approximateSizeLabel: "2.9 GB",
            supportsNativeToolCalling: true,
            supportsThinkingToggle: true,
            stripsThinkBlocks: true,
            extraEOSTokens: ["<|im_end|>"],
            gpuCacheLimitBytes: 32 * 1024 * 1024,
            processorPatch: .qwen3VL
        )
    )

    /// Ultra-lightweight text-only Qwen 3 4-bit LLM profile for minimal RAM & thermal footprint.
    static let qwen3Text = NebliiModelProfile(
        compact: NebliiModelDescriptor(
            id: "qwen3-1.7b-4bit",
            huggingFaceRepo: "mlx-community/Qwen3-1.7B-4bit",
            modality: .llm,
            expectedApproximateBytes: 1_100_000_000,
            approximateSizeLabel: "1.1 GB",
            supportsNativeToolCalling: true,
            supportsThinkingToggle: true,
            stripsThinkBlocks: true,
            extraEOSTokens: ["<|im_end|>"],
            gpuCacheLimitBytes: 20 * 1024 * 1024
        ),
        pro: NebliiModelDescriptor(
            id: "qwen3-4b-4bit",
            huggingFaceRepo: "mlx-community/Qwen3-4B-4bit",
            modality: .llm,
            expectedApproximateBytes: 2_400_000_000,
            approximateSizeLabel: "2.4 GB",
            supportsNativeToolCalling: true,
            supportsThinkingToggle: true,
            stripsThinkBlocks: true,
            extraEOSTokens: ["<|im_end|>"],
            gpuCacheLimitBytes: 28 * 1024 * 1024
        )
    )

    /// Fast text-only Llama 3.2 Instruct 4-bit LLM profile (1B compact / 3B pro).
    static let llama32 = NebliiModelProfile(
        compact: NebliiModelDescriptor(
            id: "llama32-1b-4bit",
            huggingFaceRepo: "mlx-community/Llama-3.2-1B-Instruct-4bit",
            modality: .llm,
            expectedApproximateBytes: 750_000_000,
            approximateSizeLabel: "0.8 GB",
            supportsNativeToolCalling: true,
            supportsThinkingToggle: false,
            stripsThinkBlocks: false,
            extraEOSTokens: ["<|eot_id|>"],
            gpuCacheLimitBytes: 16 * 1024 * 1024
        ),
        pro: NebliiModelDescriptor(
            id: "llama32-3b-4bit",
            huggingFaceRepo: "mlx-community/Llama-3.2-3B-Instruct-4bit",
            modality: .llm,
            expectedApproximateBytes: 1_900_000_000,
            approximateSizeLabel: "1.9 GB",
            supportsNativeToolCalling: true,
            supportsThinkingToggle: false,
            stripsThinkBlocks: false,
            extraEOSTokens: ["<|eot_id|>"],
            gpuCacheLimitBytes: 24 * 1024 * 1024
        )
    )

    /// Compact Phi-4 Mini Instruct 4-bit LLM profile for fast structured reasoning.
    static let phi4Mini = NebliiModelProfile(
        single: NebliiModelDescriptor(
            id: "phi4-mini-4bit",
            huggingFaceRepo: "mlx-community/Phi-4-mini-instruct-4bit",
            modality: .llm,
            expectedApproximateBytes: 2_100_000_000,
            approximateSizeLabel: "2.1 GB",
            supportsNativeToolCalling: true,
            supportsThinkingToggle: false,
            stripsThinkBlocks: false,
            extraEOSTokens: ["<|end|>"],
            gpuCacheLimitBytes: 24 * 1024 * 1024
        )
    )

    /// Builds a custom single-line MLX profile for any `mlx-community` Hugging Face repository.
    static func custom(
        repo: String,
        modality: NebliiModelModality = .llm,
        approximateBytes: Int64 = 1_500_000_000,
        sizeLabel: String = "1.5 GB",
        supportsNativeToolCalling: Bool = true,
        supportsThinkingToggle: Bool = false
    ) -> NebliiModelProfile {
        let slug = repo.split(separator: "/").last.map(String.init) ?? repo
        let descriptor = NebliiModelDescriptor(
            id: slug.lowercased(),
            huggingFaceRepo: repo,
            modality: modality,
            expectedApproximateBytes: approximateBytes,
            approximateSizeLabel: sizeLabel,
            supportsNativeToolCalling: supportsNativeToolCalling,
            supportsThinkingToggle: supportsThinkingToggle,
            stripsThinkBlocks: supportsThinkingToggle,
            gpuCacheLimitBytes: 24 * 1024 * 1024
        )
        return NebliiModelProfile(single: descriptor)
    }
}

/// Single source of truth for Neblii's active on-device MLX model.
public enum NebliiModelRegistry: Sendable {
    /// Change this single line to swap Neblii's on-device MLX model
    /// (e.g., `.qwen35`, `.qwen3Text`, `.llama32`, `.phi4Mini`, or `.custom(...)`).
    public static let activeProfile: NebliiModelProfile = .qwen35

    /// Resolves the concrete `NebliiModelDescriptor` for `tier` using `profile`.
    public static func descriptor(
        for tier: NebliiModelTier,
        profile: NebliiModelProfile = activeProfile
    ) -> NebliiModelDescriptor {
        profile.descriptor(for: tier)
    }
}
