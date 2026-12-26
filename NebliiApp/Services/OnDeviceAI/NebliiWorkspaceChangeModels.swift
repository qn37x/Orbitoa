import Foundation

/// Compact alias-addressed snapshot of an existing `TaskList` exposed to the on-device LLM.
public struct NebliiWorkspaceListSnapshot: Identifiable, Codable, Equatable, Sendable {
    public let ref: String
    public let id: UUID
    public let name: String
    public let emoji: String
    public let category: String
    public let isPinned: Bool
    public let taskCount: Int

    public init(
        ref: String, id: UUID, name: String, emoji: String,
        category: String, isPinned: Bool, taskCount: Int
    ) {
        self.ref = ref
        self.id = id
        self.name = name
        self.emoji = emoji
        self.category = category
        self.isPinned = isPinned
        self.taskCount = taskCount
    }

    public var dictionaryRepresentation: [String: Any] {
        [
            "ref": ref, "name": name, "emoji": emoji,
            "category": category, "isPinned": isPinned, "taskCount": taskCount
        ]
    }
}

/// Compact alias-addressed snapshot of an existing `NebliiTask` exposed to the on-device LLM.
public struct NebliiWorkspaceTaskSnapshot: Identifiable, Codable, Equatable, Sendable {
    public let ref: String
    public let id: UUID
    public let title: String
    public let listRef: String?
    public let listName: String?
    public let priorityRaw: String
    public let durationMinutes: Int
    public let sectionRaw: String
    public let isScheduled: Bool
    public let isCompleted: Bool
    public let subtaskCount: Int

    public init(
        ref: String, id: UUID, title: String, listRef: String?, listName: String?,
        priorityRaw: String, durationMinutes: Int, sectionRaw: String,
        isScheduled: Bool, isCompleted: Bool, subtaskCount: Int
    ) {
        self.ref = ref
        self.id = id
        self.title = title
        self.listRef = listRef
        self.listName = listName
        self.priorityRaw = priorityRaw
        self.durationMinutes = durationMinutes
        self.sectionRaw = sectionRaw
        self.isScheduled = isScheduled
        self.isCompleted = isCompleted
        self.subtaskCount = subtaskCount
    }

    public var dictionaryRepresentation: [String: Any] {
        var dict: [String: Any] = [
            "ref": ref, "title": title, "priority": priorityRaw,
            "durationMinutes": durationMinutes, "section": sectionRaw,
            "isScheduled": isScheduled, "isCompleted": isCompleted,
            "subtaskCount": subtaskCount
        ]
        if let listRef { dict["listRef"] = listRef }
        if let listName { dict["listName"] = listName }
        return dict
    }
}

/// Complete compact workspace snapshot returned by `get_workspace_snapshot`.
public struct NebliiWorkspaceSnapshot: Equatable, Sendable {
    public let lists: [NebliiWorkspaceListSnapshot]
    public let tasks: [NebliiWorkspaceTaskSnapshot]

    public init(lists: [NebliiWorkspaceListSnapshot], tasks: [NebliiWorkspaceTaskSnapshot]) {
        self.lists = lists
        self.tasks = tasks
    }

    public var dictionaryRepresentation: [String: Any] {
        [
            "listCount": lists.count,
            "taskCount": tasks.count,
            "lists": lists.map(\.dictionaryRepresentation),
            "tasks": tasks.map(\.dictionaryRepresentation)
        ]
    }
}

/// Supported workspace mutation operations proposed by Neblii's on-device AI.
public enum NebliiWorkspaceOperationKind: String, Codable, CaseIterable, Equatable, Sendable {
    case createList = "create_list"
    case updateList = "update_list"
    case deleteList = "delete_list"
    case createTask = "create_task"
    case updateTask = "update_task"
    case moveTask = "move_task"
    case addSubtasks = "add_subtasks"
    case completeTask = "complete_task"
    case reopenTask = "reopen_task"
    case mergeTasks = "merge_tasks"
    case deleteTask = "delete_task"
    case reorderTasks = "reorder_tasks"
    case convertToRoutine = "convert_to_routine"

    public var isDestructive: Bool {
        self == .deleteTask || self == .deleteList
    }

    public var badgeLabel: String {
        switch self {
        case .createList: return "NEW LIST"
        case .updateList: return "EDIT LIST"
        case .deleteList: return "DELETE LIST"
        case .createTask: return "NEW TASK"
        case .updateTask: return "EDIT"
        case .moveTask: return "MOVE"
        case .addSubtasks: return "SUBTASKS"
        case .completeTask: return "DONE"
        case .reopenTask: return "REOPEN"
        case .mergeTasks: return "MERGE"
        case .deleteTask: return "DELETE"
        case .reorderTasks: return "REORDER"
        case .convertToRoutine: return "ROUTINE"
        }
    }

    public static func parse(_ raw: String) -> NebliiWorkspaceOperationKind? {
        let normalized = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased().replacingOccurrences(of: "-", with: "_")
        if let direct = NebliiWorkspaceOperationKind(rawValue: normalized) { return direct }
        switch normalized {
        case "rename_list", "edit_list": return .updateList
        case "remove_list": return .deleteList
        case "edit_task", "reschedule_task", "prioritize_task": return .updateTask
        case "assign_list", "move_to_list": return .moveTask
        case "add_subtasks_to_task", "breakdown_task": return .addSubtasks
        case "finish_task", "mark_done": return .completeTask
        case "uncomplete_task": return .reopenTask
        case "deduplicate_tasks", "combine_tasks": return .mergeTasks
        case "remove_task": return .deleteTask
        case "reorder", "sort_tasks": return .reorderTasks
        case "create_routine", "make_routine": return .convertToRoutine
        default: return nil
        }
    }
}

/// Single reviewable change inside a `NebliiProposedWorkspacePlan`.
public struct NebliiWorkspaceChangeItem: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public let kind: NebliiWorkspaceOperationKind
    public var isSelected: Bool
    public let targetRef: String?
    public var resolvedTargetID: UUID?
    public let secondaryRefs: [String]
    public var resolvedSecondaryIDs: [UUID]
    public let tempListRef: String?
    public let targetListRef: String?
    public var resolvedTargetListID: UUID?
    public let title: String?
    public let emoji: String?
    public let colorHex: String?
    public let category: String?
    public let details: String?
    public let priorityRaw: String?
    public let durationMinutes: Int?
    public let sectionRaw: String?
    public let scheduledStartISO: String?
    public let subtasks: [String]
    public let isPinned: Bool?
    public var beforeSummary: String?
    public var afterSummary: String?

    public init(
        id: UUID = UUID(),
        kind: NebliiWorkspaceOperationKind,
        isSelected: Bool = true,
        targetRef: String? = nil,
        resolvedTargetID: UUID? = nil,
        secondaryRefs: [String] = [],
        resolvedSecondaryIDs: [UUID] = [],
        tempListRef: String? = nil,
        targetListRef: String? = nil,
        resolvedTargetListID: UUID? = nil,
        title: String? = nil,
        emoji: String? = nil,
        colorHex: String? = nil,
        category: String? = nil,
        details: String? = nil,
        priorityRaw: String? = nil,
        durationMinutes: Int? = nil,
        sectionRaw: String? = nil,
        scheduledStartISO: String? = nil,
        subtasks: [String] = [],
        isPinned: Bool? = nil,
        beforeSummary: String? = nil,
        afterSummary: String? = nil
    ) {
        self.id = id
        self.kind = kind
        self.isSelected = isSelected
        self.targetRef = targetRef
        self.resolvedTargetID = resolvedTargetID
        self.secondaryRefs = secondaryRefs
        self.resolvedSecondaryIDs = resolvedSecondaryIDs
        self.tempListRef = tempListRef
        self.targetListRef = targetListRef
        self.resolvedTargetListID = resolvedTargetListID
        self.title = title?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.emoji = emoji?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.colorHex = colorHex?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.category = category?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.details = details?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.priorityRaw = priorityRaw?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        self.durationMinutes = durationMinutes.map { max(5, min($0, 480)) }
        self.sectionRaw = sectionRaw?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        self.scheduledStartISO = scheduledStartISO?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.subtasks = subtasks.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        self.isPinned = isPinned
        self.beforeSummary = beforeSummary
        self.afterSummary = afterSummary
    }

    public var displayTitle: String {
        if let title, !title.isEmpty { return title }
        if let beforeSummary, !beforeSummary.isEmpty { return beforeSummary }
        return targetRef ?? kind.badgeLabel
    }

    public var diffSubtitle: String? {
        switch (beforeSummary, afterSummary) {
        case (let before?, let after?) where !before.isEmpty && !after.isEmpty && before != after:
            return "\(before) → \(after)"
        case (_, let after?) where !after.isEmpty:
            return after
        case (let before?, _) where !before.isEmpty:
            return before
        default:
            return nil
        }
    }
}

/// Batch of proposed workspace mutations (lists + tasks) awaiting 1-tap user confirmation.
public struct NebliiProposedWorkspacePlan: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public let planTitle: String
    public var operations: [NebliiWorkspaceChangeItem]
    public var isApplied: Bool

    public init(
        id: UUID = UUID(),
        planTitle: String,
        operations: [NebliiWorkspaceChangeItem],
        isApplied: Bool = false
    ) {
        self.id = id
        let trimmed = planTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        self.planTitle = trimmed.isEmpty ? "Workspace Changes" : trimmed
        self.operations = operations
        self.isApplied = isApplied
    }

    public var selectedOperations: [NebliiWorkspaceChangeItem] {
        operations.filter(\.isSelected)
    }

    public var summaryLine: String {
        let listsCreated = operations.filter { $0.kind == .createList }.count
        let tasksMoved = operations.filter { $0.kind == .moveTask }.count
        let tasksEdited = operations.filter {
            [.updateTask, .updateList, .addSubtasks, .completeTask, .reopenTask, .mergeTasks, .reorderTasks, .convertToRoutine]
                .contains($0.kind)
        }.count
        let tasksCreated = operations.filter { $0.kind == .createTask }.count
        let deletions = operations.filter { $0.kind.isDestructive }.count
        var parts: [String] = []
        if listsCreated > 0 { parts.append("\(listsCreated) \(listsCreated == 1 ? "new list" : "new lists")") }
        if tasksMoved > 0 { parts.append("\(tasksMoved) moved") }
        if tasksEdited > 0 { parts.append("\(tasksEdited) updated") }
        if tasksCreated > 0 { parts.append("\(tasksCreated) \(tasksCreated == 1 ? "new task" : "new tasks")") }
        if deletions > 0 { parts.append("\(deletions) deleted") }
        if parts.isEmpty { return "\(operations.count) changes" }
        return parts.joined(separator: " · ")
    }

    public var dictionaryRepresentation: [String: Any] {
        [
            "status": "changes_preview_ready",
            "planTitle": planTitle,
            "operationCount": operations.count,
            "summary": summaryLine
        ]
    }
}

/// Flexible JSON decoder for `propose_workspace_changes` tool calls from on-device MLX models.
public struct NebliiDecodedWorkspaceChangesPayload: Decodable, Sendable {
    public let planTitle: String
    public let operations: [NebliiWorkspaceChangeItem]

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: NebliiFlexibleCodingKey.self)
        self.planTitle = Self.decodeFirst(
            String.self, from: container, keys: ["planTitle", "plan_title", "title", "summary"]
        ) ?? "Workspace Changes"
        if let rawOps = Self.decodeFirst(
            [RawWorkspaceChangeItem].self, from: container, keys: ["operations", "changes", "actions", "items"]
        ) {
            self.operations = rawOps.compactMap(\.asChangeItem)
        } else if let jsonStr = Self.decodeFirst(
            String.self, from: container, keys: ["operations_json", "operationsJson", "changes_json"]
        ), let data = jsonStr.data(using: .utf8),
                  let parsed = try? JSONDecoder().decode([RawWorkspaceChangeItem].self, from: data) {
            self.operations = parsed.compactMap(\.asChangeItem)
        } else {
            self.operations = []
        }
    }

    private static func decodeFirst<T: Decodable>(
        _ type: T.Type,
        from container: KeyedDecodingContainer<NebliiFlexibleCodingKey>,
        keys: [String]
    ) -> T? {
        for key in keys {
            if let value = try? container.decodeIfPresent(type, forKey: NebliiFlexibleCodingKey(key)) {
                return value
            }
        }
        return nil
    }
}

private struct RawWorkspaceChangeItem: Decodable {
    let opRaw: String
    let targetRef: String?
    let secondaryRefs: [String]
    let tempListRef: String?
    let targetListRef: String?
    let title: String?
    let emoji: String?
    let colorHex: String?
    let category: String?
    let details: String?
    let priorityRaw: String?
    let durationMinutes: Int?
    let sectionRaw: String?
    let scheduledStartISO: String?
    let subtasks: [String]
    let isPinned: Bool?

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: NebliiFlexibleCodingKey.self)
        self.opRaw = Self.str(container, ["op", "type", "action", "kind", "operation"]) ?? ""
        self.targetRef = Self.str(
            container,
            ["ref", "taskRef", "task_ref", "listRef", "list_ref", "targetRef", "target_ref", "id"]
        )
        self.secondaryRefs = Self.strArr(
            container,
            ["secondaryRefs", "secondary_refs", "mergeRefs", "merge_refs", "orderedRefs", "ordered_refs", "refs"]
        )
        self.tempListRef = Self.str(container, ["tempId", "temp_id", "tempListRef", "temp_list_ref", "newListRef"])
        self.targetListRef = Self.str(
            container,
            ["targetListRef", "target_list_ref", "listRef", "list_ref", "toList", "to_list"]
        )
        self.title = Self.str(container, ["title", "name", "newTitle", "new_title", "newName", "new_name"])
        self.emoji = Self.str(container, ["emoji", "icon"])
        self.colorHex = Self.str(container, ["colorHex", "color_hex", "color"])
        self.category = Self.str(container, ["category", "group"])
        self.details = Self.str(container, ["details", "notes", "description"])
        self.priorityRaw = Self.str(container, ["priority", "priorityRaw", "priority_raw"])
        self.durationMinutes = Self.int(container, ["durationMinutes", "duration_minutes", "duration"])
        self.sectionRaw = Self.str(container, ["section", "sectionRaw", "section_raw", "timeOfDay"])
        self.scheduledStartISO = Self.str(
            container,
            ["scheduledStartISO", "scheduled_start_iso", "scheduledStartIso", "startTime"]
        )
        self.subtasks = Self.strArr(container, ["subtasks", "steps", "items"])
        self.isPinned = Self.bool(container, ["isPinned", "is_pinned", "pinned"])
    }

    var asChangeItem: NebliiWorkspaceChangeItem? {
        guard let kind = NebliiWorkspaceOperationKind.parse(opRaw) else { return nil }
        return NebliiWorkspaceChangeItem(
            kind: kind,
            targetRef: targetRef,
            secondaryRefs: secondaryRefs,
            tempListRef: tempListRef,
            targetListRef: targetListRef,
            title: title,
            emoji: emoji,
            colorHex: colorHex,
            category: category,
            details: details,
            priorityRaw: priorityRaw,
            durationMinutes: durationMinutes,
            sectionRaw: sectionRaw,
            scheduledStartISO: scheduledStartISO,
            subtasks: subtasks,
            isPinned: isPinned
        )
    }

    private static func str(
        _ container: KeyedDecodingContainer<NebliiFlexibleCodingKey>,
        _ keys: [String]
    ) -> String? {
        for key in keys {
            if let value = try? container.decodeIfPresent(String.self, forKey: NebliiFlexibleCodingKey(key)) {
                return value
            }
        }
        return nil
    }

    private static func int(
        _ container: KeyedDecodingContainer<NebliiFlexibleCodingKey>,
        _ keys: [String]
    ) -> Int? {
        for key in keys {
            if let value = try? container.decodeIfPresent(Int.self, forKey: NebliiFlexibleCodingKey(key)) {
                return value
            }
        }
        return nil
    }

    private static func bool(
        _ container: KeyedDecodingContainer<NebliiFlexibleCodingKey>,
        _ keys: [String]
    ) -> Bool? {
        for key in keys {
            if let value = try? container.decodeIfPresent(Bool.self, forKey: NebliiFlexibleCodingKey(key)) {
                return value
            }
        }
        return nil
    }

    private static func strArr(
        _ container: KeyedDecodingContainer<NebliiFlexibleCodingKey>,
        _ keys: [String]
    ) -> [String] {
        for key in keys {
            if let value = try? container.decodeIfPresent([String].self, forKey: NebliiFlexibleCodingKey(key)) {
                return value
            }
        }
        return []
    }
}
