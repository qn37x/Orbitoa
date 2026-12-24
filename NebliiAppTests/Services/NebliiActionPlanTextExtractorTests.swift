@testable import NebliiApp
import Foundation
import XCTest

final class NebliiActionPlanTextExtractorTests: XCTestCase {
    func testExtractsVisualPlanFromVerboseMarkdownLaunchStrategy() {
        let userPrompt =
            "I want you to help me make a launch strategy for my to-do and calendar. "
            + "Local and privacy-first app I want to make organic content to fill a paid $5 dollar waitlist."
        let verboseReply = """
        Hello! Here is an action plan divided into phases:

        ### Phase 1: Preparation and Pre-Launch (4-6 weeks)

        **Step 1: Define Your Unique Value Proposition (UVP)**
        * **Action:** Clearly define what makes your local-first privacy app stand out.
        * **Result:** A concise core message.

        **Step 2: Create Foundational Content Assets**
        * **Action:** Develop 5-7 initial high-value content pieces.
        * **Result:** Ready-to-share material.

        **Step 3: Set Up Waitlist Infrastructure**
        * **Action:** Build a simple landing page capturing emails and $5 deposits.

        **Priority Summary:**
        **Educate $\\rightarrow$ Capture $\\rightarrow$ Convert $\\rightarrow$ Scale.**
        """

        let plan = NebliiActionPlanTextExtractor.extractPlanIfStructured(
            from: verboseReply,
            userRequestText: userPrompt
        )

        XCTAssertNotNil(plan)
        XCTAssertEqual(plan?.planTitle, "Launch Strategy")
        XCTAssertEqual(plan?.tasks.count, 3)
        XCTAssertEqual(plan?.tasks[0].title, "Define Your Unique Value Proposition (UVP)")
        XCTAssertEqual(plan?.tasks[0].subtasks.count, 1)
        XCTAssertEqual(plan?.tasks[0].resolvedPriority, .high)
        XCTAssertEqual(plan?.tasks[2].resolvedPriority, .medium)

        if let plan {
            let summary = NebliiActionPlanTextExtractor.compactSummary(for: plan, userRequestText: userPrompt)
            XCTAssertTrue(summary.contains("3 main tasks"))
            XCTAssertFalse(summary.contains("###"))
        }
    }

    func testSanitizeDisplayMarkdownReplacesLatexArrowsAndHeadings() {
        let raw = "### Phase 1\nEducate $\\rightarrow$ Capture $\\to$ Scale"
        let cleaned = NebliiActionPlanTextExtractor.sanitizeDisplayMarkdown(raw)
        XCTAssertEqual(cleaned, "**Phase 1**\nEducate → Capture → Scale")
    }

    func testDoesNotExtractPlanFromShortConversationalReply() {
        let reply = "Sure! Tell me what you want to prioritize today and I will organize it."
        let plan = NebliiActionPlanTextExtractor.extractPlanIfStructured(
            from: reply,
            userRequestText: "Hi Neblii"
        )
        XCTAssertNil(plan)
    }

    func testPlannerEngineSynthesizesVisualPlanCardsWhenModelSkipsToolCall() async throws {
        let tempModel = FileManager.default.temporaryDirectory
            .appendingPathComponent("neblii-plan-fallback-\(UUID().uuidString).bin")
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
        let mockRuntime = PlanFallbackMockRuntime(reply: verboseReply)
        let store = PlanFallbackMockStore()
        let engine = NebliiPlannerEngine(
            runtime: mockRuntime,
            capabilities: NebliiDeviceCapabilities(
                physicalMemoryBytes: 8 * 1024 * 1024 * 1024,
                availableMemoryBytes: 4 * 1024 * 1024 * 1024,
                isSimulator: false
            ),
            observeMemoryWarnings: false,
            minimumModelBytes: 64
        )

        let response = try await engine.send(
            NebliiMultimodalRequest(text: "Help me build a launch strategy for my waitlist"),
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

private actor PlanFallbackMockRuntime: NebliiInferenceRuntime {
    let reply: String

    init(reply: String) {
        self.reply = reply
    }

    func initialize(configuration: NebliiRuntimeConfiguration, systemPrompt: String) async throws {}
    func send(parts: [NebliiMessagePart]) async throws -> String { reply }
    func resetConversation(systemPrompt: String) async throws {}
    func close() async {}
}

private actor PlanFallbackMockStore: NebliiTaskStoreServing {
    func listTodayTasks() async throws -> [NebliiTaskSummary] { [] }
    // swiftlint:disable:next function_parameter_count
    func createTask(
        title: String,
        emoji: String,
        colorHex: String,
        durationMinutes: Int,
        scheduledStartISO: String?,
        subtasks: [String]
    ) async throws -> NebliiCreatedTaskResult {
        NebliiCreatedTaskResult(
            id: UUID().uuidString,
            title: title,
            emoji: emoji,
            durationMinutes: durationMinutes,
            scheduledStartISO: scheduledStartISO,
            subtaskCount: subtasks.count
        )
    }

    func addSubtasks(taskID: String, steps: [String]) async throws -> NebliiSubtasksAddedResult {
        NebliiSubtasksAddedResult(taskID: taskID, addedCount: steps.count)
    }

    func proposeActionPlan(
        planTitle: String,
        tasks: [NebliiProposedPlanTask]
    ) async throws -> NebliiProposedActionPlan {
        NebliiProposedActionPlan(planTitle: planTitle, tasks: tasks)
    }

    func recordedCreatedTasks() async -> [NebliiCreatedTaskResult] { [] }
    func recordedProposedPlans() async -> [NebliiProposedActionPlan] { [] }

    func testCompactSummaryAndConfirmationsMatchSpanishInputLanguage() {
        let plan = NebliiProposedActionPlan(
            planTitle: "Plan de lanzamiento",
            tasks: [
                NebliiProposedPlanTask(
                    title: "Definir audiencia",
                    emoji: "🎯",
                    priorityRaw: "high",
                    durationMinutes: 30,
                    subtasks: ["Entrevistar usuarios", "Redactar propuesta"]
                )
            ]
        )
        let summary = NebliiActionPlanTextExtractor.compactSummary(
            for: plan,
            userRequestText: "Ayúdame a organizar mi plan para el lanzamiento de mañana"
        )
        XCTAssertTrue(summary.contains("Organicé tu plan"))
        XCTAssertTrue(summary.contains("1 tarea principal"))
        XCTAssertTrue(summary.contains("2 subtareas"))

        let preview = NebliiInferenceResponse.planPreviewConfirmationText(
            for: [plan],
            userRequestText: "Quiero organizar las tareas para hoy"
        )
        XCTAssertTrue(preview.contains("Organicé"))

        let created = [NebliiCreatedTaskResult(title: "Comprar leche", emoji: "🛒")]
        let confirm = NebliiInferenceResponse.positiveConfirmationText(
            for: created,
            userRequestText: "Agrega comprar leche para mañana"
        )
        XCTAssertTrue(confirm.contains("Neblii agregó"))
    }

    func testLiveTranscriptAccumulatorPreservesPriorSpeechAcrossPauseResets() {
        var accumulator = LiveTranscriptAccumulator()
        XCTAssertEqual(accumulator.ingest("Quiero organizar"), "Quiero organizar")
        XCTAssertEqual(
            accumulator.ingest("Quiero organizar mi día de mañana"),
            "Quiero organizar mi día de mañana"
        )
        // Simulate on-device STT resetting after a pause with a brand-new segment.
        XCTAssertEqual(
            accumulator.ingest("y comprar leche"),
            "Quiero organizar mi día de mañana y comprar leche"
        )
        XCTAssertEqual(
            accumulator.ingest("y comprar leche en el súper"),
            "Quiero organizar mi día de mañana y comprar leche en el súper"
        )
        // Simulate an empty intermediate callback during silence — must never wipe prior text.
        XCTAssertEqual(
            accumulator.ingest("   "),
            "Quiero organizar mi día de mañana y comprar leche en el súper"
        )
    }
}
