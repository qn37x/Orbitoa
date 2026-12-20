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

private final class GemmaMockTransport: ModelDownloadTransport, @unchecked Sendable {
    func startDownload(
        from sourceURL: URL, resumeData: Data?, destinationURL: URL,
        onEvent: @escaping @Sendable (ModelDownloadEvent) -> Void
    ) {}
    func pauseDownload(completion: @escaping @Sendable (Data?) -> Void) { completion(nil) }
    func cancelDownload() {}
}

private final class GemmaMockSession: GemmaAudioRecordingSession, @unchecked Sendable {
    private let lock = NSLock()
    let isAuthorized: Bool
    let wavData: Data
    let startError: Error?
    let stopError: Error?
    private var _cancelCount = 0
    var cancelCount: Int { lock.withLock { _cancelCount } }

    init(isAuthorized: Bool = true, wav: Data = Data(), startError: Error? = nil, stopError: Error? = nil) {
        self.isAuthorized = isAuthorized
        self.wavData = wav
        self.startError = startError
        self.stopError = stopError
    }
    func requestMicrophonePermission() async -> Bool { isAuthorized }
    func startRecording(to fileURL: URL) throws { if let startError { throw startError } }
    func stopRecording() throws -> Data { if let stopError { throw stopError } else { return wavData } }
    func cancelRecording() { lock.withLock { _cancelCount += 1 } }
}

private actor GemmaMockRuntime: GemmaInferenceRuntime {
    private(set) var sentPartsHistory: [[GemmaMessagePart]] = []
    private(set) var resetCount = 0
    private(set) var closeCount = 0
    var sendError: Error?
    var reply = "Planned your day on device."
    var onSend: (@Sendable () async throws -> Void)?

    func configure(
        sendError: Error? = nil, reply: String = "Planned your day on device.",
        onSend: (@Sendable () async throws -> Void)? = nil
    ) { self.sendError = sendError; self.reply = reply; self.onSend = onSend }
    func initialize(configuration: GemmaRuntimeConfiguration, systemPrompt: String) async throws {}
    func send(parts: [GemmaMessagePart]) async throws -> String {
        sentPartsHistory.append(parts)
        if let onSend { try await onSend() }
        if let sendError { throw sendError }
        return reply
    }
    func resetConversation(systemPrompt: String) async throws { resetCount += 1 }
    func close() async { closeCount += 1 }
}

private enum GemmaKit {
    static func wav(_ sec: Double) -> Data {
        let count = max(32, Int((sec * 32_000.0).rounded()))
        return GemmaAudioWAVProcessor.makeWAVData(fromPCM16Data: Data(repeating: 0x2A, count: count))
    }
    static func clip(_ sec: Double, idx: Int = 0, total: Int = 1) -> GemmaAudioClip {
        GemmaAudioClip(
            wavData: wav(sec), durationSeconds: sec, sampleRate: 16_000,
            channelCount: 1, chunkIndex: idx, totalChunks: total
        )
    }
    @MainActor
    static func engine(
        runtime: GemmaMockRuntime? = nil, registry: GemmaTaskToolRegistry? = nil
    ) -> GemmaPlannerEngine {
        let caps = GemmaDeviceCapabilities(physicalMemoryBytes: 8 * 1024 * 1024 * 1024, isSimulator: false)
        return GemmaPlannerEngine(
            runtime: runtime ?? GemmaMockRuntime(), capabilities: caps,
            taskToolRegistry: registry ?? GemmaTaskToolRegistry(), observeMemoryWarnings: false,
            minimumModelBytes: 1
        )
    }
    @MainActor
    static func service(
        dir: URL, ready: Bool = false, wavSec: Double? = nil, auth: Bool = true,
        startErr: Error? = nil, stopErr: Error? = nil, session: GemmaMockSession? = nil,
        engine: GemmaPlannerEngine? = nil, ramGB: UInt64 = 8, maxSec: Int? = nil
    ) throws -> GemmaCompanionService {
        if ready {
            try Data([0x4C, 0x54, 0x52, 0x54]).write(to: ModelStorageLocator.modelFileURL(baseDirectory: dir))
        }
        let s = session ?? GemmaMockSession(
            isAuthorized: auth, wav: wavSec.map { wav($0) } ?? Data(), startError: startErr, stopError: stopErr
        )
        let rec = maxSec.map {
            GemmaAudioRecorder(session: s, maxDurationSeconds: $0, tickIntervalNanoseconds: 10_000_000)
        } ?? GemmaAudioRecorder(session: s)
        return GemmaCompanionService(
            downloadManager: ModelDownloadManager(
                baseDirectory: dir, transport: GemmaMockTransport(), minimumValidModelBytes: 1
            ),
            audioRecorder: rec, engine: engine,
            deviceCapabilities: GemmaDeviceCapabilities(
                physicalMemoryBytes: ramGB * 1024 * 1024 * 1024, isSimulator: false
            )
        )
    }
    @MainActor
    static func viewModel(service: GemmaCompanionService, suite: String) -> AICompanionViewModel {
        AICompanionViewModel(
            voiceClient: MockTaskVoiceCaptureClient(),
            sharedDefaults: OrbitoaSharedDefaults(suiteName: "group.orbitoa.\(suite).\(UUID().uuidString)"),
            gemmaService: service
        )
    }
    @MainActor
    static func record(_ service: GemmaCompanionService) async {
        await service.toggleAudioRecording()
        await service.toggleAudioRecording()
    }
    #if canImport(CoreGraphics) && canImport(ImageIO) && canImport(UniformTypeIdentifiers)
    static func pngData(width: Int = 1600, height: Int = 800) throws -> Data {
        let ctx = try XCTUnwrap(CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        ctx.setFillColor(red: 0.4, green: 0.3, blue: 0.8, alpha: 1.0)
        ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let data = NSMutableData()
        let dest = try XCTUnwrap(CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(dest, try XCTUnwrap(ctx.makeImage()), nil)
        XCTAssertTrue(CGImageDestinationFinalize(dest))
        return data as Data
    }
    #endif
}

class GemmaTempTestCase: XCTestCase {
    private var tempDirs: [URL] = []
    override func tearDown() {
        tempDirs.forEach { try? FileManager.default.removeItem(at: $0) }
        tempDirs = []
        super.tearDown()
    }
    func makeDir() throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("gemma-int-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        tempDirs.append(dir)
        return dir
    }
}

final class GemmaCompanionServiceTests: GemmaTempTestCase {
    @MainActor
    func testRAMWarningAndAttachImageSuccessFailureAndClear() async throws {
        let dir = try makeDir()
        let service = try GemmaKit.service(dir: dir, ramGB: 4)
        let highService = try GemmaKit.service(dir: dir, ramGB: 8)
        XCTAssertTrue(service.ramWarningMessage?.contains("4.0 GB") ?? false)
        XCTAssertNil(highService.ramWarningMessage)
        XCTAssertFalse(service.isModelReady)
        XCTAssertFalse(service.hasPendingMedia)
        await service.attachImage(rawData: Data("bad-image".utf8))
        XCTAssertFalse(service.isProcessingImage)
        XCTAssertNotNil(service.mediaErrorMessage)
        XCTAssertTrue(service.attachedImages.isEmpty)
        XCTAssertFalse(service.hasPendingMedia)
        #if canImport(CoreGraphics) && canImport(ImageIO) && canImport(UniformTypeIdentifiers)
        await service.attachImage(rawData: try GemmaKit.pngData(width: 1600, height: 800))
        XCTAssertFalse(service.isProcessingImage)
        XCTAssertNil(service.mediaErrorMessage)
        XCTAssertEqual(service.attachedImages.first?.width, 1024)
        XCTAssertEqual(service.attachedImages.first?.height, 512)
        XCTAssertTrue(service.hasPendingMedia)
        service.clearAttachedImages()
        XCTAssertTrue(service.attachedImages.isEmpty)
        XCTAssertFalse(service.hasPendingMedia)
        #endif
        service.audioRecorder.onAutoStop?([GemmaKit.clip(1.0)])
        service.audioRecorder.onAutoStop?([])
        XCTAssertNotNil(service.mediaErrorMessage)
        service.clearPendingMedia()
        XCTAssertNil(service.mediaErrorMessage)
        XCTAssertTrue(service.attachedAudioClips.isEmpty)
        XCTAssertFalse(service.hasPendingMedia)
    }

    @MainActor
    func testAudioRecordingToggleErrorsCancelAndClear() async throws {
        let dir = try makeDir()
        let service = try GemmaKit.service(dir: dir, wavSec: 2.0)
        await service.toggleAudioRecording()
        XCTAssertTrue(service.audioRecorder.isRecording)
        await service.toggleAudioRecording()
        XCTAssertFalse(service.audioRecorder.isRecording)
        XCTAssertEqual(service.attachedAudioClips.count, 1)
        XCTAssertEqual(service.attachedAudioDurationSeconds, 2)
        XCTAssertTrue(service.hasPendingMedia)
        service.clearAttachedAudio()
        XCTAssertTrue(service.attachedAudioClips.isEmpty)
        XCTAssertEqual(service.attachedAudioDurationSeconds, 0)
        XCTAssertFalse(service.hasPendingMedia)
        let denied = try GemmaKit.service(dir: dir, auth: false)
        await denied.toggleAudioRecording()
        XCTAssertEqual(denied.mediaErrorMessage, GemmaAudioRecorderError.permissionDenied.localizedDescription)
        let startErr = GemmaAudioRecorderError.sessionUnavailable
        let startFail = try GemmaKit.service(dir: dir, startErr: startErr)
        await startFail.toggleAudioRecording()
        XCTAssertFalse(startFail.audioRecorder.isRecording)
        XCTAssertEqual(startFail.mediaErrorMessage, startErr.localizedDescription)
        let stopErr = GemmaAudioRecorderError.recordingFailed("Mic busy")
        let stopFail = try GemmaKit.service(dir: dir, stopErr: stopErr)
        await GemmaKit.record(stopFail)
        XCTAssertTrue(stopFail.attachedAudioClips.isEmpty)
        XCTAssertEqual(stopFail.mediaErrorMessage, stopErr.localizedDescription)
        let cancelSession = GemmaMockSession(wav: GemmaKit.wav(1.0))
        let cancelService = try GemmaKit.service(dir: dir, session: cancelSession)
        await cancelService.toggleAudioRecording()
        cancelService.cancelActiveRecording()
        XCTAssertFalse(cancelService.audioRecorder.isRecording)
        XCTAssertTrue(cancelService.attachedAudioClips.isEmpty)
        XCTAssertEqual(cancelSession.cancelCount, 1)
    }

    @MainActor
    func testAudioAutoStopRoundingAndEmptyClipHandling() async throws {
        let dir = try makeDir()
        let service = try GemmaKit.service(dir: dir)
        service.audioRecorder.onAutoStop?([])
        XCTAssertEqual(service.mediaErrorMessage, GemmaAudioRecorderError.emptyRecording.localizedDescription)
        service.audioRecorder.onAutoStop?([GemmaKit.clip(0.8, idx: 0, total: 2), GemmaKit.clip(0.8, idx: 1, total: 2)])
        XCTAssertNil(service.mediaErrorMessage)
        XCTAssertEqual(service.attachedAudioClips.count, 2)
        XCTAssertEqual(service.attachedAudioDurationSeconds, 2)
        service.audioRecorder.onAutoStop?([GemmaKit.clip(1.4)])
        XCTAssertEqual(service.attachedAudioDurationSeconds, 1)
        let autoService = try GemmaKit.service(dir: dir, wavSec: 1.0, maxSec: 1)
        await autoService.toggleAudioRecording()
        for _ in 0..<25 where autoService.attachedAudioClips.isEmpty { try await Task.sleep(nanoseconds: 15_000_000) }
        XCTAssertFalse(autoService.audioRecorder.isRecording)
        XCTAssertEqual(autoService.attachedAudioClips.count, 1)
    }

    @MainActor
    func testSendTurnNotReadyReadySuccessAndFailurePreservation() async throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let defaults = OrbitoaSharedDefaults(suiteName: "group.orbitoa.gemmasvc.\(UUID().uuidString)")
        let runtime = GemmaMockRuntime()
        let engine = GemmaKit.engine(runtime: runtime)
        let notReady = try GemmaKit.service(dir: try makeDir(), wavSec: 1.0, engine: engine)
        XCTAssertFalse(notReady.isModelReady)
        do {
            _ = try await notReady.sendTurn(text: "Plan", modelContext: container.mainContext, sharedDefaults: defaults)
            XCTFail("Expected modelFileMissing error")
        } catch let error as GemmaPlannerEngineError {
            guard case .modelFileMissing = error else { XCTFail("Unexpected error: \(error)"); return }
        }
        let service = try GemmaKit.service(dir: try makeDir(), ready: true, wavSec: 1.0, engine: engine)
        XCTAssertTrue(service.isModelReady)
        _ = try await service.sendTurn(text: "Ping", modelContext: container.mainContext, sharedDefaults: defaults)
        let pingParts = await runtime.sentPartsHistory.last
        XCTAssertEqual(pingParts, [.text("Ping")])
        await GemmaKit.record(service)
        #if canImport(CoreGraphics) && canImport(ImageIO) && canImport(UniformTypeIdentifiers)
        await service.attachImage(rawData: try GemmaKit.pngData(width: 200, height: 100))
        #endif
        await runtime.configure(sendError: GemmaPlannerEngineError.inferenceFailed("Boom"))
        do {
            _ = try await service.sendTurn(
                text: "Sort day", modelContext: container.mainContext, sharedDefaults: defaults
            )
            XCTFail("Expected inference failure")
        } catch { XCTAssertFalse(service.hasPendingMedia) }
        await GemmaKit.record(service)
        #if canImport(CoreGraphics) && canImport(ImageIO) && canImport(UniformTypeIdentifiers)
        await service.attachImage(rawData: try GemmaKit.pngData(width: 200, height: 100))
        #endif
        await runtime.configure(sendError: nil, reply: "All tasks scheduled.")
        let res = try await service.sendTurn(
            text: "Sort day", modelContext: container.mainContext, sharedDefaults: defaults
        )
        XCTAssertEqual(res.replyText, "All tasks scheduled.")
        XCTAssertFalse(service.hasPendingMedia)
        let lastSentParts = await runtime.sentPartsHistory.last
        let parts = try XCTUnwrap(lastSentParts)
        #if canImport(CoreGraphics) && canImport(ImageIO) && canImport(UniformTypeIdentifiers)
        XCTAssertEqual(parts.count, 3)
        if case .image = parts[0], case .audio = parts[1], case .text(let txt) = parts[2] {
            XCTAssertEqual(txt, "Sort day")
        } else { XCTFail("Expected [image, audio, text] ordering, got \(parts)") }
        #else
        XCTAssertEqual(parts.count, 2)
        if case .audio = parts[0], case .text(let txt) = parts[1] {
            XCTAssertEqual(txt, "Sort day")
        } else { XCTFail("Expected [audio, text] ordering, got \(parts)") }
        #endif
        await GemmaKit.record(service)
        await service.resetConversation()
        XCTAssertFalse(service.hasPendingMedia)
        XCTAssertNil(service.mediaErrorMessage)
        await service.releaseEngineSession()
        let resets = await runtime.resetCount
        let closes = await runtime.closeCount
        XCTAssertEqual(resets, 1)
        XCTAssertEqual(closes, 1)
    }
}

final class AICompanionMultimodalViewModelTests: GemmaTempTestCase {
    @MainActor
    func testSubmitMultimodalTurnFallbackWhenModelNotReady() async throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let service = try GemmaKit.service(dir: try makeDir(), wavSec: 1.0)
        let vm = GemmaKit.viewModel(service: service, suite: "vmfallback")
        XCTAssertFalse(vm.canSendCurrentInput)
        vm.draftText = "   \n\t "
        XCTAssertFalse(vm.canSendCurrentInput)
        await vm.submitMultimodalTurn(existingTasks: [], in: container.mainContext)
        XCTAssertEqual(vm.messages.count, 1)
        vm.draftText = "Pay bills for 20 minutes"
        vm.isThinking = true
        XCTAssertFalse(vm.canSendCurrentInput)
        await vm.submitMultimodalTurn(existingTasks: [], in: container.mainContext)
        XCTAssertEqual(vm.messages.count, 1)
        vm.isThinking = false
        XCTAssertTrue(vm.canSendCurrentInput)
        await vm.submitMultimodalTurn(existingTasks: [], in: container.mainContext)
        XCTAssertEqual(vm.messages.count, 3)
        XCTAssertEqual(vm.draftText, "")
        XCTAssertEqual(vm.messages[1].text, "Pay bills for 20 minutes")
        XCTAssertFalse(vm.messages[2].proposals.isEmpty)
        await GemmaKit.record(service)
        vm.draftText = "Wait for model"
        XCTAssertTrue(vm.canSendCurrentInput)
        await vm.submitMultimodalTurn(existingTasks: [], in: container.mainContext)
        XCTAssertEqual(vm.statusMessage, "Get Orbitoa ready above so I can listen to voice notes and view your photos.")
        XCTAssertEqual(vm.messages.count, 3)
        XCTAssertEqual(vm.draftText, "Wait for model")
        XCTAssertFalse(vm.isThinking)
        XCTAssertTrue(service.hasPendingMedia)
    }

    @MainActor
    func testSubmitMultimodalTurnReadySuccessBlankReplyFailureAndClear() async throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let runtime = GemmaMockRuntime()
        let registry = GemmaTaskToolRegistry()
        let engine = GemmaKit.engine(runtime: runtime, registry: registry)
        let service = try GemmaKit.service(dir: try makeDir(), ready: true, wavSec: 2.0, engine: engine)
        let vm = GemmaKit.viewModel(service: service, suite: "vmready")
        await runtime.configure(reply: "Added deep work block.", onSend: {
            let store = try await registry.requireHandler()
            _ = try await store.createTask(GemmaCreateTaskInput(title: "Deep Work", emoji: "🧠", durationMinutes: 45))
        })
        await GemmaKit.record(service)
        vm.draftText = "Organize my notes"
        await vm.submitMultimodalTurn(existingTasks: [], in: container.mainContext)
        XCTAssertFalse(vm.isThinking)
        XCTAssertEqual(vm.draftText, "")
        XCTAssertEqual(vm.orbMood, .happy)
        XCTAssertEqual(vm.statusMessage, "Added \"Deep Work\"")
        XCTAssertNil(vm.voiceErrorMessage)
        XCTAssertFalse(service.hasPendingMedia)
        XCTAssertEqual(vm.messages[1].text, "Organize my notes")
        XCTAssertEqual(vm.messages[2].text, "Added deep work block.")
        let savedTasks = try container.mainContext.fetch(FetchDescriptor<OrbitoaTask>())
        XCTAssertEqual(savedTasks.first?.title, "Deep Work")
        await runtime.configure(reply: "   \n ", onSend: nil)
        vm.draftText = "Check"
        await vm.submitMultimodalTurn(existingTasks: savedTasks, in: container.mainContext)
        XCTAssertEqual(vm.messages.last?.text, "Orbitoa updated your tasks.")
        let err = GemmaPlannerEngineError.inferenceFailed("Thermal limit")
        await runtime.configure(sendError: err)
        await GemmaKit.record(service)
        await vm.submitMultimodalTurn(existingTasks: savedTasks, in: container.mainContext)
        XCTAssertFalse(vm.isThinking)
        XCTAssertEqual(vm.orbMood, .idle)
        XCTAssertNil(vm.statusMessage)
        XCTAssertEqual(vm.voiceErrorMessage, err.localizedDescription)
        XCTAssertFalse(service.hasPendingMedia)
        await service.toggleAudioRecording()
        vm.draftText = "Leftover"
        vm.clearConversation()
        XCTAssertFalse(service.audioRecorder.isRecording)
        XCTAssertFalse(service.hasPendingMedia)
        XCTAssertEqual(vm.messages.count, 1)
        XCTAssertEqual(vm.draftText, "")
        XCTAssertEqual(vm.orbMood, .waving)
        XCTAssertFalse(vm.isThinking)
        XCTAssertNil(vm.voiceErrorMessage)
        XCTAssertNil(vm.statusMessage)
        try await Task.sleep(nanoseconds: 25_000_000)
        let resets = await runtime.resetCount
        XCTAssertGreaterThanOrEqual(resets, 1)
    }

    @MainActor
    func testSubmitMultimodalMediaOnlyUserBubbleLabels() async throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let service = try GemmaKit.service(dir: try makeDir(), ready: true, wavSec: 2.0, engine: GemmaKit.engine())
        let vm = GemmaKit.viewModel(service: service, suite: "vmlabels")
        await GemmaKit.record(service)
        vm.draftText = "   "
        XCTAssertTrue(vm.canSendCurrentInput)
        await vm.submitMultimodalTurn(existingTasks: [], in: container.mainContext)
        XCTAssertEqual(vm.messages[1].text, "Voice note (2s)")
        #if canImport(CoreGraphics) && canImport(ImageIO) && canImport(UniformTypeIdentifiers)
        let png = try GemmaKit.pngData(width: 200, height: 100)
        await service.attachImage(rawData: png)
        vm.draftText = ""
        XCTAssertTrue(vm.canSendCurrentInput)
        await vm.submitMultimodalTurn(existingTasks: [], in: container.mainContext)
        XCTAssertEqual(vm.messages[3].text, "Attached photo")
        await service.attachImage(rawData: png)
        await GemmaKit.record(service)
        await vm.submitMultimodalTurn(existingTasks: [], in: container.mainContext)
        XCTAssertEqual(vm.messages[5].text, "Attached photo & voice note (2s)")
        #endif
    }
}

final class GemmaCompanionBannerAndInputBarViewTests: XCTestCase {
    @MainActor
    func testStatusBannerInputBarAndCompanionViewInstantiateAcrossStates() async throws {
        let modelURL = URL(fileURLWithPath: "/tmp/gemma-4-E2B-it.litertlm")
        let states: [ModelDownloadState] = [
            .notDownloaded, .downloading(progress: -0.25, bytesWritten: 0, totalBytes: 0),
            .downloading(progress: 1.5, bytesWritten: 2_600_000_000, totalBytes: 2_600_000_000),
            .paused(progress: 0.0), .paused(progress: 1.0), .failed("Network offline"), .ready(modelURL: modelURL)
        ]
        var callbackCount = 0
        for state in states {
            let withRAM = GemmaModelStatusBannerView(
                downloadState: state, ramWarningMessage: "Low RAM warning",
                onDownload: { callbackCount += 1 }, onPause: { callbackCount += 1 },
                onResume: { callbackCount += 1 }, onRetry: { callbackCount += 1 }
            )
            let noRAM = GemmaModelStatusBannerView(
                downloadState: state, ramWarningMessage: nil, onDownload: {}, onPause: {}, onResume: {}, onRetry: {}
            )
            _ = withRAM.body
            _ = noRAM.body
            XCTAssertEqual(withRAM.downloadState, state)
            XCTAssertEqual(withRAM.ramWarningMessage, "Low RAM warning")
            XCTAssertNil(noRAM.ramWarningMessage)
            if case .notDownloaded = state {
                withRAM.onDownload(); withRAM.onPause(); withRAM.onResume(); withRAM.onRetry()
            }
        }
        XCTAssertEqual(callbackCount, 4)
        var draft = "Plan afternoon"
        let binding = Binding<String>(get: { draft }, set: { draft = $0 })
        let recordingBar = AICompanionInputBar(
            draftText: binding, isListeningVoice: false, isThinking: false, canSend: true,
            onToggleVoice: {}, onSend: {}, isRecordingAudioClip: true, audioCountdownSeconds: 18,
            attachedImages: [AttachedImageItem(data: Data([0xFF, 0xD8, 0xFF]))], attachedAudioDurationSeconds: 12,
            onPickPhoto: {}, onCaptureCamera: {}, onRemoveImage: { _ in }, onClearAudio: {}
        )
        let defaultBar = AICompanionInputBar(
            draftText: binding, isListeningVoice: true, isThinking: true, canSend: false,
            onToggleVoice: {}, onSend: {}, attachedImages: [AttachedImageItem(data: Data([0xFF]))]
        )
        let audioBar = AICompanionInputBar(
            draftText: binding, isListeningVoice: false, isThinking: false, canSend: true,
            onToggleVoice: {}, onSend: {}, attachedAudioDurationSeconds: 5, onPickPhoto: {}
        )
        _ = recordingBar.body
        _ = defaultBar.body
        _ = audioBar.body
        XCTAssertTrue(recordingBar.isRecordingAudioClip)
        XCTAssertEqual(recordingBar.audioCountdownSeconds, 18)
        XCTAssertEqual(defaultBar.audioCountdownSeconds, GemmaAudioFormatSpec.maxClipDurationSeconds)
        XCTAssertFalse(defaultBar.isRecordingAudioClip)
        _ = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let vm = AICompanionViewModel()
        let view = AICompanionView(viewModel: vm, onDismiss: {})
        vm.statusMessage = "Ready"
        _ = view.body
        await vm.gemmaService.attachImage(rawData: Data("bad".utf8))
        _ = view.body
        vm.voiceErrorMessage = "Mic off"
        vm.isListeningVoice = true
        _ = view.body
        XCTAssertNotNil(vm.gemmaService.mediaErrorMessage)
    }
}
