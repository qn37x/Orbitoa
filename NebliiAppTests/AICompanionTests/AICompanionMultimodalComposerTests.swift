#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation
#if canImport(ImageIO)
import ImageIO
#endif
import SwiftData
import SwiftUI
#if canImport(UniformTypeIdentifiers)
import UniformTypeIdentifiers
#endif
import XCTest

@testable import NebliiApp

private final class ComposerMockTransport: ModelDownloadTransport, @unchecked Sendable {
    func startDownload(
        from sourceURL: URL,
        resumeData: Data?,
        destinationURL: URL,
        onEvent: @escaping @Sendable (ModelDownloadEvent) -> Void
    ) {}
    func pauseDownload(completion: @escaping @Sendable (Data?) -> Void) { completion(nil) }
    func cancelDownload() {}
}

private actor SuspendingMockRuntime: NebliiInferenceRuntime {
    private(set) var receivedParts: [[NebliiMessagePart]] = []
    private var sendContinuation: CheckedContinuation<String, Error>?
    private var arrivedContinuation: CheckedContinuation<Void, Never>?
    private var hasArrived = false
    var shouldSuspend = false
    var replyText = "Done!"

    func setShouldSuspend(_ suspend: Bool) {
        shouldSuspend = suspend
    }

    func waitUntilSendStarts() async {
        if hasArrived { return }
        await withCheckedContinuation { continuation in
            arrivedContinuation = continuation
        }
    }

    func resumeSend(with text: String = "Done!") {
        sendContinuation?.resume(returning: text)
        sendContinuation = nil
    }

    func initialize(configuration: NebliiRuntimeConfiguration, systemPrompt: String) async throws {}

    func send(parts: [NebliiMessagePart]) async throws -> String {
        receivedParts.append(parts)
        hasArrived = true
        arrivedContinuation?.resume()
        arrivedContinuation = nil
        if shouldSuspend {
            return try await withCheckedThrowingContinuation { continuation in
                sendContinuation = continuation
            }
        }
        return replyText
    }

    func resetConversation(systemPrompt: String) async throws {}
    func close() async {}
}

final class AICompanionMultimodalComposerTests: XCTestCase {
    @MainActor
    private func makeReadyService(
        runtime: SuspendingMockRuntime
    ) throws -> NebliiCompanionService {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("neblii-composer-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: dir) }
        try Data([0x4E, 0x42, 0x4C, 0x49]).write(
            to: ModelStorageLocator.modelFileURL(tier: .compact2B, baseDirectory: dir)
        )

        let caps = NebliiDeviceCapabilities(physicalMemoryBytes: 8 * 1024 * 1024 * 1024, isSimulator: false)
        let engine = NebliiPlannerEngine(
            runtime: runtime,
            capabilities: caps,
            taskToolRegistry: NebliiTaskToolRegistry(),
            observeMemoryWarnings: false,
            minimumModelBytes: 1
        )
        return NebliiCompanionService(
            downloadManager: NebliiModelDownloadManager(
                tier: .compact2B,
                baseDirectory: dir,
                transport: ComposerMockTransport(),
                minimumValidModelBytes: 1
            ),
            engine: engine,
            deviceCapabilities: caps
        )
    }

    #if canImport(CoreGraphics) && canImport(ImageIO) && canImport(UniformTypeIdentifiers)
    private func makeSamplePNG(width: Int = 120, height: Int = 80) throws -> Data {
        let ctx = try XCTUnwrap(
            CGContext(
                data: nil,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: width * 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )
        )
        ctx.setFillColor(red: 0.3, green: 0.5, blue: 0.9, alpha: 1.0)
        ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let data = NSMutableData()
        let dest = try XCTUnwrap(CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(dest, try XCTUnwrap(ctx.makeImage()), nil)
        XCTAssertTrue(CGImageDestinationFinalize(dest))
        return data as Data
    }

    @MainActor
    func testAttachTwelveImagesRespectsCapAndRemovesIndividualItem() async throws {
        let runtime = SuspendingMockRuntime()
        let service = try makeReadyService(runtime: runtime)
        let sample = try makeSamplePNG()
        let batch = Array(repeating: sample, count: 14)

        await service.attachImages(batch)
        XCTAssertEqual(service.attachedImages.count, NebliiCompanionService.maxAttachedImages)
        XCTAssertEqual(service.attachedImages.count, 12)
        XCTAssertEqual(service.remainingImageCapacity, 0)
        XCTAssertTrue(service.hasPendingMedia)
        XCTAssertFalse(service.attachedImages[0].thumbnailData.isEmpty)

        let targetID = service.attachedImages[3].id
        service.removeAttachedImage(id: targetID)
        XCTAssertEqual(service.attachedImages.count, 11)
        XCTAssertFalse(service.attachedImages.contains { $0.id == targetID })
        XCTAssertEqual(service.remainingImageCapacity, 1)

        await service.attachImage(rawData: sample)
        XCTAssertEqual(service.attachedImages.count, 12)
    }
    #endif

    @MainActor
    func testSendClearsPendingImagesImmediatelyBeforeInferenceCompletes() async throws {
        let container = try NebliiModelContainerFactory.makeContainer(inMemory: true)
        let runtime = SuspendingMockRuntime()
        await runtime.setShouldSuspend(true)
        let service = try makeReadyService(runtime: runtime)
        let viewModel = AICompanionViewModel(
            voiceClient: MockTaskVoiceCaptureClient(),
            sharedDefaults: NebliiSharedDefaults(suiteName: "group.neblii.composer.\(UUID().uuidString)"),
            companionService: service
        )

        #if canImport(CoreGraphics) && canImport(ImageIO) && canImport(UniformTypeIdentifiers)
        await service.attachImages([try makeSamplePNG(), try makeSamplePNG()])
        XCTAssertEqual(service.attachedImages.count, 2)
        XCTAssertTrue(service.hasPendingMedia)
        #endif

        viewModel.draftText = "Schedule these notes"
        let sendTask = Task {
            await viewModel.submitMultimodalTurn(existingTasks: [], in: container.mainContext)
        }

        await runtime.waitUntilSendStarts()
        XCTAssertTrue(viewModel.isThinking)
        XCTAssertEqual(viewModel.draftText, "")
        XCTAssertTrue(service.attachedImages.isEmpty)
        XCTAssertFalse(service.hasPendingMedia)

        await runtime.resumeSend(with: "Scheduled.")
        await sendTask.value
        XCTAssertFalse(viewModel.isThinking)
        XCTAssertEqual(viewModel.messages.last?.text, "Scheduled.")
    }

    @MainActor
    func testNativeSTTVoiceFlowStreamsIntoDraftAndSubmitsTextOnlyWithoutWAV() async throws {
        let container = try NebliiModelContainerFactory.makeContainer(inMemory: true)
        let runtime = SuspendingMockRuntime()
        let service = try makeReadyService(runtime: runtime)
        let voiceClient = MockTaskVoiceCaptureClient(
            isAuthorized: true,
            sampleTranscript: "Organize my tasks for today",
            partialTranscripts: ["Organize", "Organize my tasks"]
        )
        let viewModel = AICompanionViewModel(
            voiceClient: voiceClient,
            sharedDefaults: NebliiSharedDefaults(suiteName: "group.neblii.sttflow.\(UUID().uuidString)"),
            companionService: service
        )

        await viewModel.startVoiceCapture()
        XCTAssertEqual(viewModel.draftText, "Organize my tasks for today")
        XCTAssertTrue(viewModel.canSendCurrentInput)

        await viewModel.submitMultimodalTurn(existingTasks: [], in: container.mainContext)
        XCTAssertEqual(viewModel.messages.last?.text, "Done!")

        let receivedParts = await runtime.receivedParts
        let lastParts = try XCTUnwrap(receivedParts.last)
        XCTAssertEqual(lastParts, [.text("Organize my tasks for today")])
    }

    @MainActor
    func testInputBarAndAttachmentStripEnableSendWhileListeningAndHandleRemove() {
        var draft = ""
        let binding = Binding<String>(get: { draft }, set: { draft = $0 })
        let items = (0..<10).map { idx in
            AttachedImageItem(data: Data([UInt8(idx)]), thumbnailData: Data([UInt8(idx)]))
        }
        var removedID: UUID?

        let strip = AICompanionAttachmentStripView(
            attachedImages: items,
            onRemoveImage: { removedID = $0 }
        )
        _ = strip.body
        strip.onRemoveImage?(items[4].id)
        XCTAssertEqual(removedID, items[4].id)

        let listeningBar = AICompanionInputBar(
            draftText: binding,
            isListeningVoice: true,
            isThinking: false,
            canSend: false,
            onToggleVoice: {},
            onSend: {},
            attachedImages: items,
            onPickPhoto: {},
            onRemoveImage: { removedID = $0 }
        )
        _ = listeningBar.body
        XCTAssertTrue(listeningBar.isSendEnabled)
    }

    func testMultiImageResourcePolicyScalesDownBudgetForBatchPhotos() {
        XCTAssertEqual(NebliiInferenceResourcePolicy.effectiveImageLongEdge(baseLongEdge: 768, imageCount: 1), 768)
        XCTAssertEqual(NebliiInferenceResourcePolicy.effectiveImageLongEdge(baseLongEdge: 768, imageCount: 2), 512)
        XCTAssertEqual(NebliiInferenceResourcePolicy.effectiveImageLongEdge(baseLongEdge: 768, imageCount: 3), 384)
        XCTAssertEqual(NebliiInferenceResourcePolicy.effectiveImageLongEdge(baseLongEdge: 768, imageCount: 5), 336)
        XCTAssertEqual(NebliiInferenceResourcePolicy.effectiveImageLongEdge(baseLongEdge: 384, imageCount: 5), 336)
    }

    @MainActor
    func testSentUserMessagePersistsAndRendersAttachedImageThumbnails() {
        let thumbs = (0..<5).map { Data([UInt8($0 + 1), 0xAB, 0xCD]) }
        let message = AICompanionMessage(
            role: .user,
            text: "Attached 5 photos",
            attachedImageThumbnails: thumbs
        )
        let persisted = message.makePersistedMessage(sortOrder: 0)
        let restored = persisted.toCompanionMessage()
        XCTAssertEqual(restored.attachedImageThumbnails.count, 5)
        XCTAssertEqual(restored.attachedImageThumbnails, thumbs)

        let row = AICompanionMessageRow(message: restored)
        _ = row.body
    }

    func testBatchedVisionPolicySplitsTenPhotosIntoTwoImageBatches() {
        XCTAssertFalse(NebliiInferenceResourcePolicy.shouldUseBatchedVision(imageCount: 3))
        XCTAssertTrue(NebliiInferenceResourcePolicy.shouldUseBatchedVision(imageCount: 4))
        XCTAssertTrue(NebliiInferenceResourcePolicy.shouldUseBatchedVision(imageCount: 10))

        let tenPhotos = (0..<10).map { Data([UInt8($0)]) }
        let batches = NebliiInferenceResourcePolicy.imageBatches(for: tenPhotos)
        XCTAssertEqual(batches.count, 5)
        XCTAssertTrue(batches.allSatisfy { $0.count == 2 })

        let fivePhotos = Array(tenPhotos.prefix(5))
        let oddBatches = NebliiInferenceResourcePolicy.imageBatches(for: fivePhotos)
        XCTAssertEqual(oddBatches.map(\.count), [2, 2, 1])

        let extractPrompt = NebliiInferenceResourcePolicy.buildBatchExtractionPrompt(
            batchIndex: 1, totalBatches: 5, imageCount: 2, userPrompt: "Organiza mi casa"
        )
        XCTAssertTrue(extractPrompt.contains("Batch 1 of 5"))
        XCTAssertTrue(extractPrompt.contains("Organiza mi casa"))

        let consolidated = NebliiInferenceResourcePolicy.buildConsolidatedVisionPrompt(
            userPrompt: "Organiza mi casa",
            batchSummaries: ["- Cocina con trastes", "- Escritorio con papeles"],
            totalImages: 4
        )
        XCTAssertTrue(consolidated.contains("4 attached photos"))
        XCTAssertTrue(consolidated.contains("Cocina con trastes"))
        XCTAssertTrue(consolidated.contains("Escritorio con papeles"))
    }
}
