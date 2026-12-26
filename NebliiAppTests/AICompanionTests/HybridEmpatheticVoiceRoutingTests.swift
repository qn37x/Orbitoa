import Foundation
import SwiftData
import SwiftUI
import XCTest

@testable import NebliiApp

private final class HybridVoiceMockTransport: ModelDownloadTransport, @unchecked Sendable {
    func startDownload(
        from sourceURL: URL,
        resumeData: Data?,
        destinationURL: URL,
        onEvent: @escaping @Sendable (ModelDownloadEvent) -> Void
    ) {}
    func pauseDownload(completion: @escaping @Sendable (Data?) -> Void) { completion(nil) }
    func cancelDownload() {}
}

private actor HybridVoiceMockRuntime: NebliiInferenceRuntime {
    private(set) var initializedPrompts: [String] = []
    private(set) var reconfiguredCalls: [(prompt: String, thinking: Bool)] = []
    private(set) var sentPartsHistory: [[NebliiMessagePart]] = []
    var replies: [String] = []

    func enqueueReplies(_ values: [String]) {
        replies = values
    }

    func initialize(configuration: NebliiRuntimeConfiguration, systemPrompt: String) async throws {
        initializedPrompts.append(systemPrompt)
    }

    func send(parts: [NebliiMessagePart]) async throws -> String {
        sentPartsHistory.append(parts)
        return replies.isEmpty ? "I hear you feeling tired. Take a breath and pick just one small step." : replies.removeFirst()
    }

    func resetConversation(systemPrompt: String) async throws {}

    func reconfigureConversation(systemPrompt: String, enableThinking: Bool) async throws {
        reconfiguredCalls.append((prompt: systemPrompt, thinking: enableThinking))
    }

    func close() async {}
}

private struct EmpatheticStreamingVoiceClient: TaskVoiceCaptureClient {
    let transcripts: [String]

    func requestAuthorization() async -> Bool { true }

    func captureSampleTranscript() async throws -> String {
        transcripts.last ?? ""
    }

    func streamLiveTranscript(
        localeIdentifier: String?,
        onPartialTranscript: @escaping @Sendable (String) -> Void
    ) async throws -> String {
        for partial in transcripts {
            onPartialTranscript(partial)
        }
        return transcripts.last ?? ""
    }
}

final class HybridEmpatheticVoiceRoutingTests: XCTestCase {
    private var tempDirs: [URL] = []

    override func tearDown() {
        tempDirs.forEach { try? FileManager.default.removeItem(at: $0) }
        tempDirs = []
        super.tearDown()
    }

    private func makeTempModelFile() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("neblii-hybrid-voice-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        tempDirs.append(dir)
        let modelURL = try ModelStorageLocator.modelFileURL(tier: .compact2B, baseDirectory: dir)
        try Data(repeating: 0x42, count: 64).write(to: modelURL)
        return modelURL
    }

    func testInteractionModeThinkingFlagsAndEmpatheticPromptGuidelines() {
        XCTAssertFalse(NebliiInteractionMode.quickTask.enablesThinking)
        XCTAssertTrue(NebliiInteractionMode.strategicPlan.enablesThinking)
        XCTAssertFalse(NebliiInteractionMode.empatheticVoice.enablesThinking)

        let prompt = NebliiPlannerPromptBuilder.empatheticVoicePrompt
        let lowered = prompt.lowercased()
        XCTAssertTrue(lowered.contains("neblii"))
        XCTAssertTrue(lowered.contains("1 to 3"))
        XCTAssertTrue(lowered.contains("exact language"))
        XCTAssertTrue(lowered.contains("list_today_tasks"))
        XCTAssertTrue(lowered.contains("create_task"))
        XCTAssertTrue(lowered.contains("add_subtasks_to_task"))
        XCTAssertTrue(lowered.contains("create_action_plan"))
        for forbidden in ["qwen", "mlx", "2b", "4b", "runtime", "voice analysis"] {
            XCTAssertFalse(lowered.contains(forbidden), "Found forbidden term '\(forbidden)' in empatheticVoicePrompt")
        }
    }

    @MainActor
    func testEngineEmpatheticModeSendsTextOnlyAndRecordsCleanMemory() async throws {
        let modelURL = try makeTempModelFile()
        let runtime = HybridVoiceMockRuntime()
        await runtime.enqueueReplies([
            "You sound rushed today. Let us take a quick breath before the next block.",
            "Done, I organized your strategic plan."
        ])

        let container = try NebliiModelContainerFactory.makeContainer(inMemory: true)
        let suiteName = "group.neblii.hybrid.engine.\(UUID().uuidString)"
        addTeardownBlock { UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName) }
        let store = SwiftDataNebliiTaskStore(
            modelContext: container.mainContext,
            sharedDefaults: NebliiSharedDefaults(suiteName: suiteName)
        )
        let engine = NebliiPlannerEngine(
            runtime: runtime,
            capabilities: NebliiDeviceCapabilities(physicalMemoryBytes: 8_000_000_000, isSimulator: false),
            observeMemoryWarnings: false,
            minimumModelBytes: 16
        )

        let empatheticResponse = try await engine.send(
            NebliiMultimodalRequest(text: "I feel overwhelmed with so many tasks today"),
            modelURL: modelURL,
            taskStore: store,
            mode: .empatheticVoice
        )

        XCTAssertFalse(empatheticResponse.usedThinkingMode)
        let reconfiguresAfterFirst = await runtime.reconfiguredCalls
        XCTAssertEqual(reconfiguresAfterFirst.count, 1)
        XCTAssertEqual(reconfiguresAfterFirst.first?.thinking, false)
        XCTAssertEqual(reconfiguresAfterFirst.first?.prompt, NebliiPlannerPromptBuilder.empatheticVoicePrompt)

        let firstSentHistory = await runtime.sentPartsHistory
        let firstSentParts = try XCTUnwrap(firstSentHistory.first)
        XCTAssertEqual(firstSentParts, [.text("I feel overwhelmed with so many tasks today")])

        _ = try await engine.send(
            NebliiMultimodalRequest(text: "Ahora arma el plan semanal"),
            modelURL: modelURL,
            taskStore: store,
            mode: .strategicPlan
        )
        let reconfiguresAfterSecond = await runtime.reconfiguredCalls
        XCTAssertEqual(reconfiguresAfterSecond.count, 2)
        XCTAssertEqual(reconfiguresAfterSecond.last?.thinking, true)
        XCTAssertTrue(
            reconfiguresAfterSecond.last?.prompt.contains("I feel overwhelmed with so many tasks today") == true
        )
        XCTAssertTrue(reconfiguresAfterSecond.last?.prompt.contains("You sound rushed today.") == true)
    }

    @MainActor
    func testOrbVisualStateResolvePrioritizesEmpatheticListeningAndSpeaking() {
        XCTAssertEqual(
            NebliiAIOrbVisualState.resolve(
                hasError: true, isListening: true, isListeningEmpathy: true,
                isThinking: true, isSpeaking: true, downloadState: .ready(modelURL: URL(fileURLWithPath: "/tmp/m")),
                hasStatus: true
            ),
            .error
        )
        XCTAssertEqual(
            NebliiAIOrbVisualState.resolve(
                hasError: false, isListening: true, isListeningEmpathy: true,
                isThinking: true, isSpeaking: true, downloadState: .notDownloaded, hasStatus: false
            ),
            .listeningEmpathy
        )
        XCTAssertEqual(
            NebliiAIOrbVisualState.resolve(
                hasError: false, isListening: false, isListeningEmpathy: false,
                isThinking: false, isSpeaking: true,
                downloadState: .downloading(progress: 0.5, bytesWritten: 1, totalBytes: 2),
                hasStatus: true
            ),
            .speaking
        )
        XCTAssertEqual(
            NebliiAIOrbVisualState.resolve(
                hasError: false, isListening: false, isListeningEmpathy: false,
                isThinking: true, isSpeaking: true, downloadState: .notDownloaded, hasStatus: false
            ),
            .thinking
        )

        _ = NebliiAIOrbStateView(state: .listeningEmpathy).body
        _ = NebliiAIOrbStateView(state: .speaking).body
        _ = AICompanionHeroStageView(
            visualState: .listeningEmpathy,
            isThinking: false,
            isListeningVoice: false,
            hasDraftText: false,
            isComposerFocused: false,
            onSelectPrompt: { _ in },
            onStartEmpatheticVoice: {},
            onStopEmpatheticVoice: {}
        ).body
    }

    @MainActor
    func testViewModelNativeSTTRoutingHandlesQuickDictationAndEmpatheticOrbCheckIn() async throws {
        let modelURL = try makeTempModelFile()
        let modelDir = modelURL.deletingLastPathComponent().deletingLastPathComponent()
        let runtime = HybridVoiceMockRuntime()
        await runtime.enqueueReplies(["Se nota que traes mil cosas encima. Empecemos con solo cinco minutos."])

        let caps = NebliiDeviceCapabilities(physicalMemoryBytes: 8_000_000_000, isSimulator: false)
        let engine = NebliiPlannerEngine(
            runtime: runtime,
            capabilities: caps,
            taskToolRegistry: NebliiTaskToolRegistry(),
            observeMemoryWarnings: false,
            minimumModelBytes: 16
        )
        let service = NebliiCompanionService(
            downloadManager: NebliiModelDownloadManager(
                tier: .compact2B,
                baseDirectory: modelDir,
                transport: HybridVoiceMockTransport(),
                minimumValidModelBytes: 16
            ),
            engine: engine,
            deviceCapabilities: caps
        )
        let voiceResponder = MockNebliiVoiceSpeechResponder()
        let container = try NebliiModelContainerFactory.makeContainer(inMemory: true)
        let suiteName = "group.neblii.hybrid.vm.\(UUID().uuidString)"
        addTeardownBlock { UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName) }

        let voiceClient = EmpatheticStreamingVoiceClient(
            transcripts: ["I have a thousand things on my plate", "I have a thousand things on my plate today"]
        )
        let viewModel = AICompanionViewModel(
            voiceClient: voiceClient,
            sharedDefaults: NebliiSharedDefaults(suiteName: suiteName),
            companionService: service,
            voiceResponder: voiceResponder
        )
        viewModel.selectedLanguage = .spanish
        viewModel.attachModelContextIfNeeded(container.mainContext)

        await viewModel.startVoiceCapture()
        XCTAssertEqual(viewModel.draftText, "I have a thousand things on my plate today")
        XCTAssertTrue(voiceResponder.spokenUtterances.isEmpty)

        let started = await viewModel.startEmpatheticVoiceCapture()
        XCTAssertTrue(started)
        XCTAssertTrue(viewModel.isListeningEmpathy)
        try? await Task.sleep(nanoseconds: 25_000_000)

        await viewModel.finishEmpatheticVoiceCapture(existingTasks: [], referenceDate: Date())
        XCTAssertFalse(viewModel.isListeningEmpathy)
        XCTAssertEqual(voiceResponder.spokenUtterances.count, 1)
        XCTAssertEqual(
            voiceResponder.spokenUtterances.first?.text,
            "Se nota que traes mil cosas encima. Empecemos con solo cinco minutos."
        )
        XCTAssertEqual(voiceResponder.spokenUtterances.first?.localeIdentifier, "es-MX")
        XCTAssertTrue(viewModel.isSpeakingReply)

        let sentHistory = await runtime.sentPartsHistory
        let sentParts = try XCTUnwrap(sentHistory.last)
        XCTAssertEqual(sentParts, [.text("I have a thousand things on my plate today")])

        let reconfigures = await runtime.reconfiguredCalls
        XCTAssertEqual(reconfigures.first?.thinking, false)
        XCTAssertEqual(reconfigures.first?.prompt, NebliiPlannerPromptBuilder.empatheticVoicePrompt)

        viewModel.clearConversation()
        XCTAssertFalse(viewModel.isSpeakingReply)
        XCTAssertGreaterThanOrEqual(voiceResponder.stopCallCount, 1)
    }
}
