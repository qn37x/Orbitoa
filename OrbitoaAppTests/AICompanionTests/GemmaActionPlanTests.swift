import Foundation
import SwiftData
import XCTest

@testable import OrbitoaApp

final class GemmaActionPlanTests: XCTestCase {
    func testThinkingModeDetectorInfersAutomaticallyForStrategicAndMultiTaskPrompts() {
        XCTAssertFalse(
            GemmaThinkingModeDetector.shouldEnableThinking(
                text: "Comprar leche",
                audioClips: []
            )
        )
        XCTAssertFalse(
            GemmaThinkingModeDetector.shouldEnableThinking(
                text: "Buy milk at 5pm",
                audioClips: []
            )
        )
        XCTAssertTrue(
            GemmaThinkingModeDetector.shouldEnableThinking(
                text: "Ayúdame con la estrategia de lanzamiento de mi app",
                audioClips: []
            )
        )
        XCTAssertTrue(
            GemmaThinkingModeDetector.shouldEnableThinking(
                text: "Finish onboarding, record demo video, publish landing page",
                audioClips: []
            )
        )
        XCTAssertTrue(
            GemmaThinkingModeDetector.shouldEnableThinking(
                text: "Clean desk and reply to investors then prepare pitch deck",
                audioClips: []
            )
        )
        let longClip = GemmaAudioClip(
            wavData: Data([0x52, 0x49, 0x46, 0x46]),
            durationSeconds: 11.0,
            sampleRate: 16_000,
            channelCount: 1,
            chunkIndex: 0,
            totalChunks: 1
        )
        XCTAssertTrue(
            GemmaThinkingModeDetector.shouldEnableThinking(
                text: "",
                audioClips: [longClip]
            )
        )
    }

    @MainActor
    func testLiveVoiceCaptureStreamsPartialWordsAndPreservesTextOnStop() async {
        let client = MockTaskVoiceCaptureClient(
            isAuthorized: true,
            sampleTranscript: "Launch Orbitoa beta and send invites",
            partialTranscripts: [
                "Launch",
                "Launch Orbitoa",
                "Launch Orbitoa beta"
            ]
        )
        let viewModel = AICompanionViewModel(voiceClient: client)
        viewModel.selectedLanguage = .spanish
        XCTAssertEqual(viewModel.selectedLanguage.localeIdentifier, "es-MX")

        await viewModel.startVoiceCapture()
        XCTAssertFalse(viewModel.isListeningVoice)
        XCTAssertEqual(viewModel.draftText, "Launch Orbitoa beta and send invites")
        XCTAssertEqual(viewModel.orbMood, .happy)

        let streamingClient = StreamingHoldVoiceCaptureClient(
            partialTranscript: "Prepare launch checklist"
        )
        let stopVM = AICompanionViewModel(voiceClient: streamingClient)
        stopVM.beginVoiceCapture()
        try? await Task.sleep(nanoseconds: 50_000_000)
        XCTAssertTrue(stopVM.isListeningVoice)
        XCTAssertEqual(stopVM.draftText, "Prepare launch checklist")
        stopVM.stopVoiceCapture()
        XCTAssertFalse(stopVM.isListeningVoice)
        XCTAssertEqual(stopVM.draftText, "Prepare launch checklist")
        XCTAssertEqual(stopVM.orbMood, .happy)
    }

    func testThoughtSanitizerRemovesLeakedThoughtBlocks() {
        let raw = "<thought>Step 1: analyze launch plan.</thought>\nOrganicé tu plan en 3 tareas principales."
        XCTAssertEqual(
            GemmaThoughtSanitizer.stripThoughtBlocks(from: raw),
            "Organicé tu plan en 3 tareas principales."
        )
    }

    func testActionPlanPayloadDecodesJSONArrayString() throws {
        let tasksJSON = "["
            + "{\"title\":\"Preparar App Store\",\"emoji\":\"🚀\",\"priority\":\"high\","
            + "\"durationMinutes\":45,\"subtasks\":[\"Crear capturas\",\"Escribir descripción\"]},"
            + "{\"title\":\"Campaña inicial\",\"emoji\":\"📣\",\"priority\":\"medium\","
            + "\"durationMinutes\":30,\"subtasks\":[\"Grabar demo\",\"Publicar en redes\"]}"
            + "]"
        let payloadDict: [String: String] = [
            "plan_title": "Estrategia de lanzamiento",
            "tasks_json": tasksJSON
        ]
        let rawPayload = try JSONSerialization.data(withJSONObject: payloadDict)
        let decoded = try JSONDecoder().decode(GemmaDecodedActionPlanPayload.self, from: rawPayload)
        XCTAssertEqual(decoded.planTitle, "Estrategia de lanzamiento")
        XCTAssertEqual(decoded.tasks.count, 2)
        XCTAssertEqual(decoded.tasks[0].resolvedPriority, .high)
        XCTAssertEqual(decoded.tasks[0].subtasks.count, 2)
        XCTAssertEqual(decoded.tasks[1].resolvedPriority, .medium)
    }

    @MainActor
    func testActionPlanProposesWithoutPersistingUntilConfirmed() async throws {
        let schema = Schema([OrbitoaTask.self, SubTask.self, TaskList.self])
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: [config])
        let store = SwiftDataGemmaTaskStore(modelContext: container.mainContext)

        let plan = GemmaProposedActionPlan(
            planTitle: "Estrategia de lanzamiento",
            tasks: [
                GemmaProposedPlanTask(
                    title: "Landing y prensa",
                    emoji: "🌐",
                    priorityRaw: "high",
                    durationMinutes: 60,
                    subtasks: ["Publicar landing", "Preparar press kit"]
                )
            ]
        )
        let proposed = try await store.proposeActionPlan(plan)
        XCTAssertEqual(proposed.tasks.count, 1)
        let recorded = await store.recordedProposedPlans()
        XCTAssertEqual(recorded.count, 1)

        let persistedBeforeConfirm = try container.mainContext.fetch(FetchDescriptor<OrbitoaTask>())
        XCTAssertTrue(persistedBeforeConfirm.isEmpty)
    }
}

private struct StreamingHoldVoiceCaptureClient: TaskVoiceCaptureClient {
    let partialTranscript: String

    func requestAuthorization() async -> Bool { true }

    func captureSampleTranscript() async throws -> String {
        partialTranscript
    }

    func streamLiveTranscript(
        localeIdentifier: String?,
        onPartialTranscript: @escaping @Sendable (String) -> Void
    ) async throws -> String {
        onPartialTranscript(partialTranscript)
        try await Task.sleep(nanoseconds: 5_000_000_000)
        return partialTranscript
    }
}
