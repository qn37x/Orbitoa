import Foundation
import XCTest

@testable import NebliiApp

private actor MockStructuredCompleter: NebliiStructuredTextCompleting {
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

final class NebliiTaskSuggestionEngineTests: XCTestCase {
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
        let engine = NebliiTaskSuggestionEngine(completer: completer)
        let context = NebliiListSuggestionContext(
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
        let engine = NebliiTaskSuggestionEngine(completer: completer)
        let context = NebliiListSuggestionContext(listName: "Completed Sprint", existingTaskTitles: ["Ship release"])

        let results = await engine.suggestTasks(for: context)
        XCTAssertTrue(results.isEmpty)
    }

    func testOfflineListSuggestionsRespectStrictRelevanceGate() async {
        let completer = MockStructuredCompleter(response: nil)
        let engine = NebliiTaskSuggestionEngine(completer: completer)

        let groceryContext = NebliiListSuggestionContext(
            listName: "Groceries",
            existingTaskTitles: ["Check pantry and fridge staples before shopping"]
        )
        let grocerySuggestions = await engine.suggestTasks(for: groceryContext, maxCount: 3)
        XCTAssertFalse(grocerySuggestions.isEmpty)
        XCTAssertFalse(grocerySuggestions.contains { $0.title.lowercased().contains("pantry") })

        // Vague/unmatched list must return empty rather than unrelated household chores.
        let vagueContext = NebliiListSuggestionContext(listName: "Misc", listCategory: "General")
        let vagueSuggestions = await engine.suggestTasks(for: vagueContext)
        XCTAssertTrue(vagueSuggestions.isEmpty)

        // Empty context with no list and no tasks must return empty.
        let emptyContext = NebliiListSuggestionContext(listName: nil)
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
        let engine = NebliiTaskSuggestionEngine(completer: completer)
        let context = NebliiSubtaskSuggestionContext(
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
        let engine = NebliiTaskSuggestionEngine(completer: completer)

        for atomicTitle in ["Drink water", "Take medication", "Take out the trash", "Lock door"] {
            let steps = await engine.suggestSubtasks(for: NebliiSubtaskSuggestionContext(title: atomicTitle))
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
        let engine = NebliiTaskSuggestionEngine(completer: completer)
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
        let emptyEngine = NebliiTaskSuggestionEngine(completer: emptyCompleter)
        let composerVM = TaskComposerViewModel(voiceClient: MockTaskVoiceCaptureClient())
        composerVM.title = "Renew passport online"
        await composerVM.generateAISubtaskSuggestions(listName: "Admin", engine: emptyEngine)
        XCTAssertTrue(composerVM.draftSubtasks.isEmpty)
        XCTAssertNotNil(composerVM.breakdownFeedbackMessage)
    }
}
