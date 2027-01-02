import Foundation
import Testing

@testable import LiviiApp

@Suite("MLX Model Registry & Decoupling")
struct LiviiModelRegistryTests {
    @Test("Default activeProfile uses fine-tuned Livii 4B v4.1 MLX 4-bit VLM with SHA-256")
    func defaultProfileMatchesLivii4Bv41() {
        let compact = LiviiModelRegistry.descriptor(for: .compact2B)
        let pro = LiviiModelRegistry.descriptor(for: .balanced4B)
        let expectedRepo = "qn37x/livii-qwen35-4b-v4-1-mlx-4bit"
        let expectedDigest = "ece8e0679938892a2e48e73c20edc74d1740e010c3df45c3f8295bfc9da13540"

        #expect(compact.huggingFaceRepo == expectedRepo)
        #expect(pro.huggingFaceRepo == expectedRepo)
        #expect(compact.modality == .vlm)
        #expect(pro.modality == .vlm)
        #expect(compact.processorPatch == .qwen3VL)
        #expect(compact.expectedSHA256 == expectedDigest)
        #expect(pro.expectedSHA256 == expectedDigest)
        #expect(compact.expectedApproximateBytes == 3_034_300_072)

        let stockCompact = LiviiModelRegistry.descriptor(for: .compact2B, profile: .qwen35)
        let stockPro = LiviiModelRegistry.descriptor(for: .balanced4B, profile: .qwen35)
        #expect(stockCompact.huggingFaceRepo == "mlx-community/Qwen3.5-2B-4bit")
        #expect(stockPro.huggingFaceRepo == "mlx-community/Qwen3.5-4B-4bit")
        #expect(stockCompact.localDirectoryName != stockPro.localDirectoryName)
    }

    @Test("Alternative text LLM profiles isolate disk paths and omit Qwen processor patch")
    func textLLMProfilesAreIsolated() {
        let llamaCompact = LiviiModelRegistry.descriptor(for: .compact2B, profile: .llama32)
        let qwenTextCompact = LiviiModelRegistry.descriptor(for: .compact2B, profile: .qwen3Text)
        let phi = LiviiModelRegistry.descriptor(for: .balanced4B, profile: .phi4Mini)

        #expect(llamaCompact.modality == .llm)
        #expect(!llamaCompact.modality.supportsVision)
        #expect(llamaCompact.processorPatch == nil)
        #expect(qwenTextCompact.processorPatch == nil)
        #expect(phi.modality == .llm)
        #expect(phi.processorPatch == nil)

        let dirs = Set([
            LiviiModelRegistry.descriptor(for: .compact2B, profile: .qwen35).localDirectoryName,
            llamaCompact.localDirectoryName,
            qwenTextCompact.localDirectoryName,
            phi.localDirectoryName
        ])
        #expect(dirs.count == 4)
    }

    @Test("Custom single-line profile resolves repo, URL, and sanitized local directory")
    func customProfileFactory() {
        let custom = LiviiModelProfile.custom(
            repo: "mlx-community/SmolLM3-3B-4bit",
            modality: .llm,
            approximateBytes: 1_800_000_000,
            sizeLabel: "1.8 GB"
        )
        let desc = LiviiModelRegistry.descriptor(for: .compact2B, profile: custom)
        #expect(desc.huggingFaceRepo == "mlx-community/SmolLM3-3B-4bit")
        #expect(desc.localDirectoryName == "livii-smollm3-3b-4bit")
        let expected = "https://huggingface.co/mlx-community/SmolLM3-3B-4bit/resolve/main/model.safetensors"
        #expect(desc.downloadURL.absoluteString == expected)
    }

    @Test("Thermal resource policy progressively tightens cache, tokens, and image size")
    func thermalBudgetScalesDownUnderPressure() {
        let baseCache = 32 * 1024 * 1024
        let baseTokens = 2048

        let nominal = LiviiInferenceResourcePolicy.budget(
            for: .nominal,
            baseCacheLimitBytes: baseCache,
            baseMaxTokens: baseTokens
        )
        let fair = LiviiInferenceResourcePolicy.budget(
            for: .fair,
            baseCacheLimitBytes: baseCache,
            baseMaxTokens: baseTokens
        )
        let serious = LiviiInferenceResourcePolicy.budget(
            for: .serious,
            baseCacheLimitBytes: baseCache,
            baseMaxTokens: baseTokens
        )
        let critical = LiviiInferenceResourcePolicy.budget(
            for: .critical,
            baseCacheLimitBytes: baseCache,
            baseMaxTokens: baseTokens
        )

        #expect(nominal.gpuCacheLimitBytes == baseCache)
        #expect(fair.gpuCacheLimitBytes < nominal.gpuCacheLimitBytes)
        #expect(serious.gpuCacheLimitBytes < fair.gpuCacheLimitBytes)
        #expect(critical.gpuCacheLimitBytes < serious.gpuCacheLimitBytes)
        #expect(critical.maxTokens == 384)
        #expect(nominal.maxImageLongEdge > fair.maxImageLongEdge)
        #expect(fair.maxImageLongEdge > serious.maxImageLongEdge)
        #expect(serious.maxImageLongEdge > critical.maxImageLongEdge)
        #expect(!nominal.shouldClearCacheAfterTurn)
        #expect(serious.shouldClearCacheAfterTurn)
        #expect(critical.shouldClearCacheAfterTurn)
    }

    @Test("Image downscaling preserves aspect ratio and avoids upscaling small inputs")
    func imageScalingPreservesAspectAndSkipsSmallImages() {
        let landscape = LiviiInferenceResourcePolicy.scaledDimensions(
            width: 4032,
            height: 3024,
            maxLongEdge: 768
        )
        #expect(abs(landscape.width - 768) < 0.01)
        #expect(abs(landscape.height - 576) < 0.01)

        let portrait = LiviiInferenceResourcePolicy.scaledDimensions(
            width: 1200,
            height: 2400,
            maxLongEdge: 512
        )
        #expect(abs(portrait.width - 256) < 0.01)
        #expect(abs(portrait.height - 512) < 0.01)

        let small = LiviiInferenceResourcePolicy.scaledDimensions(
            width: 400,
            height: 300,
            maxLongEdge: 768
        )
        #expect(small.width == 400)
        #expect(small.height == 300)
    }
}
