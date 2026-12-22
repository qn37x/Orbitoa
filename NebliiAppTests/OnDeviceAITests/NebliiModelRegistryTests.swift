import Foundation
@testable import NebliiApp
import Testing

@Suite("MLX Model Registry & Decoupling")
struct NebliiModelRegistryTests {
    @Test("Default activeProfile preserves Qwen 3.5 VLM repos and processor patch")
    func defaultProfileMatchesQwen35() {
        let compact = NebliiModelRegistry.descriptor(for: .compact2B)
        let pro = NebliiModelRegistry.descriptor(for: .pro4B)

        #expect(compact.huggingFaceRepo == "mlx-community/Qwen3.5-2B-4bit")
        #expect(pro.huggingFaceRepo == "mlx-community/Qwen3.5-4B-4bit")
        #expect(compact.modality == .vlm)
        #expect(pro.modality == .vlm)
        #expect(compact.processorPatch == .qwen3VL)
        #expect(compact.localDirectoryName != pro.localDirectoryName)
    }

    @Test("Alternative text LLM profiles isolate disk paths and omit Qwen processor patch")
    func textLLMProfilesAreIsolated() {
        let llamaCompact = NebliiModelRegistry.descriptor(for: .compact2B, profile: .llama32)
        let qwenTextCompact = NebliiModelRegistry.descriptor(for: .compact2B, profile: .qwen3Text)
        let phi = NebliiModelRegistry.descriptor(for: .pro4B, profile: .phi4Mini)

        #expect(llamaCompact.modality == .llm)
        #expect(!llamaCompact.modality.supportsVision)
        #expect(llamaCompact.processorPatch == nil)
        #expect(qwenTextCompact.processorPatch == nil)
        #expect(phi.modality == .llm)
        #expect(phi.processorPatch == nil)

        let dirs = Set([
            NebliiModelRegistry.descriptor(for: .compact2B, profile: .qwen35).localDirectoryName,
            llamaCompact.localDirectoryName,
            qwenTextCompact.localDirectoryName,
            phi.localDirectoryName
        ])
        #expect(dirs.count == 4)
    }

    @Test("Custom single-line profile resolves repo, URL, and sanitized local directory")
    func customProfileFactory() {
        let custom = NebliiModelProfile.custom(
            repo: "mlx-community/SmolLM3-3B-4bit",
            modality: .llm,
            approximateBytes: 1_800_000_000,
            sizeLabel: "1.8 GB"
        )
        let desc = NebliiModelRegistry.descriptor(for: .compact2B, profile: custom)
        #expect(desc.huggingFaceRepo == "mlx-community/SmolLM3-3B-4bit")
        #expect(desc.localDirectoryName == "neblii-smollm3-3b-4bit")
        let expected = "https://huggingface.co/mlx-community/SmolLM3-3B-4bit/resolve/main/model.safetensors"
        #expect(desc.downloadURL.absoluteString == expected)
    }
}
