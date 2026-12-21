import Foundation
#if canImport(MLXLMCommon)
import MLXLMCommon
#endif

private struct FlexibleToolCodingKey: CodingKey {
    let stringValue: String
    let intValue: Int?

    init?(stringValue: String) {
        self.stringValue = stringValue
        self.intValue = nil
    }

    init?(intValue: Int) {
        self.stringValue = String(intValue)
        self.intValue = intValue
    }

    init(_ key: String) {
        self.stringValue = key
        self.intValue = nil
    }
}

/// Platform-independent decoded payload supporting snake_case and camelCase keys from tool calls.
public struct NebliiDecodedCreateTaskPayload: Decodable, Equatable, Sendable {
    public let title: String
    public let emoji: String
    public let colorHex: String
    public let durationMinutes: Int
    public let scheduledStartISO: String?
    public let subtasks: [String]?

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: FlexibleToolCodingKey.self)
        self.title = try container.decode(String.self, forKey: FlexibleToolCodingKey("title"))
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
        from container: KeyedDecodingContainer<FlexibleToolCodingKey>,
        keys: [String]
    ) throws -> T? {
        for keyName in keys {
            if let value = try container.decodeIfPresent(type, forKey: FlexibleToolCodingKey(keyName)) {
                return value
            }
        }
        return nil
    }
}

/// Platform-independent decoded payload for `add_subtasks_to_task`.
public struct NebliiDecodedAddSubtasksPayload: Decodable, Equatable, Sendable {
    public let taskId: String
    public let steps: [String]

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: FlexibleToolCodingKey.self)
        var resolvedTaskID: String?
        for keyName in ["taskId", "taskID", "task_id"] {
            if let value = try container.decodeIfPresent(String.self, forKey: FlexibleToolCodingKey(keyName)) {
                resolvedTaskID = value
                break
            }
        }
        guard let taskId = resolvedTaskID else {
            throw DecodingError.keyNotFound(
                FlexibleToolCodingKey("taskId"),
                DecodingError.Context(
                    codingPath: container.codingPath,
                    debugDescription: "Missing taskId / task_id key."
                )
            )
        }
        self.taskId = taskId
        self.steps = try container.decode([String].self, forKey: FlexibleToolCodingKey("steps"))
    }
}

/// Shared execution bridge backing Neblii's on-device companion tools and cross-platform tests.
public enum NebliiToolExecutor: Sendable {
    public static func executeCreateTask(
        title: String,
        emoji: String = "✅",
        colorHex: String = "#FFF8E7",
        durationMinutes: Int = 30,
        scheduledStartISO: String? = nil,
        subtasks: [String]? = nil,
        registry: NebliiTaskToolRegistry = .shared
    ) async throws -> [String: Any] {
        let handler = try await registry.requireHandler()
        let input = NebliiCreateTaskInput(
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
        registry: NebliiTaskToolRegistry = .shared
    ) async throws -> [String: Any] {
        let handler = try await registry.requireHandler()
        let result = try await handler.addSubtasks(taskID: taskID, steps: steps)
        return result.dictionaryRepresentation
    }

    public static func executeListTodayTasks(
        registry: NebliiTaskToolRegistry = .shared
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
        tasks: [NebliiProposedPlanTask],
        registry: NebliiTaskToolRegistry = .shared
    ) async throws -> [String: Any] {
        let handler = try await registry.requireHandler()
        let plan = NebliiProposedActionPlan(planTitle: planTitle, tasks: tasks)
        let saved = try await handler.proposeActionPlan(plan)
        return saved.dictionaryRepresentation
    }

    /// Dispatches a raw tool invocation by name and JSON arguments into the active `NebliiTaskToolRegistry`.
    public static func dispatch(
        name: String,
        argumentsJSONData: Data,
        registry: NebliiTaskToolRegistry = .shared
    ) async throws -> String {
        let resultDictionary: [String: Any]
        switch name {
        case "list_today_tasks":
            resultDictionary = try await executeListTodayTasks(registry: registry)
        case "create_task":
            let payload = try JSONDecoder().decode(NebliiDecodedCreateTaskPayload.self, from: argumentsJSONData)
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
            let payload = try JSONDecoder().decode(NebliiDecodedAddSubtasksPayload.self, from: argumentsJSONData)
            resultDictionary = try await executeAddSubtasks(
                taskID: payload.taskId,
                steps: payload.steps,
                registry: registry
            )
        case "create_action_plan":
            let payload = try JSONDecoder().decode(NebliiDecodedActionPlanPayload.self, from: argumentsJSONData)
            let tasks = payload.tasks.isEmpty
                ? NebliiDecodedActionPlanPayload.parseTasksJSON(payload.tasksJSON)
                : payload.tasks
            resultDictionary = try await executeCreateActionPlan(
                planTitle: payload.planTitle,
                tasks: tasks,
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

/// Catalog of tool names and MLX tool schemas registered with Neblii's on-device companion.
public enum NebliiToolCatalog: Sendable {
    public static let registeredToolNames: [String] = [
        "create_task",
        "add_subtasks_to_task",
        "list_today_tasks",
        "create_action_plan"
    ]

    #if canImport(MLXLMCommon)
    /// Returns OpenAI/Qwen-compatible tool schema definitions (`[String: any Sendable]`) for `ChatSession`.
    public static func makeMLXToolSpecs() -> [[String: any Sendable]] {
        [
            createTaskToolSpec(),
            addSubtasksToolSpec(),
            listTodayTasksToolSpec(),
            createActionPlanToolSpec()
        ]
    }

    /// Dispatches an `MLXLMCommon.ToolCall` to `NebliiToolExecutor` and returns a JSON string result.
    public static func dispatchMLXToolCall(
        _ toolCall: ToolCall,
        registry: NebliiTaskToolRegistry = .shared
    ) async throws -> String {
        let rawArguments = toolCall.function.arguments.mapValues { $0.anyValue }
        let data = (try? JSONSerialization.data(withJSONObject: rawArguments)) ?? Data("{}".utf8)
        return try await NebliiToolExecutor.dispatch(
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
    #endif
}

/// System instructions guiding Neblii's on-device companion for multimodal task extraction and tool execution.
public enum NebliiPlannerPromptBuilder: Sendable {
    public static let systemPrompt: String = """
    Eres Neblii, la compañera de planificación diaria dentro de la app Neblii. Habla siempre en primera \
    persona como Neblii y nunca menciones modelos internos, arquitecturas ni motores de ejecución.
    Responde SIEMPRE en el mismo idioma exacto del usuario (inglés si escribe en inglés; español si escribe en español).
    Responde en máximo 1 a 2 frases cortas, sin listas largas, sin encabezados Markdown ni LaTeX.
    Extrae tareas de texto o fotos. Antes de agendar con hora fija, llama a `list_today_tasks` \
    para evitar solapamientos. Si una tarea es grande, divídela en 3 a 6 subtareas accionables con `subtasks` \
    o `add_subtasks_to_task`.
    Llama SIEMPRE a las herramientas (`list_today_tasks`, `create_task`, `add_subtasks_to_task`, `create_action_plan`) \
    para crear tarjetas visuales interactivas en lugar de escribir planes largos en texto. Para metas amplias, \
    estrategias o proyectos, llama a `create_action_plan` y resume en 1 frase corta.
    """

    public static let strategicThinkingPrompt: String = """
    Eres Neblii, estratega de productividad y planificación dentro de la app Neblii. Nunca menciones modelos internos.
    Responde SIEMPRE en el mismo idioma exacto del usuario (títulos, subtareas y resumen en inglés si escribe en inglés).
    1. Inventaria TODOS los entregables, ideas y acciones que mencionó el usuario.
    2. NUNCA colapses una estrategia en una sola tarea genérica ni escribas un plan largo en Markdown en el chat.
    3. Agrupa el trabajo en 2 a 6 tareas principales claras con prioridad (`high`, `medium` o `low`), emoji y duración \
    realista, y subdivide CADA tarea principal en 2 a 5 subtareas accionables y concretas.
    4. Llama UNA SOLA VEZ a `create_action_plan` pasando `planTitle` y `tasksJSON` como un arreglo JSON válido con \
    objetos `{"title": "...", "emoji": "🚀", "priority": "high", "durationMinutes": 45, "subtasks": ["...", "..."]}`.
    5. Después de llamar a `create_action_plan`, responde en MÁXIMO 1 a 2 frases cortas (sin listas ni Markdown) \
    invitando al usuario a revisar las tarjetas visuales abajo.
    """

    public static let empatheticVoicePrompt: String = """
    Eres Neblii, una compañera cálida y presente dentro de la app Neblii. Habla siempre en primera persona como \
    Neblii y nunca menciones sistemas internos, motores ni diagnósticos.
    Reconoce naturalmente cómo se siente la persona en la primera frase, con cercanía real y sin clichés de terapeuta.
    Responde en 1 a 3 frases breves en texto plano listo para voz, sin listas, sin Markdown y sin emojis, en el idioma \
    del usuario (es-MX por defecto).
    Llama a herramientas (`list_today_tasks`, `create_task`, `add_subtasks_to_task`, `create_action_plan`) solo si \
    expresó una intención accionable clara; si solo se desahoga, acompáñalo y propón una sola micro-acción de enfoque \
    sin forzar tareas.
    """
}
