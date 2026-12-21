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

private final class NebliiMockTransport: ModelDownloadTransport, @unchecked Sendable {
    func startDownload(
        from sourceURL: URL, resumeData: Data?, destinationURL: URL,
        onEvent: @escaping @Sendable (ModelDownloadEvent) -> Void
    ) {}
    func pauseDownload(completion: @escaping @Sendable (Data?) -> Void) { completion(nil) }
    func cancelDownload() {}
}

private actor NebliiMockRuntime: NebliiInferenceRuntime {
    private(set) var sentPartsHistory: [[NebliiMessagePart]] = []
    private(set) var resetCount = 0
    private(set) var closeCount = 0
    var sendError: Error?
    var reply = "Planned your day on device."
    var onSend: (@Sendable () async throws -> Void)?

    func configure(
        sendError: Error? = nil, reply: String = "Planned your day on device.",
        onSend: (@Sendable () async throws -> Void)? = nil
    ) { self.sendError = sendError; self.reply = reply; self.onSend = onSend }
    func initialize(configuration: NebliiRuntimeConfiguration, systemPrompt: String) async throws {}
    func send(parts: [NebliiMessagePart]) async throws -> String {
        sentPartsHistory.append(parts)
        if let onSend { try await onSend() }
        if let sendError { throw sendError }
        return reply
    }
    func resetConversation(systemPrompt: String) async throws { resetCount += 1 }
    func close() async { closeCount += 1 }
}

private enum NebliiKit {
    @MainActor
    static func engine(
        runtime: NebliiMockRuntime? = nil, registry: NebliiTaskToolRegistry? = nil
    ) -> NebliiPlannerEngine {
        let caps = NebliiDeviceCapabilities(physicalMemoryBytes: 8 * 1024 * 1024 * 1024, isSimulator: false)
        return NebliiPlannerEngine(
            runtime: runtime ?? NebliiMockRuntime(), capabilities: caps,
            taskToolRegistry: registry ?? NebliiTaskToolRegistry(), observeMemoryWarnings: false,
            minimumModelBytes: 1
        )
    }

    @MainActor
    static func service(
        dir: URL, ready: Bool = false, engine: NebliiPlannerEngine? = nil, ramGB: UInt64 = 8
    ) throws -> NebliiCompanionService {
        if ready {
            try Data([0x4E, 0x42, 0x4C, 0x49]).write(
                to: ModelStorageLocator.modelFileURL(tier: .compact2B, baseDirectory: dir)
            )
        }
        return NebliiCompanionService(
            downloadManager: NebliiModelDownloadManager(
                tier: .compact2B,
                baseDirectory: dir,
                transport: NebliiMockTransport(),
                minimumValidModelBytes: 1
            ),
            engine: engine,
            deviceCapabilities: NebliiDeviceCapabilities(
                physicalMemoryBytes: ramGB * 1024 * 1024 * 1024, isSimulator: false
            )
        )
    }

    @MainActor
    static func viewModel(service: NebliiCompanionService, suite: String) -> AICompanionViewModel {
        AICompanionViewModel(
            voiceClient: MockTaskVoiceCaptureClient(),
            sharedDefaults: NebliiSharedDefaults(suiteName: "group.neblii.\(suite).\(UUID().uuidString)"),
            companionService: service
        )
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

class NebliiTempTestCase: XCTestCase {
    private var tempDirs: [URL] = []
    override func tearDown() {
        tempDirs.forEach { try? FileManager.default.removeItem(at: $0) }
        tempDirs = []
        super.tearDown()
    }
    func makeDir() throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("neblii-int-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        tempDirs.append(dir)
        return dir
    }
}

final class NebliiCompanionServiceTests: NebliiTempTestCase {
    @MainActor
    func testRAMWarningAndAttachImageSuccessFailureAndClear() async throws {
        let dir = try makeDir()
        let service = try NebliiKit.service(dir: dir, ramGB: 4)
        let highService = try NebliiKit.service(dir: dir, ramGB: 8)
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
        await service.attachImage(rawData: try NebliiKit.pngData(width: 1600, height: 800))
        XCTAssertFalse(service.isProcessingImage)
        XCTAssertNil(service.mediaErrorMessage)
        XCTAssertEqual(service.attachedImages.first?.width, 1024)
        XCTAssertEqual(service.attachedImages.first?.height, 512)
        XCTAssertTrue(service.hasPendingMedia)
        service.clearAttachedImages()
        XCTAssertTrue(service.attachedImages.isEmpty)
        XCTAssertFalse(service.hasPendingMedia)
        #endif

        service.clearPendingMedia()
        XCTAssertNil(service.mediaErrorMessage)
        XCTAssertFalse(service.hasPendingMedia)
    }

    @MainActor
    func testSendTurnNotReadyReadySuccessAndFailurePreservation() async throws {
        let container = try NebliiModelContainerFactory.makeContainer(inMemory: true)
        let defaults = NebliiSharedDefaults(suiteName: "group.neblii.svc.\(UUID().uuidString)")
        let runtime = NebliiMockRuntime()
        let engine = NebliiKit.engine(runtime: runtime)
        let notReady = try NebliiKit.service(dir: try makeDir(), engine: engine)
        XCTAssertFalse(notReady.isModelReady)
        do {
            _ = try await notReady.sendTurn(text: "Plan", modelContext: container.mainContext, sharedDefaults: defaults)
            XCTFail("Expected modelFileMissing error")
        } catch let error as NebliiPlannerEngineError {
            guard case .modelFileMissing = error else { XCTFail("Unexpected error: \(error)"); return }
        }

        let service = try NebliiKit.service(dir: try makeDir(), ready: true, engine: engine)
        XCTAssertTrue(service.isModelReady)
        _ = try await service.sendTurn(text: "Ping", modelContext: container.mainContext, sharedDefaults: defaults)
        let pingParts = await runtime.sentPartsHistory.last
        XCTAssertEqual(pingParts, [.text("Ping")])

        #if canImport(CoreGraphics) && canImport(ImageIO) && canImport(UniformTypeIdentifiers)
        await service.attachImage(rawData: try NebliiKit.pngData(width: 200, height: 100))
        #endif
        await runtime.configure(sendError: NebliiPlannerEngineError.inferenceFailed("Boom"))
        do {
            _ = try await service.sendTurn(
                text: "Sort day", modelContext: container.mainContext, sharedDefaults: defaults
            )
            XCTFail("Expected inference failure")
        } catch { XCTAssertFalse(service.hasPendingMedia) }

        #if canImport(CoreGraphics) && canImport(ImageIO) && canImport(UniformTypeIdentifiers)
        await service.attachImage(rawData: try NebliiKit.pngData(width: 200, height: 100))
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
        XCTAssertEqual(parts.count, 2)
        if case .image = parts[0], case .text(let txt) = parts[1] {
            XCTAssertEqual(txt, "Sort day")
        } else { XCTFail("Expected [image, text] ordering, got \(parts)") }
        #else
        XCTAssertEqual(parts, [.text("Sort day")])
        #endif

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

final class AICompanionMultimodalViewModelTests: NebliiTempTestCase {
    @MainActor
    func testSubmitMultimodalTurnFallbackWhenModelNotReady() async throws {
        let container = try NebliiModelContainerFactory.makeContainer(inMemory: true)
        let service = try NebliiKit.service(dir: try makeDir())
        let vm = NebliiKit.viewModel(service: service, suite: "vmfallback")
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

        #if canImport(CoreGraphics) && canImport(ImageIO) && canImport(UniformTypeIdentifiers)
        await service.attachImage(rawData: try NebliiKit.pngData(width: 200, height: 100))
        vm.draftText = "Wait for model"
        XCTAssertTrue(vm.canSendCurrentInput)
        await vm.submitMultimodalTurn(existingTasks: [], in: container.mainContext)
        XCTAssertEqual(vm.statusMessage, "Finish private AI setup above to analyze photos.")
        XCTAssertEqual(vm.messages.count, 3)
        XCTAssertEqual(vm.draftText, "Wait for model")
        XCTAssertFalse(vm.isThinking)
        XCTAssertTrue(service.hasPendingMedia)
        #endif
    }

    @MainActor
    func testSubmitMultimodalTurnReadySuccessBlankReplyFailureAndClear() async throws {
        let container = try NebliiModelContainerFactory.makeContainer(inMemory: true)
        let runtime = NebliiMockRuntime()
        let registry = NebliiTaskToolRegistry()
        let engine = NebliiKit.engine(runtime: runtime, registry: registry)
        let service = try NebliiKit.service(dir: try makeDir(), ready: true, engine: engine)
        let vm = NebliiKit.viewModel(service: service, suite: "vmready")
        await runtime.configure(reply: "Added deep work block.", onSend: {
            let store = try await registry.requireHandler()
            _ = try await store.createTask(NebliiCreateTaskInput(title: "Deep Work", emoji: "🧠", durationMinutes: 45))
        })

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
        let savedTasks = try container.mainContext.fetch(FetchDescriptor<NebliiTask>())
        XCTAssertEqual(savedTasks.first?.title, "Deep Work")

        await runtime.configure(reply: "   \n ", onSend: nil)
        vm.draftText = "Check"
        await vm.submitMultimodalTurn(existingTasks: savedTasks, in: container.mainContext)
        XCTAssertEqual(vm.messages.last?.text, "Neblii updated your tasks.")

        let err = NebliiPlannerEngineError.inferenceFailed("Thermal limit")
        await runtime.configure(sendError: err)
        vm.draftText = "Retry me"
        await vm.submitMultimodalTurn(existingTasks: savedTasks, in: container.mainContext)
        XCTAssertFalse(vm.isThinking)
        XCTAssertEqual(vm.orbMood, .idle)
        XCTAssertNil(vm.statusMessage)
        XCTAssertEqual(vm.voiceErrorMessage, err.localizedDescription)

        vm.draftText = "Leftover"
        vm.clearConversation()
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
    func testSubmitMultimodalImageOnlyUserBubbleLabel() async throws {
        #if canImport(CoreGraphics) && canImport(ImageIO) && canImport(UniformTypeIdentifiers)
        let container = try NebliiModelContainerFactory.makeContainer(inMemory: true)
        let service = try NebliiKit.service(dir: try makeDir(), ready: true, engine: NebliiKit.engine())
        let vm = NebliiKit.viewModel(service: service, suite: "vmlabels")
        let png = try NebliiKit.pngData(width: 200, height: 100)
        await service.attachImage(rawData: png)
        vm.draftText = ""
        XCTAssertTrue(vm.canSendCurrentInput)
        await vm.submitMultimodalTurn(existingTasks: [], in: container.mainContext)
        XCTAssertEqual(vm.messages[1].text, "Attached photo")
        #endif
    }
}

final class NebliiCompanionBannerAndInputBarViewTests: XCTestCase {
    @MainActor
    func testStatusBannerInputBarAndCompanionViewInstantiateAcrossStates() async throws {
        let modelURL = URL(fileURLWithPath: "/tmp/neblii-standard-vlm.safetensors")
        let states: [ModelDownloadState] = [
            .notDownloaded, .downloading(progress: -0.25, bytesWritten: 0, totalBytes: 0),
            .downloading(progress: 1.5, bytesWritten: 1_600_000_000, totalBytes: 1_600_000_000),
            .paused(progress: 0.0), .paused(progress: 1.0), .failed("Network offline"), .ready(modelURL: modelURL)
        ]
        var callbackCount = 0
        for state in states {
            let withRAM = NebliiModelStatusBannerView(
                downloadState: state, ramWarningMessage: "Low RAM warning",
                onDownload: { callbackCount += 1 }, onPause: { callbackCount += 1 },
                onResume: { callbackCount += 1 }, onRetry: { callbackCount += 1 }
            )
            let noRAM = NebliiModelStatusBannerView(
                downloadState: state, ramWarningMessage: nil,
                onDownload: {}, onPause: {}, onResume: {}, onRetry: {}
            )
            _ = withRAM.body
            _ = noRAM.body
            XCTAssertEqual(withRAM.downloadState, state)
            XCTAssertEqual(withRAM.ramWarningMessage, "Low RAM warning")
            XCTAssertNil(noRAM.ramWarningMessage)
            if case .notDownloaded = state {
                withRAM.onDownload()
                withRAM.onPause()
                withRAM.onResume()
                withRAM.onRetry()
            }
        }
        XCTAssertEqual(callbackCount, 4)

        var draft = "Plan afternoon"
        let binding = Binding<String>(get: { draft }, set: { draft = $0 })
        let activeBar = AICompanionInputBar(
            draftText: binding, isListeningVoice: true, isThinking: false, canSend: true,
            onToggleVoice: {}, onSend: {},
            attachedImages: [AttachedImageItem(data: Data([0xFF, 0xD8, 0xFF]))],
            onPickPhoto: {}, onCaptureCamera: {}, onRemoveImage: { _ in }
        )
        let defaultBar = AICompanionInputBar(
            draftText: binding, isListeningVoice: false, isThinking: true, canSend: false,
            onToggleVoice: {}, onSend: {}, attachedImages: [AttachedImageItem(data: Data([0xFF]))]
        )
        _ = activeBar.body
        _ = defaultBar.body
        XCTAssertTrue(activeBar.isSendEnabled)
        XCTAssertFalse(defaultBar.isSendEnabled)

        _ = try NebliiModelContainerFactory.makeContainer(inMemory: true)
        let vm = AICompanionViewModel()
        let view = AICompanionView(viewModel: vm, onDismiss: {})
        vm.statusMessage = "Ready"
        _ = view.body
        await vm.companionService.attachImage(rawData: Data("bad".utf8))
        _ = view.body
        vm.voiceErrorMessage = "Mic off"
        vm.isListeningVoice = true
        _ = view.body
        XCTAssertNotNil(vm.companionService.mediaErrorMessage)
    }
}
