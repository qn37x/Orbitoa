import Foundation
import XCTest

@testable import LiviiApp

private final class StubTaskStoreHandler: LiviiTaskStoreServing, @unchecked Sendable {
    var createdTasks: [LiviiCreatedTaskResult] = []
    var proposedPlans: [LiviiProposedActionPlan] = []
    var proposedWorkspacePlans: [LiviiProposedWorkspacePlan] = []

    func listTodayTasks() async throws -> [LiviiTodayTaskSummary] { [] }

    func createTask(_ input: LiviiCreateTaskInput) async throws -> LiviiCreatedTaskResult {
        let result = LiviiCreatedTaskResult(
            taskID: UUID().uuidString,
            title: input.title,
            emoji: input.emoji,
            badgeColorHex: input.colorHex,
            durationMinutes: input.durationMinutes,
            scheduledStartISO: input.scheduledStartISO,
            sectionRaw: "anytime",
            subtaskCount: input.subtasks?.count ?? 0
        )
        createdTasks.append(result)
        return result
    }

    func addSubtasks(taskID: String, steps: [String]) async throws -> LiviiAddedSubtasksResult {
        LiviiAddedSubtasksResult(taskID: taskID, addedCount: steps.count, totalSubtaskCount: steps.count)
    }

    func recordedCreatedTasks() async -> [LiviiCreatedTaskResult] { createdTasks }

    func proposeActionPlan(_ plan: LiviiProposedActionPlan) async throws -> LiviiProposedActionPlan {
        proposedPlans.append(plan)
        return plan
    }

    func recordedProposedPlans() async -> [LiviiProposedActionPlan] { proposedPlans }

    func proposeWorkspaceChanges(_ plan: LiviiProposedWorkspacePlan) async throws -> LiviiProposedWorkspacePlan {
        proposedWorkspacePlans.append(plan)
        return plan
    }

    func recordedWorkspacePlans() async -> [LiviiProposedWorkspacePlan] { proposedWorkspacePlans }
}

private actor ReentrantMemoryRuntime: LiviiInferenceRuntime {
    private(set) var initializeCount = 0
    private(set) var closeCount = 0
    var onSendHook: (@Sendable () async -> Void)?
    var replyText = "Calm plan ready."

    func setSendHook(_ hook: (@Sendable () async -> Void)?) {
        onSendHook = hook
    }

    func initialize(configuration: LiviiRuntimeConfiguration, systemPrompt: String) async throws {
        _ = (configuration, systemPrompt)
        initializeCount += 1
    }

    func send(parts: [LiviiMessagePart]) async throws -> String {
        _ = parts
        if let onSendHook {
            await onSendHook()
        }
        return replyText
    }

    func resetConversation(systemPrompt: String) async throws {
        _ = systemPrompt
    }

    func close() async {
        closeCount += 1
    }
}

final class LiviiHostileParserAndMemoryTests: XCTestCase {
    func testDispatchRejectsTruncatedJSONCleanlyWithoutCrashing() async {
        let registry = LiviiTaskToolRegistry()
        let handler = StubTaskStoreHandler()
        await registry.setHandler(handler)

        let truncatedPayloads: [(String, String)] = [
            ("create_task", "{\"title\":\"Review Q1"),
            ("create_action_plan", "{\"planTitle\":\"Morning\",\"tasks\":[{\"title\":\"Step 1"),
            ("propose_workspace_changes", "{\"planTitle\":\"Reschedule\",\"operations\":[{\"kind\":\"delete\"")
        ]

        for (toolName, rawJSON) in truncatedPayloads {
            let data = Data(rawJSON.utf8)
            do {
                _ = try await LiviiToolExecutor.dispatch(
                    name: toolName,
                    argumentsJSONData: data,
                    registry: registry
                )
                XCTFail("Expected truncated JSON to fail for \(toolName)")
            } catch {
                XCTAssertTrue(error is DecodingError || error is LiviiTaskToolError)
            }
        }
    }

    func testUnclosedAndMixedCaseThinkTagsStrippedAndDetected() {
        let unclosed = "<think>Analyzing user schedule and priorities without closing"
        XCTAssertEqual(LiviiThoughtSanitizer.stripThoughtBlocks(from: unclosed), "")
        XCTAssertTrue(LiviiInferenceFailureClassifier.isEmptyAfterStrippingThoughts(unclosed))

        let mixedCase = "<THINK>Internal reasoning\nstep 2</THINK>  Listo, tu plan está en calma. "
        XCTAssertEqual(
            LiviiThoughtSanitizer.stripThoughtBlocks(from: mixedCase),
            "Listo, tu plan está en calma."
        )

        let unclosedThought = "<thought>Step 1: check calendar..."
        XCTAssertTrue(LiviiInferenceFailureClassifier.isEmptyAfterStrippingThoughts(unclosedThought))
    }

    func testEmptyArraysRejectedGracefully() async {
        let registry = LiviiTaskToolRegistry()
        let handler = StubTaskStoreHandler()
        await registry.setHandler(handler)

        XCTAssertTrue(LiviiDecodedActionPlanPayload.parseTasksJSON("[]").isEmpty)
        XCTAssertTrue(LiviiDecodedActionPlanPayload.parseTasksJSON("{not valid json").isEmpty)

        let emptyPlanData = Data("{\"planTitle\":\"Empty\",\"tasks\":[]}".utf8)
        do {
            _ = try await LiviiToolExecutor.dispatch(
                name: "create_action_plan",
                argumentsJSONData: emptyPlanData,
                registry: registry
            )
            XCTFail("Empty action plan tasks array should throw")
        } catch {
            XCTAssertTrue(error is LiviiTaskToolError)
        }
    }

    func testMixedSpanishEnglishAndExtraUnknownParametersSucceed() async throws {
        let registry = LiviiTaskToolRegistry()
        let handler = StubTaskStoreHandler()
        await registry.setHandler(handler)

        let hostileMixedJSON = """
        {
          "title": "¿Preparar pitch deck mañana & buy coffee? 🚀",
          "emoji": "🚀",
          "durationMinutes": 45,
          "subtasks": ["Revisar slides en español", "Send follow-up email"],
          "unexpected_extra_flag": true,
          "unknown_nested": {"foo": [1, 2, 3]}
        }
        """

        let resultJSON = try await LiviiToolExecutor.dispatch(
            name: "create_task",
            argumentsJSONData: Data(hostileMixedJSON.utf8),
            registry: registry
        )
        XCTAssertTrue(resultJSON.contains("Preparar pitch deck"))
        XCTAssertEqual(handler.createdTasks.count, 1)
        XCTAssertEqual(handler.createdTasks.first?.subtaskCount, 2)
    }

    func testMemoryWarningIdleAndReentrantDuringActiveTurnRecoversCleanly() async throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("livii-mem-test-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let modelURL = tempDir.appendingPathComponent("mock-model.safetensors")
        try Data(repeating: 0x42, count: 256).write(to: modelURL)

        let runtime = ReentrantMemoryRuntime()
        let engine = LiviiPlannerEngine(
            runtime: runtime,
            observeMemoryWarnings: false,
            minimumModelBytes: 64
        )

        try await engine.prepare(modelURL: modelURL)
        let loadedBeforeIdleWarning = await engine.isSessionLoaded
        XCTAssertTrue(loadedBeforeIdleWarning)

        await engine.handleMemoryWarning()
        let loadedAfterIdleWarning = await engine.isSessionLoaded
        let warningCountAfterIdle = await engine.memoryWarningCount
        let closeCountAfterIdle = await runtime.closeCount
        XCTAssertFalse(loadedAfterIdleWarning)
        XCTAssertEqual(warningCountAfterIdle, 1)
        XCTAssertEqual(closeCountAfterIdle, 1)

        await runtime.setSendHook {
            await engine.handleMemoryWarning()
        }
        let store = StubTaskStoreHandler()
        let firstReply = try await engine.send(
            LiviiMultimodalRequest(text: "Organize my morning"),
            modelURL: modelURL,
            taskStore: store
        )
        XCTAssertEqual(firstReply.replyText, "Calm plan ready.")
        let warningCountAfterTurn = await engine.memoryWarningCount
        let loadedAfterDeferredRelease = await engine.isSessionLoaded
        XCTAssertEqual(warningCountAfterTurn, 2)
        XCTAssertFalse(loadedAfterDeferredRelease)

        await runtime.setSendHook(nil)
        let secondReply = try await engine.send(
            LiviiMultimodalRequest(text: "Plan afternoon"),
            modelURL: modelURL,
            taskStore: store
        )
        XCTAssertEqual(secondReply.replyText, "Calm plan ready.")
        let loadedAfterRecovery = await engine.isSessionLoaded
        XCTAssertTrue(loadedAfterRecovery)
    }
}
