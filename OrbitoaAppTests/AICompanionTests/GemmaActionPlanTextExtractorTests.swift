import Foundation
import XCTest
@testable import OrbitoaApp

final class GemmaActionPlanTextExtractorTests: XCTestCase {
    func testExtractsVisualPlanFromVerboseMarkdownLaunchStrategy() {
        let userPrompt =
            "I want you to help me make a launch strategy for my to-do and calendar. "
            + "Local and privacy-first app I want to make organic content to fill a paid $5 dollar waitlist."
        let verboseReply = """
        ¡Hola! Aquí tienes un plan de acción dividido en fases:

        ### Fase 1: Preparación y Pre-Lanzamiento (4-6 semanas)

        **Paso 1: Definir tu Propuesta Única de Valor (PUV)**
        * **Acción:** Define claramente qué hace a tu app local y privacy-first superior.
        * **Resultado:** Un mensaje central conciso.

        **Paso 2: Crear Activos de Contenido Fundamentales**
        * **Acción:** Desarrolla 5-7 piezas de contenido de valor inicial.
        * **Resultado:** Material listo para compartir.

        **Paso 3: Establecer la Infraestructura del Waitlist**
        * **Acción:** Configura una landing page simple que capture correos y pago de $5.

        **Resumen de prioridades:**
        **Educar $\\rightarrow$ Capturar $\\rightarrow$ Convencer $\\rightarrow$ Escalar.**
        """

        let plan = GemmaActionPlanTextExtractor.extractPlanIfStructured(
            from: verboseReply,
            userRequestText: userPrompt
        )

        XCTAssertNotNil(plan)
        XCTAssertEqual(plan?.planTitle, "Launch Strategy")
        XCTAssertEqual(plan?.tasks.count, 3)
        XCTAssertEqual(plan?.tasks[0].title, "Definir tu Propuesta Única de Valor (PUV)")
        XCTAssertEqual(plan?.tasks[0].subtasks.count, 1)
        XCTAssertEqual(plan?.tasks[0].resolvedPriority, .high)
        XCTAssertEqual(plan?.tasks[2].resolvedPriority, .medium)

        if let plan {
            let summary = GemmaActionPlanTextExtractor.compactSummary(for: plan, userRequestText: userPrompt)
            XCTAssertTrue(summary.contains("3 main tasks"))
            XCTAssertFalse(summary.contains("###"))
        }
    }

    func testSanitizeDisplayMarkdownReplacesLatexArrowsAndHeadings() {
        let raw = "### Fase 1\nEducar $\\rightarrow$ Capturar $\\to$ Escalar"
        let cleaned = GemmaActionPlanTextExtractor.sanitizeDisplayMarkdown(raw)
        XCTAssertEqual(cleaned, "**Fase 1**\nEducar → Capturar → Escalar")
    }

    func testDoesNotExtractPlanFromShortConversationalReply() {
        let reply = "Sure! Tell me what you want to prioritize today and I will organize it."
        let plan = GemmaActionPlanTextExtractor.extractPlanIfStructured(
            from: reply,
            userRequestText: "Hi Orbitoa"
        )
        XCTAssertNil(plan)
    }

    func testPlannerEngineSynthesizesVisualPlanCardsWhenModelSkipsToolCall() async throws {
        let tempModel = FileManager.default.temporaryDirectory
            .appendingPathComponent("orbitoa-plan-fallback-\(UUID().uuidString).bin")
        try Data(repeating: 0x01, count: 128).write(to: tempModel)
        defer { try? FileManager.default.removeItem(at: tempModel) }

        let verboseReply = """
        ### Phase 1: Prep
        **Step 1: Define positioning**
        * **Action:** Write privacy-first positioning statement.
        * **Action:** Identify top 3 user pain points.

        **Step 2: Build waitlist page**
        * **Action:** Set up $5 paid waitlist checkout.
        """
        let mockRuntime = OrbitoaPlanFallbackMockRuntime(reply: verboseReply)
        let store = OrbitoaPlanFallbackMockStore()
        let engine = GemmaPlannerEngine(
            runtime: mockRuntime,
            capabilities: GemmaDeviceCapabilities(
                physicalMemoryBytes: 8 * 1024 * 1024 * 1024,
                isSimulator: false
            ),
            observeMemoryWarnings: false,
            minimumModelBytes: 64
        )

        let response = try await engine.send(
            GemmaMultimodalRequest(text: "Help me build a launch strategy for my waitlist"),
            modelURL: tempModel,
            taskStore: store,
            mode: .strategicPlan
        )

        XCTAssertEqual(response.proposedPlans.count, 1)
        XCTAssertEqual(response.proposedPlans.first?.tasks.count, 2)
        XCTAssertLessThan(response.replyText.count, 200)
        XCTAssertFalse(response.replyText.contains("###"))
    }
}

private actor OrbitoaPlanFallbackMockRuntime: GemmaInferenceRuntime {
    let reply: String

    init(reply: String) {
        self.reply = reply
    }

    func initialize(configuration: GemmaRuntimeConfiguration, systemPrompt: String) async throws {}
    func send(parts: [GemmaMessagePart]) async throws -> String { reply }
    func resetConversation(systemPrompt: String) async throws {}
    func close() async {}
}

private actor OrbitoaPlanFallbackMockStore: GemmaTaskStoreServing {
    func createTask(_ input: GemmaCreateTaskInput) async throws -> GemmaCreatedTaskResult {
        GemmaCreatedTaskResult(
            taskID: UUID().uuidString,
            title: input.title,
            emoji: input.emoji,
            badgeColorHex: input.colorHex,
            durationMinutes: input.durationMinutes,
            scheduledStartISO: input.scheduledStartISO,
            sectionRaw: "todo",
            subtaskCount: input.subtasks?.count ?? 0
        )
    }

    func addSubtasks(taskID: String, steps: [String]) async throws -> GemmaAddedSubtasksResult {
        GemmaAddedSubtasksResult(taskID: taskID, addedCount: steps.count, totalSubtaskCount: steps.count)
    }

    func listTodayTasks() async throws -> [GemmaTodayTaskSummary] { [] }
    func recordedCreatedTasks() async -> [GemmaCreatedTaskResult] { [] }
    func proposeActionPlan(_ plan: GemmaProposedActionPlan) async throws -> GemmaProposedActionPlan { plan }
    func recordedProposedPlans() async -> [GemmaProposedActionPlan] { [] }
}
