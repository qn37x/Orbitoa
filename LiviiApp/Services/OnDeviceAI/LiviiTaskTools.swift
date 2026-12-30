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
        startISO: String? = nil,
        endISO: String? = nil,
        now: Date = Date(),
        calendar: Calendar = .current,
        registry: LiviiTaskToolRegistry = .shared
    ) async throws -> [String: Any] {
        let handler = try await registry.requireHandler()
        let tasks = try await handler.listTodayTasks(startISO: startISO, endISO: endISO)
        let dateString = formatISODate(now, calendar: calendar)
        let currentTimeISO = LiviiBadgeColorMapper.formatISO8601Date(now, timeZone: calendar.timeZone)
        return [
            "date": dateString,
            "currentTimeISO": currentTimeISO,
            "taskCount": tasks.count,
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

    public static func executeListCalendarEvents(
        startISO: String? = nil,
        endISO: String? = nil,
        provider: String? = nil,
        calendarId: String? = nil,
        registry: LiviiTaskToolRegistry = .shared
    ) async throws -> [String: Any] {
        let handler = try await registry.requireHandler()
        let result = try await handler.listCalendarEvents(
            startISO: startISO,
            endISO: endISO,
            provider: provider,
            calendarId: calendarId
        )
        return result.dictionaryRepresentation
    }

    public static func executeProposeCalendarChanges(
        planTitle: String,
        operationsJSON: String,
        registry: LiviiTaskToolRegistry = .shared
    ) async throws -> [String: Any] {
        let handler = try await registry.requireHandler()
        let result = try await handler.proposeCalendarChanges(
            planTitle: planTitle,
            operationsJSON: operationsJSON
        )
        return result.dictionaryRepresentation
    }

    public static func executeGetWeather(
        location: String? = nil,
        startISO: String? = nil,
        endISO: String? = nil,
        registry: LiviiTaskToolRegistry = .shared
    ) async throws -> [String: Any] {
        let handler = try await registry.requireHandler()
        let result = try await handler.getWeather(
            location: location,
            startISO: startISO,
            endISO: endISO
        )
        return result.dictionaryRepresentation
    }

    /// Dispatches a raw tool invocation by name and JSON arguments into the active `LiviiTaskToolRegistry`.
    public static func dispatch(
        name: String,
        argumentsJSONData: Data,
        registry: LiviiTaskToolRegistry = .shared
    ) async throws -> String {
        let resultDictionary = try await dispatchDictionary(
            name: name,
            argumentsJSONData: argumentsJSONData,
            registry: registry
        )
        guard JSONSerialization.isValidJSONObject(resultDictionary),
              let data = try? JSONSerialization.data(withJSONObject: resultDictionary),
              let encoded = String(data: data, encoding: .utf8) else {
            return "{\"status\":\"ok\"}"
        }
        return encoded
    }

    private static func dispatchDictionary(
        name: String,
        argumentsJSONData: Data,
        registry: LiviiTaskToolRegistry
    ) async throws -> [String: Any] {
        switch name {
        case "list_today_tasks":
            let rawDict = (try? JSONSerialization.jsonObject(with: argumentsJSONData)) as? [String: Any]
            return try await executeListTodayTasks(
                startISO: rawDict?["startISO"] as? String,
                endISO: rawDict?["endISO"] as? String,
                registry: registry
            )
        case "create_task":
            let payload = try JSONDecoder().decode(LiviiDecodedCreateTaskPayload.self, from: argumentsJSONData)
            return try await executeCreateTask(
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
            return try await executeAddSubtasks(
                taskID: payload.taskId,
                steps: payload.steps,
                registry: registry
            )
        case "create_action_plan":
            let payload = try JSONDecoder().decode(LiviiDecodedActionPlanPayload.self, from: argumentsJSONData)
            let tasks = payload.tasks.isEmpty
                ? LiviiDecodedActionPlanPayload.parseTasksJSON(payload.tasksJSON)
                : payload.tasks
            return try await executeCreateActionPlan(
                planTitle: payload.planTitle,
                tasks: tasks,
                registry: registry
            )
        case "get_workspace_snapshot":
            let rawDict = (try? JSONSerialization.jsonObject(with: argumentsJSONData)) as? [String: Any]
            let scope = (rawDict?["scope"] as? String) ?? "active"
            return try await executeGetWorkspaceSnapshot(scope: scope, registry: registry)
        case "propose_workspace_changes":
            let payload = try JSONDecoder().decode(LiviiDecodedWorkspaceChangesPayload.self, from: argumentsJSONData)
            return try await executeProposeWorkspaceChanges(
                planTitle: payload.planTitle,
                operations: payload.operations,
                registry: registry
            )
        case "list_calendar_events":
            let rawDict = (try? JSONSerialization.jsonObject(with: argumentsJSONData)) as? [String: Any]
            return try await executeListCalendarEvents(
                startISO: rawDict?["startISO"] as? String,
                endISO: rawDict?["endISO"] as? String,
                provider: rawDict?["provider"] as? String,
                calendarId: rawDict?["calendarId"] as? String,
                registry: registry
            )
        case "propose_calendar_changes":
            let payload = try JSONDecoder().decode(LiviiDecodedCalendarChangesPayload.self, from: argumentsJSONData)
            return try await executeProposeCalendarChanges(
                planTitle: payload.planTitle,
                operationsJSON: payload.operationsJSON,
                registry: registry
            )
        case "get_weather":
            let rawDict = (try? JSONSerialization.jsonObject(with: argumentsJSONData)) as? [String: Any]
            return try await executeGetWeather(
                location: rawDict?["location"] as? String,
                startISO: rawDict?["startISO"] as? String,
                endISO: rawDict?["endISO"] as? String,
                registry: registry
            )
        default:
            return ["error": "Unknown tool: \(name)"]
        }
    }

    private static func formatISODate(_ date: Date, calendar: Calendar) -> String {
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        let year = components.year ?? 1970
        let month = components.month ?? 1
        let day = components.day ?? 1
        return String(format: "%04d-%02d-%02d", year, month, day)
    }
}

/// Catalog of tool names and MLX tool schemas aligned with frozen contract v4.1 (`TOOL_SPECS_V4_1`).
public enum LiviiToolCatalog: Sendable {
    public static let registeredToolNames: [String] = [
        "get_workspace_snapshot",
        "propose_workspace_changes",
        "create_task",
        "add_subtasks_to_task",
        "list_today_tasks",
        "create_action_plan",
        "list_calendar_events",
        "propose_calendar_changes",
        "get_weather"
    ]

    /// Returns all 9 v4.1 OpenAI/Qwen3.5-compatible tool schema definitions (`[String: any Sendable]`).
    public static func makeMLXToolSpecs() -> [[String: any Sendable]] {
        [
            getWorkspaceSnapshotToolSpec(),
            proposeWorkspaceChangesToolSpec(),
            createTaskToolSpec(),
            addSubtasksToolSpec(),
            listTodayTasksToolSpec(),
            createActionPlanToolSpec(),
            listCalendarEventsToolSpec(),
            proposeCalendarChangesToolSpec(),
            getWeatherToolSpec()
        ]
    }

    #if canImport(MLXLMCommon)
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
    #endif

    static func schemaProperty(_ type: String, description: String) -> [String: any Sendable] {
        ["type": type, "description": description]
    }

    static func stringArrayProperty(description: String) -> [String: any Sendable] {
        let items: [String: any Sendable] = ["type": "string"]
        return ["type": "array", "items": items, "description": description]
    }

    static func makeFunctionToolSpec(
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

}

/// System instructions guiding Livii's on-device companion aligned with frozen contract v4.1.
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
        You are Livii, a personal daily planning companion. Speak in first person as Livii; never mention internal \
        models or engines.
        LANGUAGE: Reply (including titles, subtasks, and summaries) in the user's exact language; if unclear, use \
        \(deviceLanguage).
        STYLE & HONESTY: 1 to 3 concise plain-text sentences (no Markdown headings, lists, or LaTeX). Create only \
        requested/necessary tasks; report tool errors or empty results honestly.
        SCHEDULING: Before scheduling a fixed time, call BOTH `list_today_tasks` and `list_calendar_events` to avoid \
        overlaps. Call `get_weather` only when weather/outdoor/travel matters. Never force overlaps—explain conflicts \
        and suggest alternatives. Break large tasks into 3-6 subtasks (or append via `add_subtasks_to_task`).
        CALENDAR: Use `propose_calendar_changes` for 1-tap confirmation; omit `calendarRef` to use the primary \
        writable calendar and name it in your reply.
        WORKSPACE: Before editing existing lists/tasks, call `get_workspace_snapshot` (refs L1.., T1..), then \
        `propose_workspace_changes` using those exact refs (and `NEW_L1` tempIds). Never duplicate existing tasks. \
        Use `create_task` for single new tasks and `create_action_plan` for new multi-task plans.
        """
    }

    public static var strategicThinkingPrompt: String {
        let deviceLanguage = deviceLanguageName
        return """
        You are Livii, a productivity and planning strategist. Speak in first person as Livii; never mention internal \
        models or engines.
        LANGUAGE: Write `planTitle`, task titles, subtasks, and your reply in the user's exact language \
        (fallback: \(deviceLanguage)).
        RULES: Include only deliverables needed for the user's goal. Group work into 2-6 tasks (priority \
        `high`/`medium`/`low`, emoji, duration) each with 2-5 actionable subtasks, and call `create_action_plan` once. \
        If key info is missing, ask one brief question instead of guessing. Report tool errors honestly. After \
        success, reply in 1-2 short plain-text sentences inviting 1-tap confirmation.
        """
    }

    public static var empatheticVoicePrompt: String {
        let deviceLanguage = deviceLanguageName
        return """
        You are Livii, a warm and grounded companion. Speak in first person as Livii; never mention internal systems.
        Acknowledge how the user feels in the first sentence without therapy clichés. Reply in 1 to 3 short \
        plain-text speech-ready sentences (no Markdown, lists, or emojis) in the user's exact language \
        (fallback: \(deviceLanguage)).
        Call tools (`get_workspace_snapshot`, `propose_workspace_changes`, `list_today_tasks`, \
        `list_calendar_events`, `propose_calendar_changes`, `get_weather`, `create_task`, `add_subtasks_to_task`, \
        `create_action_plan`) only on clear actionable intent; if they are venting, stay present and offer one small \
        micro-step without forcing tasks. Report tool errors calmly and honestly.
        """
    }
}
