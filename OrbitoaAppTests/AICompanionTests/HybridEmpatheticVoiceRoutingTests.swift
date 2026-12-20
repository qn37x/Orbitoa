import Foundation
import SwiftData
import SwiftUI
import XCTest

@testable import OrbitoaApp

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

private final class HybridVoiceMockAudioSession: GemmaAudioRecordingSession, @unchecked Sendable {
    private let lock = NSLock()
    let wavData: Data
    private var _startCount = 0
    private var _stopCount = 0

    var startCount: Int { lock.withLock { _startCount } }
    var stopCount: Int { lock.withLock { _stopCount } }

    init(wavData: Data) {
        self.wavData = wavData
    }

    func requestMicrophonePermission() async -> Bool { true }
    func startRecording(to fileURL: URL) throws { lock.withLock { _startCount += 1 } }
    func stopRecording() throws -> Data {
        lock.withLock { _stopCount += 1 }
        return wavData
    }
    func cancelRecording() {}
}

private actor HybridVoiceMockRuntime: GemmaInferenceRuntime {
    private(set) var initializedPrompts: [String] = []
    private(set) var reconfiguredCalls: [(prompt: String, thinking: Bool)] = []
    private(set) var sentPartsHistory: [[GemmaMessagePart]] = []
    var replies: [String] = []

    func enqueueReplies(_ values: [String]) {
        replies = values
    }

    func initialize(configuration: GemmaRuntimeConfiguration, systemPrompt: String) async throws {
        initializedPrompts.append(systemPrompt)
    }

    func send(parts: [GemmaMessagePart]) async throws -> String {
        sentPartsHistory.append(parts)
        return replies.isEmpty ? "Te escucho cansado. Respira hondo y elige solo un paso pequeño." : replies.removeFirst()
    }

    func resetConversation(systemPrompt: String) async throws {}

    func reconfigureConversation(systemPrompt: String, enableThinking: Bool) async throws {
        reconfiguredCalls.append((prompt: systemPrompt, thinking: enableThinking))
    }

    func close() async {}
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
            .appendingPathComponent("orbitoa-hybrid-voice-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        tempDirs.append(dir)
        let modelURL = try ModelStorageLocator.modelFileURL(baseDirectory: dir)
        try Data(repeating: 0x42, count: 64).write(to: modelURL)
        return modelURL
    }

    private func makeWAVData(durationSeconds: Int) -> Data {
        let pcmByteCount = max(32, durationSeconds * GemmaAudioFormatSpec.bytesPerSecond)
        return GemmaAudioWAVProcessor.makeWAVData(fromPCM16Data: Data(repeating: 0x1A, count: pcmByteCount))
    }

    func testInteractionModeThinkingFlagsAndEmpatheticPromptGuidelines() {
        XCTAssertFalse(GemmaInteractionMode.quickTask.enablesThinking)
        XCTAssertTrue(GemmaInteractionMode.strategicPlan.enablesThinking)
        XCTAssertFalse(GemmaInteractionMode.empatheticVoice.enablesThinking)

        let prompt = GemmaPlannerPromptBuilder.empatheticVoicePrompt
        let lowered = prompt.lowercased()
        XCTAssertTrue(lowered.contains("orbitoa"))
        XCTAssertTrue(lowered.contains("1 a 3 frases"))
        XCTAssertTrue(lowered.contains("es-mx"))
        XCTAssertTrue(lowered.contains("list_today_tasks"))
        XCTAssertTrue(lowered.contains("create_task"))
        XCTAssertTrue(lowered.contains("add_subtasks_to_task"))
        XCTAssertTrue(lowered.contains("create_action_plan"))
        for forbidden in ["gemma", "litert", "2b", "runtime", "análisis de voz"] {
            XCTAssertFalse(lowered.contains(forbidden), "Found forbidden term '\(forbidden)' in empatheticVoicePrompt")
        }
    }

    @MainActor
    func testEngineEmpatheticModeCapsAudioToSingleTwentySecondClipAndRecordsCleanMemory() async throws {
        let modelURL = try makeTempModelFile()
        let runtime = HybridVoiceMockRuntime()
        await runtime.enqueueReplies([
            "Suenas con mucha prisa hoy. Hagamos una pausa breve antes del siguiente bloque.",
            "Listo, organicé tu plan estratégico."
        ])

        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let suiteName = "group.orbitoa.hybrid.engine.\(UUID().uuidString)"
        addTeardownBlock { UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName) }
        let store = SwiftDataGemmaTaskStore(
            modelContext: container.mainContext,
            sharedDefaults: OrbitoaSharedDefaults(suiteName: suiteName)
        )
        let engine = GemmaPlannerEngine(
            runtime: runtime,
            capabilities: GemmaDeviceCapabilities(physicalMemoryBytes: 8_000_000_000, isSimulator: false),
            observeMemoryWarnings: false,
            minimumModelBytes: 16
        )

        let longClip = GemmaAudioClip(
            wavData: makeWAVData(durationSeconds: 30),
            durationSeconds: 30.0,
            sampleRate: 16_000,
            channelCount: 1,
            chunkIndex: 0,
            totalChunks: 2
        )
        let extraClip = GemmaAudioClip(
            wavData: makeWAVData(durationSeconds: 5),
            durationSeconds: 5.0,
            sampleRate: 16_000,
            channelCount: 1,
            chunkIndex: 1,
            totalChunks: 2
        )

        let empatheticResponse = try await engine.send(
            GemmaMultimodalRequest(text: "", audioClips: [longClip, extraClip]),
            modelURL: modelURL,
            taskStore: store,
            mode: .empatheticVoice
        )

        XCTAssertFalse(empatheticResponse.usedThinkingMode)
        let reconfiguresAfterFirst = await runtime.reconfiguredCalls
        XCTAssertEqual(reconfiguresAfterFirst.count, 1)
        XCTAssertEqual(reconfiguresAfterFirst.first?.thinking, false)
        XCTAssertEqual(reconfiguresAfterFirst.first?.prompt, GemmaPlannerPromptBuilder.empatheticVoicePrompt)

        let firstSentParts = try XCTUnwrap(await runtime.sentPartsHistory.first)
        let sentAudioPayloads = firstSentParts.compactMap { part -> Data? in
            if case .audio(let data) = part { return data }
            return nil
        }
        XCTAssertEqual(sentAudioPayloads.count, 1)
        let sentDuration = GemmaAudioWAVProcessor.durationSeconds(forWAVData: sentAudioPayloads[0])
        XCTAssertEqual(sentDuration, 20.0, accuracy: 0.05)

        // Switching to strategicPlan verifies memory recorded "[Nota de voz emocional]" without raw audio bytes.
        _ = try await engine.send(
            GemmaMultimodalRequest(text: "Ahora arma el plan semanal"),
            modelURL: modelURL,
            taskStore: store,
            mode: .strategicPlan
        )
        let reconfiguresAfterSecond = await runtime.reconfiguredCalls
        XCTAssertEqual(reconfiguresAfterSecond.count, 2)
        XCTAssertEqual(reconfiguresAfterSecond.last?.thinking, true)
        XCTAssertTrue(reconfiguresAfterSecond.last?.prompt.contains("[Nota de voz emocional]") == true)
        XCTAssertTrue(reconfiguresAfterSecond.last?.prompt.contains("Suenas con mucha prisa hoy.") == true)
    }

    @MainActor
    func testOrbVisualStateResolvePrioritizesEmpatheticListeningAndSpeaking() {
        XCTAssertEqual(
            OrbitoaAIOrbVisualState.resolve(
                hasError: true, isListening: true, isListeningEmpathy: true,
                isThinking: true, isSpeaking: true, downloadState: .ready(URL(fileURLWithPath: "/tmp/m")),
                hasStatus: true
            ),
            .error
        )
        XCTAssertEqual(
            OrbitoaAIOrbVisualState.resolve(
                hasError: false, isListening: true, isListeningEmpathy: true,
                isThinking: true, isSpeaking: true, downloadState: .notDownloaded, hasStatus: false
            ),
            .listeningEmpathy
        )
        XCTAssertEqual(
            OrbitoaAIOrbVisualState.resolve(
                hasError: false, isListening: false, isListeningEmpathy: false,
                isThinking: false, isSpeaking: true,
                downloadState: .downloading(progress: 0.5, bytesWritten: 1, totalBytes: 2),
                hasStatus: true
            ),
            .speaking
        )
        XCTAssertEqual(
            OrbitoaAIOrbVisualState.resolve(
                hasError: false, isListening: false, isListeningEmpathy: false,
                isThinking: true, isSpeaking: true, downloadState: .notDownloaded, hasStatus: false
            ),
            .thinking
        )

        _ = OrbitoaAIOrbStateView(state: .listeningEmpathy).body
        _ = OrbitoaAIOrbStateView(state: .speaking).body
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
    func testViewModelHybridRoutingSeparatesQuickSTTFromEmpatheticOrbVoiceAndSpeechReply() async throws {
        let modelURL = try makeTempModelFile()
        let modelDir = modelURL.deletingLastPathComponent()
        let runtime = HybridVoiceMockRuntime()
        await runtime.enqueueReplies(["Se nota que traes mil cosas encima. Empecemos con solo cinco minutos."])

        let audioSession = HybridVoiceMockAudioSession(wavData: makeWAVData(durationSeconds: 4))
        let recorder = GemmaAudioRecorder(session: audioSession)
        let caps = GemmaDeviceCapabilities(physicalMemoryBytes: 8_000_000_000, isSimulator: false)
        let engine = GemmaPlannerEngine(
            runtime: runtime,
            capabilities: caps,
            taskToolRegistry: GemmaTaskToolRegistry(),
            observeMemoryWarnings: false,
            minimumModelBytes: 16
        )
        let service = GemmaCompanionService(
            downloadManager: ModelDownloadManager(
                baseDirectory: modelDir,
                transport: HybridVoiceMockTransport(),
                minimumValidModelBytes: 16
            ),
            audioRecorder: recorder,
            engine: engine,
            deviceCapabilities: caps
        )
        let voiceResponder = MockOrbitoaVoiceSpeechResponder()
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let suiteName = "group.orbitoa.hybrid.vm.\(UUID().uuidString)"
        addTeardownBlock { UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName) }

        let viewModel = AICompanionViewModel(
            voiceClient: MockTaskVoiceCaptureClient(sampleTranscript: "Comprar fruta a las 6"),
            sharedDefaults: OrbitoaSharedDefaults(suiteName: suiteName),
            gemmaService: service,
            voiceResponder: voiceResponder
        )
        viewModel.selectedLanguage = .spanish
        viewModel.attachModelContextIfNeeded(container.mainContext)

        // 1. Quick dictation uses native STT into draftText and does not trigger spoken reply.
        await viewModel.startVoiceCapture()
        XCTAssertEqual(viewModel.draftText, "Comprar fruta a las 6")
        XCTAssertTrue(voiceResponder.spokenUtterances.isEmpty)
        XCTAssertEqual(audioSession.startCount, 0)

        // 2. Orb long-press triggers empathetic native-audio capture + .empatheticVoice + voiceResponder.speak.
        let started = await viewModel.startEmpatheticVoiceCapture()
        XCTAssertTrue(started)
        XCTAssertTrue(viewModel.isListeningEmpathy)
        XCTAssertEqual(audioSession.startCount, 1)

        await viewModel.finishEmpatheticVoiceCapture(existingTasks: [], referenceDate: Date())
        XCTAssertFalse(viewModel.isListeningEmpathy)
        XCTAssertEqual(audioSession.stopCount, 1)
        XCTAssertEqual(voiceResponder.spokenUtterances.count, 1)
        XCTAssertEqual(
            voiceResponder.spokenUtterances.first?.text,
            "Se nota que traes mil cosas encima. Empecemos con solo cinco minutos."
        )
        XCTAssertEqual(voiceResponder.spokenUtterances.first?.localeIdentifier, "es-MX")
        XCTAssertTrue(viewModel.isSpeakingReply)

        let reconfigures = await runtime.reconfiguredCalls
        XCTAssertEqual(reconfigures.first?.thinking, false)
        XCTAssertEqual(reconfigures.first?.prompt, GemmaPlannerPromptBuilder.empatheticVoicePrompt)

        viewModel.clearConversation()
        XCTAssertFalse(viewModel.isSpeakingReply)
        XCTAssertGreaterThanOrEqual(voiceResponder.stopCallCount, 1)
    }
}
