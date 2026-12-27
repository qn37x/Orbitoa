import Foundation
import XCTest

@testable import LiviiApp

private actor MockStructuredCompleter: LiviiStructuredTextCompleting {
    var response: String?
    var callCount = 0

    init(response: String?) {
        self.response = response
    }

    func completeJSON(systemPrompt: String, userPrompt: String, maxTokens: Int) async throws -> String? {
        _ = (systemPrompt, userPrompt, maxTokens)
        callCount += 1
        return response
    }
}

final class LiviiTaskSuggestionEngineTests: XCTestCase {
    func testAISuggestTasksParsesJSONAndFiltersDuplicatesAndFiller() async {
        let raw = """
        <think>Considering grocery list items.</think>
        ```json
        [
          {"title": "Buy olive oil and garlic", "durationMinutes": 15, "priority": "medium"},
          {"title": "Review to-do list", "durationMinutes": 15, "priority": "low"},
          {"title": "Pick up eggs and spinach", "durationMinutes": 20, "priority": "high"},
          {"title": "Restock oat milk", "durationMinutes": 10, "priority": "low"}
        ]
        ```
        """
        let completer = MockStructuredCompleter(response: raw)
        let engine = LiviiTaskSuggestionEngine(completer: completer)
        let context = LiviiListSuggestionContext(
            listName: "Groceries",
            listDetails: "Weekly market run",
            listCategory: "Errands",
            existingTaskTitles: ["Pick up eggs and spinach"]
        )

        let results = await engine.suggestTasks(for: context, maxCount: 3)

        XCTAssertEqual(results.map(\.title), ["Buy olive oil and garlic", "Restock oat milk"])
        XCTAssertEqual(results.first?.durationMinutes, 15)
        XCTAssertEqual(results.last?.priority, .low)
    }

    func testAISuggestTasksReturnsEmptyWhenModelFindsNothingRelevant() async {
        let completer = MockStructuredCompleter(response: "[]")
        let engine = LiviiTaskSuggestionEngine(completer: completer)
        let context = LiviiListSuggestionContext(listName: "Completed Sprint", existingTaskTitles: ["Ship release"])

        let results = await engine.suggestTasks(for: context)
        XCTAssertTrue(results.isEmpty)
    }

    func testOfflineListSuggestionsRespectStrictRelevanceGate() async {
        let completer = MockStructuredCompleter(response: nil)
        let engine = LiviiTaskSuggestionEngine(completer: completer)

        let groceryContext = LiviiListSuggestionContext(
            listName: "Groceries",
            existingTaskTitles: ["Check pantry and fridge staples before shopping"]
        )
        let grocerySuggestions = await engine.suggestTasks(for: groceryContext, maxCount: 3)
        XCTAssertFalse(grocerySuggestions.isEmpty)
        XCTAssertFalse(grocerySuggestions.contains { $0.title.lowercased().contains("pantry") })

        // Vague/unmatched list must return empty rather than unrelated household chores.
        let vagueContext = LiviiListSuggestionContext(listName: "Misc", listCategory: "General")
        let vagueSuggestions = await engine.suggestTasks(for: vagueContext)
        XCTAssertTrue(vagueSuggestions.isEmpty)

        // Empty context with no list and no tasks must return empty.
        let emptyContext = LiviiListSuggestionContext(listName: nil)
        let emptySuggestions = await engine.suggestTasks(for: emptyContext)
        XCTAssertTrue(emptySuggestions.isEmpty)
    }

    func testAISubtasksRejectGenericFillerDuplicatesAndParentEcho() async {
        let raw = """
        [
          "Set up your space and gather what you need",
          "Export crash logs from TestFlight",
          "Prepare v1.2 launch checklist",
          "Verify App Store screenshots for 6.9-inch display",
          "Wrap up and celebrate checking it off",
          "Write release notes"
        ]
        """
        let completer = MockStructuredCompleter(response: raw)
        let engine = LiviiTaskSuggestionEngine(completer: completer)
        let context = LiviiSubtaskSuggestionContext(
            title: "Prepare v1.2 launch checklist",
            listName: "Product Launch",
            existingSubtasks: ["Write release notes"]
        )

        let steps = await engine.suggestSubtasks(for: context, maxCount: 4)
        XCTAssertEqual(steps, [
            "Export crash logs from TestFlight",
            "Verify App Store screenshots for 6.9-inch display"
        ])
    }

    func testAtomicTasksReturnEmptyWithoutCallingModel() async {
        let completer = MockStructuredCompleter(response: "[\"Step A\", \"Step B\"]")
        let engine = LiviiTaskSuggestionEngine(completer: completer)

        for atomicTitle in ["Drink water", "Take medication", "Take out the trash", "Lock door"] {
            let steps = await engine.suggestSubtasks(for: LiviiSubtaskSuggestionContext(title: atomicTitle))
            XCTAssertTrue(steps.isEmpty, "Expected empty subtasks for atomic task '\(atomicTitle)'")
        }

        let calls = await completer.callCount
        XCTAssertEqual(calls, 0)
    }

    @MainActor
    func testTodoInboxViewModelAndTaskComposerIntegration() async {
        let completer = MockStructuredCompleter(
            response: "[{\"title\":\"Confirm airport transfer\",\"durationMinutes\":10,\"priority\":\"high\"}]"
        )
        let engine = LiviiTaskSuggestionEngine(completer: completer)
        let list = TaskList(name: "Tokyo Trip", details: "Autumn itinerary", category: "Travel")
        let inboxVM = TodoInboxViewModel()
        inboxVM.selectList(list.id)

        await inboxVM.refreshSuggestedTasks(
            lists: [list],
            tasks: [],
            showSuggestedTasks: true,
            seed: 0,
            engine: engine
        )
        XCTAssertEqual(inboxVM.suggestedTasks.map(\.title), ["Confirm airport transfer"])
        XCTAssertFalse(inboxVM.isLoadingSuggestions)

        if let firstID = inboxVM.suggestedTasks.first?.id {
            inboxVM.removeSuggestedTask(id: firstID)
        }
        XCTAssertTrue(inboxVM.suggestedTasks.isEmpty)

        let emptyCompleter = MockStructuredCompleter(response: "[]")
        let emptyEngine = LiviiTaskSuggestionEngine(completer: emptyCompleter)
        let composerVM = TaskComposerViewModel(voiceClient: MockTaskVoiceCaptureClient())
        composerVM.title = "Renew passport online"
        await composerVM.generateAISubtaskSuggestions(listName: "Admin", engine: emptyEngine)
        XCTAssertTrue(composerVM.draftSubtasks.isEmpty)
        XCTAssertNotNil(composerVM.breakdownFeedbackMessage)
    }

    func testAISuggestTasksDecodesFlexibleJSONKeys() async {
        let raw = """
        [
          {"task": "Pack travel adapter and power bank", "duration": 15, "priority": "high"},
          {"name": "Download offline city map", "duration_minutes": 10, "priority": "medium"},
          {"text": "Confirm hotel check-in window", "duration": "20", "priority": "low"}
        ]
        """
        let completer = MockStructuredCompleter(response: raw)
        let engine = LiviiTaskSuggestionEngine(completer: completer)
        let context = LiviiListSuggestionContext(listName: "Trip to Kyoto", listCategory: "Travel")

        let results = await engine.suggestTasks(for: context, maxCount: 3)
        XCTAssertEqual(results.map(\.title), [
            "Pack travel adapter and power bank",
            "Download offline city map",
            "Confirm hotel check-in window"
        ])
        XCTAssertEqual(results.map(\.durationMinutes), [15, 10, 20])
        XCTAssertEqual(results.map(\.priority), [.high, .medium, .low])
    }

    func testAISuggestTasksAndSubtasksParseBulletListFallback() async {
        let rawTasks = """
        - Buy avocados and sourdough bread
        2. Restock sparkling water and coffee beans
        """
        let taskEngine = LiviiTaskSuggestionEngine(completer: MockStructuredCompleter(response: rawTasks))
        let taskContext = LiviiListSuggestionContext(listName: "Groceries")
        let suggested = await taskEngine.suggestTasks(for: taskContext, maxCount: 3)
        XCTAssertEqual(suggested.map(\.title), [
            "Buy avocados and sourdough bread",
            "Restock sparkling water and coffee beans"
        ])

        let rawSubtasks = """
        1. Export quarterly receipts from bank portal
        - Categorize software and travel expenses
        """
        let subtaskEngine = LiviiTaskSuggestionEngine(completer: MockStructuredCompleter(response: rawSubtasks))
        let subtaskContext = LiviiSubtaskSuggestionContext(title: "Prepare Q4 tax summary")
        let steps = await subtaskEngine.suggestSubtasks(for: subtaskContext, maxCount: 4)
        XCTAssertEqual(steps, [
            "Export quarterly receipts from bank portal",
            "Categorize software and travel expenses"
        ])
    }

    func testTruncatedThinkOutputFallsBackCleanly() async {
        let truncated = "<think>Analyzing the user's grocery list [eggs, milk] to propose..."
        let engine = LiviiTaskSuggestionEngine(completer: MockStructuredCompleter(response: truncated))

        let groceryContext = LiviiListSuggestionContext(listName: "Groceries")
        let tasks = await engine.suggestTasks(for: groceryContext, maxCount: 3)
        XCTAssertFalse(tasks.isEmpty)

        let subtaskContext = LiviiSubtaskSuggestionContext(
            title: "Prepare quarterly sprint report",
            notes: "Include roadmap milestones, metrics, and demo slides"
        )
        let subtasks = await engine.suggestSubtasks(for: subtaskContext, maxCount: 4)
        XCTAssertFalse(subtasks.isEmpty)
    }

    func testSpanishOfflineSuggestionsAndStrictRelevanceGate() async {
        let engine = LiviiTaskSuggestionEngine(completer: MockStructuredCompleter(response: nil))

        let spanishContext = LiviiListSuggestionContext(
            listName: "Supermercado",
            listDetails: "Compras semanales de comida"
        )
        let spanishSuggestions = await engine.suggestTasks(for: spanishContext, maxCount: 3)
        XCTAssertFalse(spanishSuggestions.isEmpty)
        XCTAssertTrue(spanishSuggestions.allSatisfy {
            LiviiTaskSuggestionEngine.isLikelySpanishSignal($0.title)
        })

        let vagueSpanishContext = LiviiListSuggestionContext(listName: "Varios")
        let vagueResults = await engine.suggestTasks(for: vagueSpanishContext, maxCount: 3)
        XCTAssertTrue(vagueResults.isEmpty)
    }
}
