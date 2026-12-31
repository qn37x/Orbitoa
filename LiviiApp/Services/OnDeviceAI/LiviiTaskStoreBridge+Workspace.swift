import Foundation
import SwiftData

public extension SwiftDataLiviiTaskStore {
    func listTodayTasks() async throws -> [LiviiTodayTaskSummary] {
        try await listTodayTasks(startISO: nil, endISO: nil)
    }

    func listTodayTasks(startISO: String?, endISO: String?) async throws -> [LiviiTodayTaskSummary] {
        let allTasks = try fetchAllTasks()
        let startBound = LiviiBadgeColorMapper.parseISO8601Date(startISO, calendar: calendar)
        let endBound = LiviiBadgeColorMapper.parseISO8601Date(endISO, calendar: calendar)
        let filtered: [LiviiTask]
        if startBound != nil || endBound != nil {
            filtered = allTasks.filter { task in
                guard let anchor = task.startTime ?? task.scheduledDate else { return false }
                if let startBound, anchor < startBound { return false }
                if let endBound, anchor > endBound { return false }
                return true
            }
        } else {
            filtered = TodayReshuffleEngine.filterTasks(
                allTasks, forDay: nowProvider(), includeAnytime: true, calendar: calendar
            )
        }
        let sorted = TodayReshuffleEngine.sortTasks(filtered, by: .chronological)
        return sorted.enumerated().map { idx, task in
            let ref = "T\(idx + 1)"
            taskAliasToID[ref] = task.id
            return LiviiTodayTaskSummary(
                ref: ref,
                taskID: task.id.uuidString, title: task.title, emoji: task.emoji,
                durationMinutes: task.durationMinutes,
                scheduledStartISO: task.startTime.map { LiviiBadgeColorMapper.formatISO8601Date($0) },
                scheduledEndISO: task.endTime.map { LiviiBadgeColorMapper.formatISO8601Date($0) },
                sectionRaw: task.sectionRaw, isCompleted: task.isCompleted,
                subtaskCount: task.subtasks.count
            )
        }
    }

    /// Captures a compact alias-addressed snapshot (`L1`… for lists, `T1`… for tasks) for the on-device LLM.
    func fetchWorkspaceSnapshot(scope: String = "active") async throws -> LiviiWorkspaceSnapshot {
        let normalizedScope = scope.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let lists = try fetchAllLists().sorted { $0.sortOrder < $1.sortOrder }
        let allTasks = try fetchAllTasks().sorted { $0.sortOrder < $1.sortOrder }

        let filteredTasks: [LiviiTask]
        switch normalizedScope {
        case "all":
            filteredTasks = allTasks
        case "today":
            filteredTasks = TodayReshuffleEngine.filterTasks(
                allTasks, forDay: nowProvider(), includeAnytime: true, calendar: calendar
            )
        case "inbox", "unassigned":
            filteredTasks = allTasks.filter { !$0.isCompleted && $0.listID == nil }
        default:
            filteredTasks = allTasks.filter { !$0.isCompleted }
        }

        listAliasToID.removeAll()
        taskAliasToID.removeAll()
        var listIDToRef: [UUID: String] = [:]
        var listIDToName: [UUID: String] = [:]

        let listSnapshots: [LiviiWorkspaceListSnapshot] = lists.enumerated().map { idx, list in
            let ref = "L\(idx + 1)"
            listAliasToID[ref] = list.id
            listIDToRef[list.id] = ref
            listIDToName[list.id] = list.name
            let count = allTasks.filter { !$0.isCompleted && $0.listID == list.id }.count
            return LiviiWorkspaceListSnapshot(
                ref: ref, id: list.id, name: list.name, emoji: list.emoji,
                category: list.category, isPinned: list.isPinned, taskCount: count
            )
        }

        let taskSnapshots: [LiviiWorkspaceTaskSnapshot] = filteredTasks.prefix(80).enumerated().map { idx, task in
            let ref = "T\(idx + 1)"
            taskAliasToID[ref] = task.id
            return LiviiWorkspaceTaskSnapshot(
                ref: ref, id: task.id, title: task.title,
                listRef: task.listID.flatMap { listIDToRef[$0] },
                listName: task.listID.flatMap { listIDToName[$0] },
                priorityRaw: task.priorityRaw, durationMinutes: task.durationMinutes,
                sectionRaw: task.sectionRaw, isScheduled: task.scheduledDate != nil || task.startTime != nil,
                isCompleted: task.isCompleted, subtaskCount: task.subtasks.count
            )
        }

        return LiviiWorkspaceSnapshot(lists: listSnapshots, tasks: taskSnapshots)
    }

    /// Resolves short session aliases (`T1`, `L1`, `NEW_L1`) to real UUIDs and enriches before/after diff summaries.
    func proposeWorkspaceChanges(_ plan: LiviiProposedWorkspacePlan) async throws -> LiviiProposedWorkspacePlan {
        guard !plan.operations.isEmpty else { throw LiviiTaskToolError.emptySteps }
        let allTasks = try fetchAllTasks()
        let allLists = try fetchAllLists()
        let taskByID = Dictionary(allTasks.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let listByID = Dictionary(allLists.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })

        var tempListNames: [String: String] = [:]
        for op in plan.operations where op.kind == .createList {
            if let tempRef = op.tempListRef, !tempRef.isEmpty, let name = op.title, !name.isEmpty {
                tempListNames[tempRef] = name
            }
        }

        let resolvedOps = plan.operations.map { item in
            resolveAndEnrich(item, taskByID: taskByID, listByID: listByID, tempListNames: tempListNames)
        }
        let enrichedPlan = LiviiProposedWorkspacePlan(
            id: plan.id, planTitle: plan.planTitle, operations: resolvedOps, isApplied: false
        )
        proposedWorkspacePlans.append(enrichedPlan)
        return enrichedPlan
    }

    func recordedWorkspacePlans() async -> [LiviiProposedWorkspacePlan] {
        proposedWorkspacePlans
    }

    private func resolveAndEnrich(
        _ item: LiviiWorkspaceChangeItem,
        taskByID: [UUID: LiviiTask],
        listByID: [UUID: TaskList],
        tempListNames: [String: String]
    ) -> LiviiWorkspaceChangeItem {
        var resolved = item
        let isListOp = item.kind == .updateList || item.kind == .deleteList
        if let targetRef = item.targetRef {
            resolved.resolvedTargetID = isListOp
                ? resolveListRef(targetRef, listByID: listByID)
                : resolveTaskRef(targetRef, taskByID: taskByID)
        }
        if !item.secondaryRefs.isEmpty {
            resolved.resolvedSecondaryIDs = item.secondaryRefs.compactMap { resolveTaskRef($0, taskByID: taskByID) }
        }
        if let targetListRef = item.targetListRef {
            resolved.resolvedTargetListID = resolveListRef(targetListRef, listByID: listByID)
        }

        populateDiffSummaries(&resolved, taskByID: taskByID, listByID: listByID, tempListNames: tempListNames)
        return resolved
    }

    private func populateDiffSummaries(
        _ item: inout LiviiWorkspaceChangeItem,
        taskByID: [UUID: LiviiTask],
        listByID: [UUID: TaskList],
        tempListNames: [String: String]
    ) {
        let targetListName = destinationListName(for: item, listByID: listByID, tempListNames: tempListNames)
        switch item.kind {
        case .createList:
            item.afterSummary = item.category.map { "Category: \($0)" } ?? "New list"
        case .updateList:
            if let id = item.resolvedTargetID, let list = listByID[id] {
                item.beforeSummary = list.name
                item.afterSummary = item.title ?? (item.isPinned == true ? "Pinned" : "Updated list")
            }
        case .deleteList:
            if let id = item.resolvedTargetID, let list = listByID[id] {
                item.beforeSummary = list.name
                item.afterSummary = targetListName.map { "Tasks → \($0)" } ?? "Tasks → Inbox"
            }
        case .createTask:
            item.afterSummary = targetListName.map { "In \($0)" } ?? "New task"
        case .moveTask:
            if let id = item.resolvedTargetID, let task = taskByID[id] {
                let currentList = task.listID.flatMap { listByID[$0]?.name } ?? "Inbox"
                item.beforeSummary = "\(task.title) (\(currentList))"
                item.afterSummary = targetListName ?? "Inbox"
            }
        case .updateTask:
            if let id = item.resolvedTargetID, let task = taskByID[id] {
                item.beforeSummary = task.title
                item.afterSummary = item.title ?? item.priorityRaw.map { "Priority: \($0)" }
                    ?? item.durationMinutes.map { "\($0)m" } ?? "Updated"
            }
        case .addSubtasks:
            if let id = item.resolvedTargetID, let task = taskByID[id] {
                item.beforeSummary = task.title
                item.afterSummary = "+\(item.subtasks.count) subtasks"
            }
        case .completeTask, .reopenTask:
            if let id = item.resolvedTargetID, let task = taskByID[id] {
                item.beforeSummary = task.title
                item.afterSummary = item.kind == .completeTask ? "Completed" : "Active"
            }
        case .mergeTasks:
            if let id = item.resolvedTargetID, let task = taskByID[id] {
                item.beforeSummary = task.title
                item.afterSummary = "Merge \(item.resolvedSecondaryIDs.count) duplicate(s)"
            }
        case .deleteTask:
            if let id = item.resolvedTargetID, let task = taskByID[id] {
                item.beforeSummary = task.title
                item.afterSummary = "Remove permanently"
            }
        case .reorderTasks:
            item.afterSummary = "Reorder \(item.resolvedSecondaryIDs.count) tasks"
        case .convertToRoutine:
            if let id = item.resolvedTargetID, let task = taskByID[id] {
                item.beforeSummary = task.title
            }
            item.afterSummary = "Save as reusable routine"
        }
    }

    private func destinationListName(
        for item: LiviiWorkspaceChangeItem,
        listByID: [UUID: TaskList],
        tempListNames: [String: String]
    ) -> String? {
        if let id = item.resolvedTargetListID, let list = listByID[id] { return list.name }
        if let ref = item.targetListRef, let temp = tempListNames[ref] { return temp }
        if let raw = item.targetListRef?.trimmingCharacters(in: .whitespacesAndNewlines),
           raw.lowercased() == "inbox" || raw.lowercased() == "none" {
            return "Inbox"
        }
        return nil
    }

    private func resolveTaskRef(_ raw: String, taskByID: [UUID: LiviiTask]) -> UUID? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if let mapped = taskAliasToID[trimmed] ?? taskAliasToID[trimmed.uppercased()] { return mapped }
        if let uuid = UUID(uuidString: trimmed), taskByID[uuid] != nil { return uuid }
        return taskByID.values.first { $0.title.caseInsensitiveCompare(trimmed) == .orderedSame }?.id
    }

    private func resolveListRef(_ raw: String, listByID: [UUID: TaskList]) -> UUID? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.lowercased() == "inbox" || trimmed.lowercased() == "none" { return nil }
        if let mapped = listAliasToID[trimmed] ?? listAliasToID[trimmed.uppercased()] { return mapped }
        if let uuid = UUID(uuidString: trimmed), listByID[uuid] != nil { return uuid }
        return listByID.values.first { $0.name.caseInsensitiveCompare(trimmed) == .orderedSame }?.id
    }
}
