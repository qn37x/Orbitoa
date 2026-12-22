import Foundation
import XCTest

@testable import OrbitoaApp

private actor ToolFailureFallbackRuntime: GemmaInferenceRuntime {
    private var toolsEnabled = true
    private(set) var includeToolsHistory: [Bool] = []

    func initialize(configuration: GemmaRuntimeConfiguration, systemPrompt: String) async throws {
        _ = configuration
        _ = systemPrompt
        toolsEnabled = true
    }

    func send(parts: [GemmaMessagePart]) async throws -> String {
        _ = parts
        if toolsEnabled {
            throw NSError(
                domain: "LiteRTLM",
                code: -1,
                userInfo: [NSLocalizedDescriptionKey: "Failed to parse tool call payload"]
            )
        }
        return "Here is a 3-step organic content launch strategy for your $5 waitlist and Kickstarter."
    }

    func resetConversation(systemPrompt: String) async throws {
        _ = systemPrompt
        toolsEnabled = true
    }

    func reconfigureConversation(
        systemPrompt: String, enableThinking: Bool, includeTools: Bool
    ) async throws {
        _ = systemPrompt
        _ = enableThinking
        toolsEnabled = includeTools
        includeToolsHistory.append(includeTools)
    }

    func close() async {}
}

private actor NoOpFallbackTaskStore: GemmaTaskStoreServing {
    func createTask(_ input: GemmaCreateTaskInput) async throws -> GemmaCreatedTaskResult {
        GemmaCreatedTaskResult(
            id: UUID(),
            title: input.title,
            emoji: input.emoji,
            colorHex: input.colorHex,
            durationMinutes: input.durationMinutes,
            scheduledStartISO: input.scheduledStartISO,
            subtaskCount: input.subtasks?.count ?? 0
        )
    }

    func addSubtasks(taskID: String, steps: [String]) async throws -> GemmaAddedSubtasksResult {
        GemmaAddedSubtasksResult(taskID: taskID, addedCount: steps.count, totalSubtaskCount: steps.count)
    }

    func listTodayTasks() async throws -> [GemmaTodayTaskSummary] { [] }

    func proposeActionPlan(_ plan: GemmaProposedActionPlan) async throws -> GemmaProposedActionPlan { plan }

    func recordedCreatedTasks() async -> [GemmaCreatedTaskResult] { [] }

    func recordedProposedPlans() async -> [GemmaProposedActionPlan] { [] }
}

final class GemmaToolFallbackTests: XCTestCase {
    func testStrategicPromptRecoversWithPlainTextFallbackWhenToolCallingFails() async throws {
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("orbitoa-tool-fallback-\(UUID().uuidString).litertlm")
        let dummyModel = Data(repeating: 0x42, count: 1024)
        try dummyModel.write(to: tempURL)
        defer { try? FileManager.default.removeItem(at: tempURL) }

        let runtime = ToolFailureFallbackRuntime()
        let engine = GemmaPlannerEngine(
            runtime: runtime,
            capabilities: GemmaDeviceCapabilities(physicalMemoryBytes: 8_000_000_000, isSimulator: false),
            observeMemoryWarnings: false,
            minimumModelBytes: 64
        )
        let store = NoOpFallbackTaskStore()

        let request = GemmaMultimodalRequest(
            text: "Help me make a launch strategy for my local to-do app and paid $5 waitlist to fill Kickstarter."
        )
        let response = try await engine.send(
            request,
            modelURL: tempURL,
            taskStore: store,
            mode: .strategicPlan
        )

        XCTAssertTrue(response.replyText.contains("launch strategy"))
        let history = await runtime.includeToolsHistory
        XCTAssertTrue(history.contains(false))
    }
}
