import Foundation
import SwiftData
import XCTest
@testable import OrbitoaApp

final class GemmaActionPlanTests: XCTestCase {
    func testThinkingModeDetectorActivatesForStrategicPromptsAndLongAudio() {
        XCTAssertFalse(
            GemmaThinkingModeDetector.shouldEnableThinking(
                text: "Comprar leche",
                audioClips: [],
                userRequestedDeepPlan: false
            )
        )
        XCTAssertTrue(
            GemmaThinkingModeDetector.shouldEnableThinking(
                text: "Ayúdame con la estrategia de lanzamiento de mi app",
                audioClips: [],
                userRequestedDeepPlan: false
            )
        )
        XCTAssertTrue(
            GemmaThinkingModeDetector.shouldEnableThinking(
                text: "Hola",
                audioClips: [],
                userRequestedDeepPlan: true
            )
        )
        let longClip = GemmaAudioClip(wavData: Data([0x52, 0x49, 0x46, 0x46]), durationSeconds: 18.0)
        XCTAssertTrue(
            GemmaThinkingModeDetector.shouldEnableThinking(
                text: "",
                audioClips: [longClip],
                userRequestedDeepPlan: false
            )
        )
    }

    func testThoughtSanitizerRemovesLeakedThoughtBlocks() {
        let raw = "<thought>Step 1: analyze launch plan.</thought>\nOrganicé tu plan en 3 tareas principales."
        XCTAssertEqual(
            GemmaThoughtSanitizer.stripThoughtBlocks(from: raw),
            "Organicé tu plan en 3 tareas principales."
        )
    }

    func testActionPlanPayloadDecodesJSONArrayString() throws {
        let rawPayload = Data(
            """
            {
              "plan_title": "Estrategia de lanzamiento",
              "tasks_json": "[{\\"title\\":\\"Preparar App Store\\",\\"emoji\\":\\"🚀\\",\\"priority\\":\\"high\\",\\"durationMinutes\\":45,\\"subtasks\\":[\\"Crear capturas\\",\\"Escribir descripción\\"]},{\\"title\\":\\"Campaña inicial\\",\\"emoji\\":\\"📣\\",\\"priority\\":\\"medium\\",\\"durationMinutes\\":30,\\"subtasks\\":[\\"Grabar demo\\",\\"Publicar en redes\\"]}]"
            }
            """.utf8
        )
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
