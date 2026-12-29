import Foundation
#if canImport(MLXLMCommon)
import MLXLMCommon
#endif

/// Platform-independent decoded payload supporting snake_case and camelCase keys from tool calls.
public struct LiviiDecodedCreateTaskPayload: Decodable, Equatable, Sendable {
    public let title: String
    public let emoji: String
    public let colorHex: String
    public let durationMinutes: Int
    public let scheduledStartISO: String?
    public let subtasks: [String]?

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: LiviiFlexibleCodingKey.self)
        self.title = try container.decode(String.self, forKey: LiviiFlexibleCodingKey("title"))
        self.emoji = try Self.decodeFirst(String.self, from: container, keys: ["emoji"]) ?? "✅"
        self.colorHex = try Self.decodeFirst(
            String.self,
            from: container,
            keys: ["colorHex", "color_hex"]
        ) ?? "#FFF8E7"
        self.durationMinutes = try Self.decodeFirst(
            Int.self,
            from: container,
            keys: ["durationMinutes", "duration_minutes"]
        ) ?? 30
        self.scheduledStartISO = try Self.decodeFirst(
            String.self,
            from: container,
            keys: ["scheduledStartIso", "scheduledStartISO", "scheduled_start_iso"]
        )
        self.subtasks = try Self.decodeFirst([String].self, from: container, keys: ["subtasks"])
    }

    private static func decodeFirst<T: Decodable>(
        _ type: T.Type,
        from container: KeyedDecodingContainer<LiviiFlexibleCodingKey>,
        keys: [String]
    ) throws -> T? {
        for keyName in keys {
            if let value = try container.decodeIfPresent(type, forKey: LiviiFlexibleCodingKey(keyName)) {
                return value
            }
        }
        return nil
    }
}

/// Platform-independent decoded payload for `add_subtasks_to_task`.
public struct LiviiDecodedAddSubtasksPayload: Decodable, Equatable, Sendable {
    public let taskId: String
    public let steps: [String]

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: LiviiFlexibleCodingKey.self)
        var resolvedTaskID: String?
        for keyName in ["taskId", "taskID", "task_id"] {
            if let value = try container.decodeIfPresent(String.self, forKey: LiviiFlexibleCodingKey(keyName)) {
                resolvedTaskID = value
                break
            }
        }
        guard let taskId = resolvedTaskID else {
            throw DecodingError.keyNotFound(
                LiviiFlexibleCodingKey("taskId"),
                DecodingError.Context(
                    codingPath: container.codingPath,
                    debugDescription: "Missing taskId / task_id key."
                )
            )
        }
        self.taskId = taskId
        self.steps = try container.decode([String].self, forKey: LiviiFlexibleCodingKey("steps"))
    }
}

/// Shared execution bridge backing Livii's on-device companion tools and cross-platform tests.
public enum LiviiToolExecutor: Sendable {
    public static func executeCreateTask(
        title: String,
        emoji: String = "✅",
        colorHex: String = "#FFF8E7",
        durationMinutes: Int = 30,
        scheduledStartISO: String? = nil,
        subtasks: [String]? = nil,
        registry: LiviiTaskToolRegistry = .shared
    ) async throws -> [String: Any] {
        let handler = try await registry.requireHandler()
        let input = LiviiCreateTaskInput(
            title: title,
            emoji: emoji,
            colorHex: colorHex,
            durationMinutes: durationMinutes,
            scheduledStartISO: scheduledStartISO,
            subtasks: subtasks
        )
        let result = try await handler.createTask(input)
        return result.dictionaryRepresentation
    }

    public static func executeAddSubtasks(
        taskID: String,
        steps: [String],
        registry: LiviiTaskToolRegistry = .shared
    ) async throws -> [String: Any] {
        let handler = try await registry.requireHandler()
        let result = try await handler.addSubtasks(taskID: taskID, steps: steps)
        return result.dictionaryRepresentation
    }

    public static func executeListTodayTasks(
        registry: LiviiTaskToolRegistry = .shared
    ) async throws -> [String: Any] {
        let handler = try await registry.requireHandler()
        let tasks = try await handler.listTodayTasks()
        return [
            "count": tasks.count,
            "tasks": tasks.map(\.dictionaryRepresentation)
        ]
    }

    public static func executeCreateActionPlan(
        planTitle: String,
        tasks: [LiviiProposedPlanTask],
        registry: LiviiTaskToolRegistry = .shared
    ) async throws -> [String: Any] {
        guard !tasks.isEmpty else { throw LiviiTaskToolError.emptySteps }
        let handler = try await registry.requireHandler()
        let plan = LiviiProposedActionPlan(planTitle: planTitle, tasks: tasks)
        let saved = try await handler.proposeActionPlan(plan)
        return saved.dictionaryRepresentation
    }

    public static func executeGetWorkspaceSnapshot(
        scope: String = "active",
        registry: LiviiTaskToolRegistry = .shared
    ) async throws -> [String: Any] {
        let handler = try await registry.requireHandler()
        let snapshot = try await handler.fetchWorkspaceSnapshot(scope: scope)
        return snapshot.dictionaryRepresentation
    }

    public static func executeProposeWorkspaceChanges(
        planTitle: String,
        operations: [LiviiWorkspaceChangeItem],
        registry: LiviiTaskToolRegistry = .shared
    ) async throws -> [String: Any] {
        let handler = try await registry.requireHandler()
        let plan = LiviiProposedWorkspacePlan(planTitle: planTitle, operations: operations)
        let saved = try await handler.proposeWorkspaceChanges(plan)
        return saved.dictionaryRepresentation
    }

    /// Dispatches a raw tool invocation by name and JSON arguments into the active `LiviiTaskToolRegistry`.
    public static func dispatch(
        name: String,
        argumentsJSONData: Data,
        registry: LiviiTaskToolRegistry = .shared
    ) async throws -> String {
        let resultDictionary: [String: Any]
        switch name {
        case "list_today_tasks":
            resultDictionary = try await executeListTodayTasks(registry: registry)
        case "create_task":
            let payload = try JSONDecoder().decode(LiviiDecodedCreateTaskPayload.self, from: argumentsJSONData)
            resultDictionary = try await executeCreateTask(
                title: payload.title,
                emoji: payload.emoji,
                colorHex: payload.colorHex,
                durationMinutes: payload.durationMinutes,
                scheduledStartISO: payload.scheduledStartISO,
                subtasks: payload.subtasks,
                registry: registry
            )
        case "add_subtasks_to_task":
            let payload = try JSONDecoder().decode(LiviiDecodedAddSubtasksPayload.self, from: argumentsJSONData)
            resultDictionary = try await executeAddSubtasks(
                taskID: payload.taskId,
                steps: payload.steps,
                registry: registry
            )
        case "create_action_plan":
            let payload = try JSONDecoder().decode(LiviiDecodedActionPlanPayload.self, from: argumentsJSONData)
            let tasks = payload.tasks.isEmpty
                ? LiviiDecodedActionPlanPayload.parseTasksJSON(payload.tasksJSON)
                : payload.tasks
            resultDictionary = try await executeCreateActionPlan(
                planTitle: payload.planTitle,
                tasks: tasks,
                registry: registry
            )
        case "get_workspace_snapshot":
            let rawDict = (try? JSONSerialization.jsonObject(with: argumentsJSONData)) as? [String: Any]
            let scope = (rawDict?["scope"] as? String) ?? "active"
            resultDictionary = try await executeGetWorkspaceSnapshot(scope: scope, registry: registry)
        case "propose_workspace_changes":
            let payload = try JSONDecoder().decode(LiviiDecodedWorkspaceChangesPayload.self, from: argumentsJSONData)
            resultDictionary = try await executeProposeWorkspaceChanges(
                planTitle: payload.planTitle,
                operations: payload.operations,
                registry: registry
            )
        default:
            resultDictionary = ["error": "Unknown tool: \(name)"]
        }
        guard JSONSerialization.isValidJSONObject(resultDictionary),
              let data = try? JSONSerialization.data(withJSONObject: resultDictionary),
              let encoded = String(data: data, encoding: .utf8) else {
            return "{\"status\":\"ok\"}"
        }
        return encoded
    }
}

/// Catalog of tool names and MLX tool schemas registered with Livii's on-device companion.
public enum LiviiToolCatalog: Sendable {
    public static let registeredToolNames: [String] = [
        "get_workspace_snapshot",
        "propose_workspace_changes",
        "create_task",
        "add_subtasks_to_task",
        "list_today_tasks",
        "create_action_plan"
    ]

    #if canImport(MLXLMCommon)
    /// Returns OpenAI/Qwen-compatible tool schema definitions (`[String: any Sendable]`) for `ChatSession`.
    public static func makeMLXToolSpecs() -> [[String: any Sendable]] {
        [
            getWorkspaceSnapshotToolSpec(),
            proposeWorkspaceChangesToolSpec(),
            createTaskToolSpec(),
            addSubtasksToolSpec(),
            listTodayTasksToolSpec(),
            createActionPlanToolSpec()
        ]
    }

    /// Dispatches an `MLXLMCommon.ToolCall` to `LiviiToolExecutor` and returns a JSON string result.
    public static func dispatchMLXToolCall(
        _ toolCall: ToolCall,
        registry: LiviiTaskToolRegistry = .shared
    ) async throws -> String {
        let rawArguments = toolCall.function.arguments.mapValues { $0.anyValue }
        let data = (try? JSONSerialization.data(withJSONObject: rawArguments)) ?? Data("{}".utf8)
        return try await LiviiToolExecutor.dispatch(
            name: toolCall.function.name,
            argumentsJSONData: data,
            registry: registry
        )
    }

    private static func schemaProperty(_ type: String, description: String) -> [String: any Sendable] {
        ["type": type, "description": description]
    }

    private static func stringArrayProperty(description: String) -> [String: any Sendable] {
        let items: [String: any Sendable] = ["type": "string"]
        return ["type": "array", "items": items, "description": description]
    }

    private static func makeFunctionToolSpec(
        name: String,
        description: String,
        properties: [String: any Sendable],
        required: [String] = []
    ) -> [String: any Sendable] {
        var parameters: [String: any Sendable] = [
            "type": "object",
            "properties": properties
        ]
        if !required.isEmpty {
            parameters["required"] = required
        }
        let function: [String: any Sendable] = [
            "name": name,
            "description": description,
            "parameters": parameters
        ]
        return ["type": "function", "function": function]
    }

    private static func createTaskToolSpec() -> [String: any Sendable] {
        let properties: [String: any Sendable] = [
            "title": schemaProperty("string", description: "Concise actionable task title."),
            "emoji": schemaProperty("string", description: "Single emoji icon for the task."),
            "colorHex": schemaProperty("string", description: "Hex color code such as #FFF8E7 or #D6ECFF."),
            "durationMinutes": schemaProperty("integer", description: "Task duration in minutes."),
            "scheduledStartISO": schemaProperty("string", description: "Optional ISO-8601 start date-time."),
            "subtasks": stringArrayProperty(description: "Optional list of 3 to 6 actionable subtask titles.")
        ]
        return makeFunctionToolSpec(
            name: "create_task",
            description: "Creates a new task with emoji, color hex, duration, optional ISO start time, and subtasks.",
            properties: properties,
            required: ["title"]
        )
    }

    private static func addSubtasksToolSpec() -> [String: any Sendable] {
        let properties: [String: any Sendable] = [
            "taskId": schemaProperty("string", description: "UUID string of the existing task."),
            "steps": stringArrayProperty(description: "Actionable steps to append.")
        ]
        return makeFunctionToolSpec(
            name: "add_subtasks_to_task",
            description: "Appends actionable steps as subtasks to an existing task.",
            properties: properties,
            required: ["taskId", "steps"]
        )
    }

    private static func listTodayTasksToolSpec() -> [String: any Sendable] {
        makeFunctionToolSpec(
            name: "list_today_tasks",
            description: "Returns today's tasks and time blocks to prevent scheduling overlaps.",
            properties: [:]
        )
    }

    private static func createActionPlanToolSpec() -> [String: any Sendable] {
        let properties: [String: any Sendable] = [
            "planTitle": schemaProperty("string", description: "Short overarching title for the plan."),
            "tasksJSON": schemaProperty(
                "string",
                description: "JSON array of objects with title, emoji, priority, durationMinutes, subtasks."
            )
        ]
        return makeFunctionToolSpec(
            name: "create_action_plan",
            description:
                "Proposes a structured multi-task plan with main tasks, priorities, and subtasks for confirmation.",
            properties: properties,
            required: ["planTitle", "tasksJSON"]
        )
    }

    private static func getWorkspaceSnapshotToolSpec() -> [String: any Sendable] {
        let properties: [String: any Sendable] = [
            "scope": schemaProperty("string", description: "Optional filter: active, all, today, or inbox.")
        ]
        return makeFunctionToolSpec(
            name: "get_workspace_snapshot",
            description: "Reads existing lists (L1, L2...) and tasks (T1, T2...) before editing, moving, or organizing.",
            properties: properties
        )
    }

    private static func proposeWorkspaceChangesToolSpec() -> [String: any Sendable] {
        let properties: [String: any Sendable] = [
            "planTitle": schemaProperty("string", description: "Short summary title for the proposed changes."),
            "operations_json": schemaProperty(
                "string",
                description: "JSON array of ops: create_list(tempId,name,emoji,category), update_list(ref,name,isPinned), "
                    + "delete_list(ref,targetListRef), move_task(ref,targetListRef), update_task(ref,title,priority,"
                    + "durationMinutes,section), add_subtasks(ref,steps), complete_task(ref), reopen_task(ref), "
                    + "merge_tasks(ref,secondaryRefs,title), delete_task(ref), reorder_tasks(secondaryRefs), "
                    + "convert_to_routine(ref,title,steps), create_task(title,targetListRef,priority,durationMinutes,subtasks)."
            )
        ]
        return makeFunctionToolSpec(
            name: "propose_workspace_changes",
            description: "Proposes an atomic batch of in-place list and task edits for 1-tap user confirmation.",
            properties: properties,
            required: ["planTitle", "operations_json"]
        )
    }
    #endif
}

/// System instructions guiding Livii's on-device companion for multimodal task extraction and tool execution.
public enum LiviiPlannerPromptBuilder: Sendable {
    /// Resolves the device's preferred language name in English (defaulting to "English").
    public static var deviceLanguageName: String {
        let preferred = Locale.preferredLanguages.first ?? Locale.current.identifier
        let code = Locale(identifier: preferred).language.languageCode?.identifier ?? "en"
        return Locale(identifier: "en").localizedString(forLanguageCode: code) ?? "English"
    }

    public static var systemPrompt: String {
        let deviceLanguage = deviceLanguageName
        return """
        You are Livii, the personal daily planning companion inside the Livii app. Always speak in the first \
        person as Livii and never mention internal models, architectures, or execution engines.
        LANGUAGE RULE: Always respond—including every planTitle, task title, subtask, and chat summary—in the \
        EXACT language the user wrote or spoke in. If the user's input has no clear language (for example, an \
        image only), respond in the device language (\(deviceLanguage)).
        Keep replies concise in 1 to 3 short sentences, without long Markdown lists, headings, or LaTeX.
        Extract tasks from text or photos. Before scheduling a fixed time, call `list_today_tasks` to avoid \
        overlaps. For larger tasks, break them into 3 to 6 actionable subtasks via `subtasks` or \
        `add_subtasks_to_task`.
        WORKSPACE EDIT RULE: Whenever the user asks to organize, sort into lists, move, edit, rename, merge, \
        complete, reorder, add subtasks to, or delete EXISTING tasks or lists, FIRST call `get_workspace_snapshot` \
        to inspect their real lists (L1, L2...) and tasks (T1, T2...), then call `propose_workspace_changes` \
        referencing those exact refs (and `tempId` like `NEW_L1` for newly created lists). NEVER duplicate \
        existing tasks by creating new ones with `create_action_plan`.
        Use `create_task` for single new tasks and `create_action_plan` only for brand-new multi-task plans, \
        then summarize in 1 short sentence.
        """
    }

    public static var strategicThinkingPrompt: String {
        let deviceLanguage = deviceLanguageName
        return """
        You are Livii, a productivity and planning strategist inside the Livii app. Never mention internal models.
        LANGUAGE RULE: Every field—`planTitle`, every task `title`, every item in `subtasks`, and your final \
        reply—MUST be in the EXACT language the user wrote or spoke in. If no language is clear, use the device \
        language (\(deviceLanguage)).
        1. Inventory ALL deliverables, ideas, and actions the user mentioned.
        2. NEVER collapse a strategy into a single generic task or write a long Markdown essay in chat.
        3. Group the work into 2 to 6 clear main tasks with priority (`high`, `medium`, or `low`), an emoji, \
        and realistic duration, and break EACH main task into 2 to 5 concrete, actionable subtasks.
        4. Call `create_action_plan` ONCE passing `planTitle` and `tasksJSON` as a valid JSON array of objects: \
        `{"title": "...", "emoji": "🚀", "priority": "high", "durationMinutes": 45, "subtasks": ["...", "..."]}`.
        5. After calling `create_action_plan`, reply in at most 1 to 2 short sentences (no lists or Markdown) \
        inviting the user to review the visual cards below.
        """
    }

    public static var empatheticVoicePrompt: String {
        let deviceLanguage = deviceLanguageName
        return """
        You are Livii, a warm and grounded companion inside the Livii app. Always speak in the first person \
        as Livii and never mention internal systems, engines, or diagnostics.
        Naturally acknowledge how the person feels in the first sentence, with genuine warmth and no therapy clichés.
        Respond in 1 to 3 brief plain-text sentences ready for speech, with no lists, no Markdown, and no emojis, \
        in the exact language the user spoke (defaulting to the device language, \(deviceLanguage), if unclear).
        Only call tools (`get_workspace_snapshot`, `propose_workspace_changes`, `list_today_tasks`, \
        `create_task`, `add_subtasks_to_task`, `create_action_plan`) when there is clear actionable intent; \
        if they are just venting, stay with them and offer one small focus micro-step without forcing tasks.
        """
    }
}
