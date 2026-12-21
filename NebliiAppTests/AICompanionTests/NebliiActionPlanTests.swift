import Foundation
import SwiftData
import XCTest

@testable import NebliiApp

final class NebliiActionPlanTests: XCTestCase {
    func testThinkingModeDetectorInfersAutomaticallyForStrategicAndMultiTaskPrompts() {
        XCTAssertFalse(
            NebliiThinkingModeDetector.shouldEnableThinking(text: "Comprar leche")
        )
        XCTAssertFalse(
            NebliiThinkingModeDetector.shouldEnableThinking(text: "Buy milk at 5pm")
        )
        XCTAssertTrue(
            NebliiThinkingModeDetector.shouldEnableThinking(
                text: "Ayúdame con la estrategia de lanzamiento de mi app"
            )
        )
        XCTAssertTrue(
            NebliiThinkingModeDetector.shouldEnableThinking(
                text: "Finish onboarding, record demo video, publish landing page"
            )
        )
        XCTAssertTrue(
            NebliiThinkingModeDetector.shouldEnableThinking(
                text: "Clean desk and reply to investors then prepare pitch deck"
            )
        )
        XCTAssertTrue(
            NebliiThinkingModeDetector.shouldEnableThinking(
                text: "Quick note",
                userRequestedDeepPlan: true
            )
        )
    }

    @MainActor
    func testLiveVoiceCaptureStreamsPartialWordsAndPreservesTextOnStop() async {
        let client = MockTaskVoiceCaptureClient(
            isAuthorized: true,
            sampleTranscript: "Launch Neblii beta and send invites",
            partialTranscripts: [
                "Launch",
                "Launch Neblii",
                "Launch Neblii beta"
            ]
        )
        let viewModel = AICompanionViewModel(voiceClient: client)
        viewModel.selectedLanguage = .spanish
        XCTAssertEqual(viewModel.selectedLanguage.localeIdentifier, "es-MX")

        await viewModel.startVoiceCapture()
        XCTAssertFalse(viewModel.isListeningVoice)
        XCTAssertEqual(viewModel.draftText, "Launch Neblii beta and send invites")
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

    func testThoughtSanitizerRemovesClosedAndStreamingQwenThinkBlocks() {
        let closedThink = "<think>Step 1: analyze launch plan.</think>\nOrganicé tu plan en 3 tareas principales."
        XCTAssertEqual(
            NebliiThoughtSanitizer.stripThoughtBlocks(from: closedThink),
            "Organicé tu plan en 3 tareas principales."
        )

        let extracted = NebliiThoughtSanitizer.extractThoughtAndReply(from: closedThink)
        XCTAssertEqual(extracted.thought, "Step 1: analyze launch plan.")
        XCTAssertEqual(extracted.visibleReply, "Organicé tu plan en 3 tareas principales.")

        let partialStream = "Listo.\n<think>Evaluando bloqueos restantes sin cerrar"
        XCTAssertEqual(
            NebliiThoughtSanitizer.stripThoughtBlocks(from: partialStream),
            "Listo."
        )

        let onlyUnclosedThink = "<think>Pensando internamente en prioridades..."
        XCTAssertEqual(NebliiThoughtSanitizer.stripThoughtBlocks(from: onlyUnclosedThink), "")

        let legacyThought = "<thought>Internal check.</thought>  Bloque agregado."
        XCTAssertEqual(NebliiThoughtSanitizer.stripThoughtBlocks(from: legacyThought), "Bloque agregado.")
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
        let decoded = try JSONDecoder().decode(NebliiDecodedActionPlanPayload.self, from: rawPayload)
        XCTAssertEqual(decoded.planTitle, "Estrategia de lanzamiento")
        XCTAssertEqual(decoded.tasks.count, 2)
        XCTAssertEqual(decoded.tasks[0].resolvedPriority, .high)
        XCTAssertEqual(decoded.tasks[0].subtasks.count, 2)
        XCTAssertEqual(decoded.tasks[1].resolvedPriority, .medium)
    }

    @MainActor
    func testActionPlanProposesWithoutPersistingUntilConfirmed() async throws {
        let schema = Schema([NebliiTask.self, SubTask.self, TaskList.self])
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: [config])
        let store = SwiftDataNebliiTaskStore(modelContext: container.mainContext)

        let plan = NebliiProposedActionPlan(
            planTitle: "Estrategia de lanzamiento",
            tasks: [
                NebliiProposedPlanTask(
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

        let persistedBeforeConfirm = try container.mainContext.fetch(FetchDescriptor<NebliiTask>())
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
