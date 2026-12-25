import Foundation

public extension TodoInboxViewModel {
    /// Returns the name of the currently selected list, if any.
    func selectedListName(in lists: [TaskList]) -> String? {
        guard let selectedID = criteria.selectedListID else { return nil }
        return lists.first(where: { $0.id == selectedID })?.name
    }

    /// Stable key identifying when list-aware AI suggestions should refresh.
    func suggestionRequestKey(
        lists: [TaskList],
        tasks: [NebliiTask],
        showSuggestedTasks: Bool,
        seed: Int,
        modelReady: Bool? = nil
    ) -> String {
        let isModelReady = modelReady ?? NebliiModelDownloadManager.shared.state.isReady
        let selectedList = criteria.selectedListID.flatMap { id in lists.first { $0.id == id } }
        let listKey = selectedList?.id.uuidString ?? criteria.selectedListID?.uuidString ?? "all"
        let listName = selectedList?.name ?? ""
        let listDetails = selectedList?.details ?? ""
        let listCategory = selectedList?.category ?? criteria.selectedCategory ?? ""
        let scopedTasks: [NebliiTask] = if let selectedList {
            tasks.filter { $0.listID == selectedList.id }
        } else {
            tasks
        }
        let activeTitles = scopedTasks
            .filter { !$0.isCompleted }
            .prefix(6)
            .map(\.title)
            .joined(separator: ",")
        return [
            "\(showSuggestedTasks)",
            "\(isModelReady)",
            listKey,
            listName,
            listDetails,
            listCategory,
            activeTitles,
            "\(tasks.count)",
            "\(lists.count)",
            "\(seed)"
        ].joined(separator: "|")
    }

    /// Builds a relevance context snapshot for the currently selected list and its tasks.
    func makeSuggestionContext(
        lists: [TaskList],
        tasks: [NebliiTask]
    ) -> NebliiListSuggestionContext {
        let selectedList = criteria.selectedListID.flatMap { id in lists.first { $0.id == id } }
        let scopedTasks: [NebliiTask] = if let selectedList {
            tasks.filter { $0.listID == selectedList.id }
        } else {
            tasks
        }
        let activeTitles = scopedTasks.filter { !$0.isCompleted }.map(\.title)
        let completedTitles = scopedTasks.filter(\.isCompleted).map(\.title)
        return NebliiListSuggestionContext(
            listName: selectedList?.name,
            listDetails: selectedList?.details ?? "",
            listCategory: selectedList?.category ?? criteria.selectedCategory,
            existingTaskTitles: activeTitles,
            completedTaskTitles: completedTitles
        )
    }

    /// Refreshes list-aware suggested tasks using the on-device AI suggestion engine.
    func refreshSuggestedTasks(
        lists: [TaskList],
        tasks: [NebliiTask],
        showSuggestedTasks: Bool,
        seed: Int,
        engine: NebliiTaskSuggestionEngine = .shared
    ) async {
        guard showSuggestedTasks else {
            suggestedTasks = []
            isLoadingSuggestions = false
            return
        }
        let context = makeSuggestionContext(lists: lists, tasks: tasks)
        guard context.hasMeaningfulSignal else {
            suggestedTasks = []
            isLoadingSuggestions = false
            return
        }
        isLoadingSuggestions = true
        let results = await engine.suggestTasks(for: context, refreshSeed: seed)
        guard !Task.isCancelled else { return }
        suggestedTasks = results
        isLoadingSuggestions = false
    }

    /// Removes a suggestion immediately after the user adds it to their list.
    func removeSuggestedTask(id: String) {
        suggestedTasks.removeAll { $0.id == id }
    }
}
