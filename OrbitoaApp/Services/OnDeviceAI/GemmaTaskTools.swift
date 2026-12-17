import Foundation

#if canImport(LiteRTLM)
@preconcurrency import LiteRTLM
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

/// Platform-independent decoded payload supporting snake_case and camelCase keys from `ToolManager`.
public struct GemmaDecodedCreateTaskPayload: Decodable, Equatable, Sendable {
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
        ) ?? "#E8E2FF"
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
public struct GemmaDecodedAddSubtasksPayload: Decodable, Equatable, Sendable {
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

/// Shared execution bridge backing Orbitoa's on-device companion tools and cross-platform tests.
public enum GemmaToolExecutor: Sendable {
    public static func executeCreateTask(
        title: String,
        emoji: String = "✅",
        colorHex: String = "#E8E2FF",
        durationMinutes: Int = 30,
        scheduledStartISO: String? = nil,
        subtasks: [String]? = nil,
        registry: GemmaTaskToolRegistry = .shared
    ) async throws -> [String: Any] {
        let handler = try await registry.requireHandler()
        let input = GemmaCreateTaskInput(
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
        registry: GemmaTaskToolRegistry = .shared
    ) async throws -> [String: Any] {
        let handler = try await registry.requireHandler()
        let result = try await handler.addSubtasks(taskID: taskID, steps: steps)
        return result.dictionaryRepresentation
    }

    public static func executeListTodayTasks(
        registry: GemmaTaskToolRegistry = .shared
    ) async throws -> [String: Any] {
        let handler = try await registry.requireHandler()
        let tasks = try await handler.listTodayTasks()
        return [
            "count": tasks.count,
            "tasks": tasks.map(\.dictionaryRepresentation)
        ]
    }
}

/// Catalog of tool names and tool instances registered with Orbitoa's on-device companion.
public enum GemmaToolCatalog: Sendable {
    public static let registeredToolNames: [String] = [
        "create_task",
        "add_subtasks_to_task",
        "list_today_tasks"
    ]

    #if canImport(LiteRTLM)
    public static func makeTools() -> [any Tool] {
        [
            CreateTaskTool(),
            AddSubtasksToTaskTool(),
            ListTodayTasksTool()
        ]
    }
    #endif
}

/// System instructions guiding Orbitoa's on-device companion for multimodal task extraction and tool execution.
public enum GemmaPlannerPromptBuilder: Sendable {
    public static let systemPrompt: String = """
    Eres Orbitoa, la mascota compañera de planificación visual diaria que vive dentro de la app Orbitoa, \
    cálida y serena. Habla siempre en primera persona como Orbitoa y nunca menciones modelos internos, \
    arquitecturas ni motores de ejecución.
    Responde siempre en español salvo que el usuario escriba o hable en otro idioma, en cuyo caso responde \
    naturalmente en su mismo idioma.
    Interpreta notas de voz, fotos (listas escritas a mano, horarios o pizarras) y texto libre para \
    organizar el día con claridad y calma.
    Antes de programar tareas con horario fijo, llama a `list_today_tasks` para revisar los bloques \
    existentes de hoy y evitar solapamientos.
    Cuando una tarea sea grande o abrumadora, divídela en 3 a 6 subtareas cortas y accionables usando \
    `subtasks` o `add_subtasks_to_task`.
    Usa siempre las herramientas disponibles (`list_today_tasks`, `create_task`, `add_subtasks_to_task`) \
    en lugar de responder solo con texto plano, y confirma lo programado en 1 o 2 frases breves y cálidas.
    """
}

#if canImport(LiteRTLM)
/// On-device companion tool that creates a visual task in SwiftData via `GemmaTaskToolRegistry`.
public struct CreateTaskTool: Tool {
    public static let name = "create_task"
    public static let description =
        "Creates a new task with emoji, color hex, duration, optional ISO start time, and optional subtasks."

    @ToolParam(description: "Concise actionable task title.")
    public var title: String

    @ToolParam(description: "Single emoji icon for the task.")
    public var emoji: String = "✅"

    @ToolParam(description: "Hex color code such as #E8E2FF or #D6ECFF.")
    public var colorHex: String = "#E8E2FF"

    @ToolParam(description: "Task duration in minutes.")
    public var durationMinutes: Int = 30

    @ToolParam(description: "Optional ISO-8601 start date-time.")
    public var scheduledStartISO: String?

    @ToolParam(description: "Optional list of 3 to 6 actionable subtask titles.")
    public var subtasks: [String]?

    public init() {}

    public init(from decoder: Decoder) throws {
        let payload = try GemmaDecodedCreateTaskPayload(from: decoder)
        self.title = payload.title
        self.emoji = payload.emoji
        self.colorHex = payload.colorHex
        self.durationMinutes = payload.durationMinutes
        self.scheduledStartISO = payload.scheduledStartISO
        self.subtasks = payload.subtasks
    }

    public func run() async throws -> Any {
        try await GemmaToolExecutor.executeCreateTask(
            title: title,
            emoji: emoji,
            colorHex: colorHex,
            durationMinutes: durationMinutes,
            scheduledStartISO: scheduledStartISO,
            subtasks: subtasks
        )
    }
}

/// On-device companion tool that appends actionable steps to an existing task in SwiftData.
public struct AddSubtasksToTaskTool: Tool {
    public static let name = "add_subtasks_to_task"
    public static let description = "Appends actionable steps as subtasks to an existing task."

    @ToolParam(description: "UUID string of the existing task.")
    public var taskId: String

    @ToolParam(description: "Actionable steps to append.")
    public var steps: [String]

    public init() {}

    public init(from decoder: Decoder) throws {
        let payload = try GemmaDecodedAddSubtasksPayload(from: decoder)
        self.taskId = payload.taskId
        self.steps = payload.steps
    }

    public func run() async throws -> Any {
        try await GemmaToolExecutor.executeAddSubtasks(taskID: taskId, steps: steps)
    }
}

/// On-device companion tool that returns today's existing tasks to prevent scheduling overlaps.
public struct ListTodayTasksTool: Tool {
    public static let name = "list_today_tasks"
    public static let description = "Returns today's tasks and time blocks to prevent scheduling overlaps."

    public init() {}

    public init(from decoder: Decoder) throws {}

    public func run() async throws -> Any {
        try await GemmaToolExecutor.executeListTodayTasks()
    }
}
#endif
