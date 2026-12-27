import Foundation
import SwiftData
import XCTest

@testable import LiviiApp

private actor ThinkingModeMockRuntime: LiviiInferenceRuntime {
    var initializedPrompts: [String] = []
    var reconfiguredCalls: [(prompt: String, thinking: Bool)] = []
    var resetPrompts: [String] = []
    var replies: [String] = []

    func enqueueReplies(_ values: [String]) {
        replies = values
    }

    func initialize(configuration: LiviiRuntimeConfiguration, systemPrompt: String) async throws {
        initializedPrompts.append(systemPrompt)
    }

    func send(parts: [LiviiMessagePart]) async throws -> String {
        replies.isEmpty ? "Done." : replies.removeFirst()
    }

    func resetConversation(systemPrompt: String) async throws {
        resetPrompts.append(systemPrompt)
    }

    func reconfigureConversation(systemPrompt: String, enableThinking: Bool) async throws {
        reconfiguredCalls.append((prompt: systemPrompt, thinking: enableThinking))
    }

    func close() async {}
}

final class LiviiConversationMemoryTests: XCTestCase {
    private var tempDirectoryURL: URL?

    override func tearDown() {
        if let tempDirectoryURL {
            try? FileManager.default.removeItem(at: tempDirectoryURL)
        }
        tempDirectoryURL = nil
        super.tearDown()
    }

    func testMemoryWindowBoundsTurnsStripsThinkBlocksAndAugmentsSystemPrompt() {
        var window = LiviiConversationMemoryWindow(maxTurns: 2, maxCharactersPerEntry: 80)
        XCTAssertEqual(window.augmentedSystemPrompt(basePrompt: "Base"), "Base")

        window.recordTurn(userText: "First turn", assistantReply: "First reply")
        window.recordTurn(
            userText: "Second turn",
            assistantReply: "<think>Internal reasoning step</think>\nSecond reply"
        )
        window.recordTurn(
            userText: "Third turn",
            assistantReply: "Third reply <think>unclosed tail"
        )

        XCTAssertEqual(window.turns.count, 2)
        XCTAssertEqual(window.turns.first?.userText, "Second turn")
        XCTAssertEqual(window.turns.first?.assistantReply, "Second reply")
        XCTAssertEqual(window.turns.last?.userText, "Third turn")
        XCTAssertEqual(window.turns.last?.assistantReply, "Third reply")

        let augmented = window.augmentedSystemPrompt(basePrompt: "Base")
        XCTAssertTrue(augmented.hasPrefix("Base\n\nRecent conversation context"))
        XCTAssertFalse(augmented.contains("First turn"))
        XCTAssertFalse(augmented.contains("<think>"))
        XCTAssertFalse(augmented.contains("Internal reasoning"))
        XCTAssertTrue(augmented.contains("User: Second turn"))
        XCTAssertTrue(augmented.contains("Assistant: Third reply"))

        window.clear()
        XCTAssertTrue(window.turns.isEmpty)
        XCTAssertEqual(window.augmentedSystemPrompt(basePrompt: "Base"), "Base")
    }

    @MainActor
    func testPlannerEnginePreservesContextAcrossThinkingModeSwitchAndClearsOnReset() async throws {
        let modelURL = try makeTemporaryModelFile()
        let runtime = ThinkingModeMockRuntime()
        await runtime.enqueueReplies([
            "<think>Checking morning slot</think>Planned morning deep work at 9 AM.",
            "Split your project into 3 milestones.",
            "Fresh start confirmed."
        ])

        let container = try LiviiModelContainerFactory.makeContainer(inMemory: true)
        let suiteName = "group.livii.memory.\(UUID().uuidString)"
        addTeardownBlock {
            UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName)
        }
        let store = SwiftDataLiviiTaskStore(
            modelContext: container.mainContext,
            sharedDefaults: LiviiSharedDefaults(suiteName: suiteName)
        )
        let engine = LiviiPlannerEngine(
            runtime: runtime,
            capabilities: LiviiDeviceCapabilities(physicalMemoryBytes: 8_000_000_000, isSimulator: false),
            observeMemoryWarnings: false,
            minimumModelBytes: 16
        )

        let firstResponse = try await engine.send(
            LiviiMultimodalRequest(text: "Schedule deep work tomorrow morning"),
            modelURL: modelURL,
            taskStore: store,
            enableThinking: false
        )
        XCTAssertEqual(firstResponse.replyText, "Planned morning deep work at 9 AM.")

        _ = try await engine.send(
            LiviiMultimodalRequest(text: "Now break down my launch week strategically"),
            modelURL: modelURL,
            taskStore: store,
            enableThinking: true
        )

        let reconfigures = await runtime.reconfiguredCalls
        XCTAssertEqual(reconfigures.count, 1)
        XCTAssertEqual(reconfigures.first?.thinking, true)
        XCTAssertTrue(reconfigures.first?.prompt.contains("Schedule deep work tomorrow morning") == true)
        XCTAssertTrue(reconfigures.first?.prompt.contains("Planned morning deep work at 9 AM.") == true)
        XCTAssertFalse(reconfigures.first?.prompt.contains("<think>") == true)

        try await engine.resetConversation()
        _ = try await engine.send(
            LiviiMultimodalRequest(text: "Plan a brand new week"),
            modelURL: modelURL,
            taskStore: store,
            enableThinking: true
        )

        let updatedReconfigures = await runtime.reconfiguredCalls
        XCTAssertEqual(updatedReconfigures.count, 2)
        XCTAssertFalse(updatedReconfigures.last?.prompt.contains("Schedule deep work tomorrow morning") == true)
    }

    private func makeTemporaryModelFile() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("LiviiMemoryTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        tempDirectoryURL = dir
        let fileURL = dir.appendingPathComponent("livii-test.safetensors")
        try Data(repeating: 0x42, count: 64).write(to: fileURL)
        return fileURL
    }
}
