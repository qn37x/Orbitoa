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

public extension LiviiInferenceResourcePolicy {
    /// Minimum photo count that triggers chunked map-reduce vision analysis to preserve 512 px clarity without OOM.
    static let batchImageThreshold = 4
    /// Number of photos encoded per ephemeral vision batch on iPhone.
    static let maxImagesPerBatch = 2
    /// Target long edge (in pixels) for each photo inside a batched vision pass.
    static let batchImageLongEdge: Double = 512

    /// Returns true when the turn carries enough photos to require sequential two-image batches.
    static func shouldUseBatchedVision(imageCount: Int) -> Bool {
        imageCount >= batchImageThreshold
    }

    /// Splits raw image payloads into fixed-size batches for bounded Metal GPU memory usage.
    static func imageBatches(for images: [Data], batchSize: Int = maxImagesPerBatch) -> [[Data]] {
        let safeBatchSize = max(1, batchSize)
        guard !images.isEmpty else { return [] }
        var result: [[Data]] = []
        result.reserveCapacity((images.count + safeBatchSize - 1) / safeBatchSize)
        var start = 0
        while start < images.count {
            let end = min(start + safeBatchSize, images.count)
            result.append(Array(images[start..<end]))
            start = end
        }
        return result
    }

    /// Builds a focused extraction prompt for one 1-2 image batch during chunked visual analysis.
    static func buildBatchExtractionPrompt(
        batchIndex: Int,
        totalBatches: Int,
        imageCount: Int,
        userPrompt: String
    ) -> String {
        let trimmedGoal = userPrompt.trimmingCharacters(in: .whitespacesAndNewlines)
        let goalLine = trimmedGoal.isEmpty ? "Identify visible items, text, and actionable tasks." : trimmedGoal
        return """
        Batch \(batchIndex) of \(totalBatches) (\(imageCount) photo(s)).
        User request: \(goalLine)
        List concise, factual bullet points of every relevant object, area, visible text, or needed action \
        you observe in these photos. Use the same language as the user request. No preamble.
        """
    }

    /// Combines per-batch visual notes into a single text prompt for final planning in the main chat session.
    static func buildConsolidatedVisionPrompt(
        userPrompt: String,
        batchSummaries: [String],
        totalImages: Int
    ) -> String {
        let trimmedGoal = userPrompt.trimmingCharacters(in: .whitespacesAndNewlines)
        let summaryLines = batchSummaries.enumerated().map { index, summary in
            "Photo set \(index + 1):\n\(summary)"
        }.joined(separator: "\n\n")
        return """
        \(trimmedGoal)

        Visual observations extracted from \(totalImages) attached photos:
        \(summaryLines)

        Synthesize all observations above into a single clear, actionable response or plan in the user's language.
        """
    }
}

#if (canImport(MLXVLM) || canImport(MLXLLM)) && canImport(MLXLMCommon)
extension LiveMLXInferenceRuntime {
    private struct BatchVisionContext {
        let userPrompt: String
        let totalBatches: Int
        let container: ModelContainer
        let configuration: LiviiRuntimeConfiguration
        let budget: LiviiMemoryBudget
        let maxLongEdge: Double
    }

    func sendBatchedVisionTurn(
        prompt: String,
        imageDatas: [Data],
        budget: LiviiMemoryBudget
    ) async throws -> String {
        guard let container, let session, let activeConfiguration else {
            throw LiviiPlannerEngineError.runtimeUnavailable
        }
        let batches = LiviiInferenceResourcePolicy.imageBatches(for: imageDatas)
        let batchContext = BatchVisionContext(
            userPrompt: prompt,
            totalBatches: batches.count,
            container: container,
            configuration: activeConfiguration,
            budget: budget,
            maxLongEdge: min(budget.maxImageLongEdge, LiviiInferenceResourcePolicy.batchImageLongEdge)
        )
        var summaries: [String] = []
        summaries.reserveCapacity(batches.count)

        for (index, batch) in batches.enumerated() {
            try Task.checkCancellation()
            let summary = try await summarizeImageBatch(batch, batchIndex: index + 1, context: batchContext)
            if !summary.isEmpty {
                summaries.append(summary)
            }
        }

        guard !summaries.isEmpty else {
            throw LiviiPlannerEngineError.initializationFailed(
                "Unable to decode the attached photos for on-device analysis."
            )
        }

        let consolidatedPrompt = LiviiInferenceResourcePolicy.buildConsolidatedVisionPrompt(
            userPrompt: prompt,
            batchSummaries: summaries,
            totalImages: imageDatas.count
        )
        #if canImport(MLX)
        MLX.Memory.cacheLimit = budget.metalCacheLimitBytes
        MLX.Memory.clearCache()
        #endif
        var output = ""
        output.reserveCapacity(512)
        let stream = session.streamResponse(to: consolidatedPrompt, images: [], videos: [])
        for try await chunk in stream {
            try Task.checkCancellation()
            output.append(chunk)
        }
        #if canImport(MLX)
        MLX.Memory.clearCache()
        #endif
        return output
    }

    private func summarizeImageBatch(
        _ batch: [Data],
        batchIndex: Int,
        context: BatchVisionContext
    ) async throws -> String {
        #if canImport(MLX)
        MLX.Memory.cacheLimit = min(
            context.budget.metalCacheLimitBytes,
            LiviiInferenceResourcePolicy.multimodalCacheLimitCapBytes
        )
        MLX.Memory.clearCache()
        defer { MLX.Memory.clearCache() }
        #endif

        let batchImages = decodeBatchImages(batch, maxLongEdge: context.maxLongEdge, configuration: context.configuration)
        guard !batchImages.isEmpty else { return "" }

        let descriptor = context.configuration.modelDescriptor
        let additionalContext = LiviiToolCatalog.makeMLXAdditionalContext(for: descriptor)
        let ephemeral = ChatSession(
            context.container,
            instructions: "You extract accurate, concise visual observations from photos.",
            generateParameters: GenerateParameters(maxTokens: min(220, context.budget.maxTokens)),
            additionalContext: additionalContext
        )
        let extractionPrompt = LiviiInferenceResourcePolicy.buildBatchExtractionPrompt(
            batchIndex: batchIndex,
            totalBatches: context.totalBatches,
            imageCount: batchImages.count,
            userPrompt: context.userPrompt
        )
        var raw = ""
        raw.reserveCapacity(256)
        let stream = ephemeral.streamResponse(to: extractionPrompt, images: batchImages, videos: [])
        for try await chunk in stream {
            try Task.checkCancellation()
            raw.append(chunk)
        }
        return LiviiThoughtSanitizer.stripThoughtBlocks(from: raw)
    }

    static func decodeImages(
        _ rawImageDatas: [Data],
        maxLongEdge: Double,
        configuration: LiviiRuntimeConfiguration
    ) -> [UserInput.Image] {
        var images: [UserInput.Image] = []
        images.reserveCapacity(rawImageDatas.count)
        #if canImport(CoreImage)
        for data in rawImageDatas {
            let decoded: CIImage? = autoreleasepool {
                LiviiInferenceResourcePolicy.downscaledCIImage(from: data, maxLongEdge: maxLongEdge)
            }
            if let ciImage = decoded {
                images.append(.ciImage(ciImage))
            } else {
                LiviiEngineDiagnostics.logEngineFailure(
                    stage: "send.imageDecodeFailed",
                    configuration: configuration,
                    error: LiviiPlannerEngineError.initializationFailed(
                        "Failed to decode attached image data (\(data.count) bytes)."
                    )
                )
            }
        }
        #endif
        return images
    }

    private func decodeBatchImages(
        _ batch: [Data],
        maxLongEdge: Double,
        configuration: LiviiRuntimeConfiguration
    ) -> [UserInput.Image] {
        var result: [UserInput.Image] = []
        result.reserveCapacity(batch.count)
        #if canImport(CoreImage)
        for data in batch {
            let decoded: CIImage? = autoreleasepool {
                LiviiInferenceResourcePolicy.downscaledCIImage(from: data, maxLongEdge: maxLongEdge)
            }
            if let ciImage = decoded {
                result.append(.ciImage(ciImage))
            } else {
                LiviiEngineDiagnostics.logEngineFailure(
                    stage: "send.batchImageDecodeFailed",
                    configuration: configuration,
                    error: LiviiPlannerEngineError.initializationFailed(
                        "Failed to decode batched image data (\(data.count) bytes)."
                    )
                )
            }
        }
        #endif
        return result
    }
}
#endif
