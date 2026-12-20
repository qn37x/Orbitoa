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

@testable import OrbitoaApp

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

private final class ComposerMockSession: GemmaAudioRecordingSession, @unchecked Sendable {
    private let lock = NSLock()
    let wavData: Data
    private var _stopCount = 0
    var stopCount: Int { lock.withLock { _stopCount } }

    init(wavData: Data) {
        self.wavData = wavData
    }

    func requestMicrophonePermission() async -> Bool { true }
    func startRecording(to fileURL: URL) throws {}
    func stopRecording() throws -> Data {
        lock.withLock { _stopCount += 1 }
        return wavData
    }
    func cancelRecording() {}
}

private actor SuspendingMockRuntime: GemmaInferenceRuntime {
    private(set) var receivedParts: [[GemmaMessagePart]] = []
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

    func initialize(configuration: GemmaRuntimeConfiguration, systemPrompt: String) async throws {}

    func send(parts: [GemmaMessagePart]) async throws -> String {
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
        runtime: SuspendingMockRuntime,
        wavSeconds: Double = 2.0
    ) throws -> (GemmaCompanionService, ComposerMockSession) {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("orbitoa-composer-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: dir) }
        try Data([0x4C, 0x54, 0x52, 0x54]).write(to: ModelStorageLocator.modelFileURL(baseDirectory: dir))

        let pcmBytes = max(32, Int((wavSeconds * 32_000.0).rounded()))
        let wav = GemmaAudioWAVProcessor.makeWAVData(fromPCM16Data: Data(repeating: 0x1F, count: pcmBytes))
        let session = ComposerMockSession(wavData: wav)
        let recorder = GemmaAudioRecorder(session: session)
        let caps = GemmaDeviceCapabilities(physicalMemoryBytes: 8 * 1024 * 1024 * 1024, isSimulator: false)
        let engine = GemmaPlannerEngine(
            runtime: runtime,
            capabilities: caps,
            taskToolRegistry: GemmaTaskToolRegistry(),
            observeMemoryWarnings: false,
            minimumModelBytes: 1
        )
        let service = GemmaCompanionService(
            downloadManager: ModelDownloadManager(
                baseDirectory: dir,
                transport: ComposerMockTransport(),
                minimumValidModelBytes: 1
            ),
            audioRecorder: recorder,
            engine: engine,
            deviceCapabilities: caps
        )
        return (service, session)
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
        let (service, _) = try makeReadyService(runtime: runtime)
        let sample = try makeSamplePNG()
        let batch = Array(repeating: sample, count: 14)

        await service.attachImages(batch)
        XCTAssertEqual(service.attachedImages.count, GemmaCompanionService.maxAttachedImages)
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
    func testSendClearsPendingPillsImmediatelyBeforeInferenceCompletes() async throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let runtime = SuspendingMockRuntime()
        await runtime.setShouldSuspend(true)
        let (service, _) = try makeReadyService(runtime: runtime)
        let viewModel = AICompanionViewModel(
            voiceClient: MockTaskVoiceCaptureClient(),
            sharedDefaults: OrbitoaSharedDefaults(suiteName: "group.orbitoa.composer.\(UUID().uuidString)"),
            gemmaService: service
        )

        #if canImport(CoreGraphics) && canImport(ImageIO) && canImport(UniformTypeIdentifiers)
        await service.attachImages([try makeSamplePNG(), try makeSamplePNG()])
        XCTAssertEqual(service.attachedImages.count, 2)
        #endif
        await service.toggleAudioRecording()
        await service.toggleAudioRecording()
        XCTAssertEqual(service.attachedAudioClips.count, 1)
        XCTAssertTrue(service.hasPendingMedia)

        viewModel.draftText = "Schedule these notes"
        let sendTask = Task {
            await viewModel.submitMultimodalTurn(existingTasks: [], in: container.mainContext)
        }

        await runtime.waitUntilSendStarts()
        XCTAssertTrue(viewModel.isThinking)
        XCTAssertEqual(viewModel.draftText, "")
        XCTAssertTrue(service.attachedImages.isEmpty)
        XCTAssertTrue(service.attachedAudioClips.isEmpty)
        XCTAssertFalse(service.hasPendingMedia)

        await runtime.resumeSend(with: "Scheduled.")
        await sendTask.value
        XCTAssertFalse(viewModel.isThinking)
        XCTAssertEqual(viewModel.messages.last?.text, "Scheduled.")
    }

    @MainActor
    func testOneTapSendWhileRecordingStopsFinalizesClearsAndSendsAudio() async throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let runtime = SuspendingMockRuntime()
        let (service, session) = try makeReadyService(runtime: runtime, wavSeconds: 2.0)
        let viewModel = AICompanionViewModel(
            voiceClient: MockTaskVoiceCaptureClient(),
            sharedDefaults: OrbitoaSharedDefaults(suiteName: "group.orbitoa.onetap.\(UUID().uuidString)"),
            gemmaService: service
        )

        await service.toggleAudioRecording()
        XCTAssertTrue(service.audioRecorder.isRecording)
        XCTAssertEqual(viewModel.draftText, "")
        XCTAssertTrue(viewModel.canSendCurrentInput)

        await viewModel.submitMultimodalTurn(existingTasks: [], in: container.mainContext)

        XCTAssertFalse(service.audioRecorder.isRecording)
        XCTAssertEqual(session.stopCount, 1)
        XCTAssertTrue(service.attachedAudioClips.isEmpty)
        XCTAssertFalse(service.hasPendingMedia)
        XCTAssertEqual(viewModel.messages[1].text, "Voice note (2s)")
        XCTAssertEqual(viewModel.messages.last?.text, "Done!")

        let lastParts = await runtime.receivedParts.last
        let sentParts = try XCTUnwrap(lastParts)
        let hasAudioPart = sentParts.contains { part in
            if case .audio = part { return true }
            return false
        }
        XCTAssertTrue(hasAudioPart)
    }

    @MainActor
    func testInputBarAndAttachmentStripEnableSendWhileRecordingAndHandleRemove() {
        var draft = ""
        let binding = Binding<String>(get: { draft }, set: { draft = $0 })
        let items = (0..<10).map { idx in
            AttachedImageItem(data: Data([UInt8(idx)]), thumbnailData: Data([UInt8(idx)]))
        }
        var removedID: UUID?

        let strip = AICompanionAttachmentStripView(
            attachedImages: items,
            isRecordingAudioClip: true,
            audioElapsedSeconds: 9,
            onRemoveImage: { removedID = $0 },
            onClearAudio: {}
        )
        _ = strip.body
        strip.onRemoveImage?(items[4].id)
        XCTAssertEqual(removedID, items[4].id)

        let recordingBar = AICompanionInputBar(
            draftText: binding,
            isListeningVoice: false,
            isThinking: false,
            canSend: false,
            onToggleVoice: {},
            onSend: {},
            isRecordingAudioClip: true,
            audioElapsedSeconds: 9,
            attachedImages: items,
            onPickPhoto: {},
            onRemoveImage: { removedID = $0 }
        )
        _ = recordingBar.body
        XCTAssertTrue(recordingBar.isSendEnabled)
    }
}
