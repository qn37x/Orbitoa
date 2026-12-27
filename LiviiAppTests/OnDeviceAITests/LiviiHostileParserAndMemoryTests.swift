import Foundation
import XCTest

@testable import LiviiApp

private final class StubTaskStoreHandler: LiviiTaskStoreServing, @unchecked Sendable {
    var createdTasks: [LiviiCreatedTaskSummary] = []
    var proposedPlans: [LiviiProposedActionPlan] = []
    var proposedWorkspacePlans: [LiviiProposedWorkspacePlan] = []

    func listTodayTasks() async throws -> [LiviiTaskSnapshot] { [] }

    func createTask(_ request: LiviiCreateTaskRequest) async throws -> LiviiCreatedTaskSummary {
        let summary = LiviiCreatedTaskSummary(
            id: UUID(),
            title: request.title,
            emoji: request.emoji,
            durationMinutes: request.durationMinutes,
            scheduledStartISO: request.scheduledStartISO,
            subtaskCount: request.subtasks.count
        )
        createdTasks.append(summary)
        return summary
    }

    func addSubtasks(taskID: UUID, steps: [String]) async throws -> LiviiCreatedTaskSummary {
        LiviiCreatedTaskSummary(
            id: taskID,
            title: "Updated",
            emoji: "✅",
            durationMinutes: 30,
            scheduledStartISO: nil,
            subtaskCount: steps.count
        )
    }

    func proposeActionPlan(_ plan: LiviiProposedActionPlan) async throws -> LiviiProposedActionPlan {
        proposedPlans.append(plan)
        return plan
    }

    func getWorkspaceSnapshot(scope: String) async throws -> LiviiWorkspaceSnapshot {
        _ = scope
        return LiviiWorkspaceSnapshot(tasks: [], routines: [], focusSessions: [])
    }

    func proposeWorkspaceChanges(_ plan: LiviiProposedWorkspacePlan) async throws -> LiviiProposedWorkspacePlan {
        proposedWorkspacePlans.append(plan)
        return plan
    }

    func snapshotCreatedTasks() async -> [LiviiCreatedTaskSummary] { createdTasks }
    func snapshotProposedActionPlans() async -> [LiviiProposedActionPlan] { proposedPlans }
    func snapshotProposedWorkspacePlans() async -> [LiviiProposedWorkspacePlan] { proposedWorkspacePlans }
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
        await registry.register(handler)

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
        XCTAssertEqual(LiviiActionPlanParser.stripThinkingBlocks(from: unclosed), "")
        XCTAssertTrue(LiviiInferenceFailureClassifier.isTruncatedReasoningReply(unclosed))

        let mixedCase = "<THINK>Internal reasoning\nstep 2</THINK>  Listo, tu plan está en calma. "
        XCTAssertEqual(
            LiviiActionPlanParser.stripThinkingBlocks(from: mixedCase),
            "Listo, tu plan está en calma."
        )

        let unclosedThought = "<thought>Step 1: check calendar..."
        XCTAssertTrue(LiviiInferenceFailureClassifier.isTruncatedReasoningReply(unclosedThought))
    }

    func testEmptyArraysRejectedGracefully() async {
        let registry = LiviiTaskToolRegistry()
        let handler = StubTaskStoreHandler()
        await registry.register(handler)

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
        await registry.register(handler)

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
            runtimeFactory: { runtime },
            minimumModelBytes: 64,
            observeMemoryWarnings: false
        )

        // 1. Idle memory warning releases loaded session immediately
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

        // 2. Reentrant memory warning fired mid-turn defers release until turn finishes, then next turn reloads
        await runtime.setSendHook {
            await engine.handleMemoryWarning()
        }
        let store = StubTaskStoreHandler()
        let firstReply = try await engine.sendTurn(
            parts: [.text("Organize my morning")],
            modelURL: modelURL,
            taskStore: store
        )
        XCTAssertEqual(firstReply.replyText, "Calm plan ready.")
        let warningCountAfterTurn = await engine.memoryWarningCount
        let loadedAfterDeferredRelease = await engine.isSessionLoaded
        XCTAssertEqual(warningCountAfterTurn, 2)
        XCTAssertFalse(loadedAfterDeferredRelease)

        // Subsequent turn recovers cleanly by reloading the session
        await runtime.setSendHook(nil)
        let secondReply = try await engine.sendTurn(
            parts: [.text("Plan afternoon")],
            modelURL: modelURL,
            taskStore: store
        )
        XCTAssertEqual(secondReply.replyText, "Calm plan ready.")
        let loadedAfterRecovery = await engine.isSessionLoaded
        XCTAssertTrue(loadedAfterRecovery)
    }
}
