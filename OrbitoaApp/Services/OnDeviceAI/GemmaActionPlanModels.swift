import Foundation

/// Single main task inside a multi-task strategic plan proposed by Orbitoa's on-device AI.
public struct GemmaProposedPlanTask: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public let title: String
    public let emoji: String
    public let priorityRaw: String
    public let durationMinutes: Int
    public let subtasks: [String]
    public let colorHex: String

    public init(
        id: UUID = UUID(),
        title: String,
        emoji: String = "🎯",
        priorityRaw: String = TaskPriority.medium.rawValue,
        durationMinutes: Int = 30,
        subtasks: [String] = [],
        colorHex: String = "#FBF6E2"
    ) {
        self.id = id
        self.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        self.emoji = emoji.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "🎯" : emoji
        self.priorityRaw = Self.normalizePriority(priorityRaw)
        self.durationMinutes = max(5, min(durationMinutes, 480))
        self.subtasks = subtasks
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        self.colorHex = colorHex.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "#FBF6E2" : colorHex
    }

    public var resolvedPriority: TaskPriority {
        TaskPriority(rawValue: priorityRaw) ?? .medium
    }

    private static func normalizePriority(_ raw: String) -> String {
        switch raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "high", "alta", "urgent", "urgente", "p1":
            return TaskPriority.high.rawValue
        case "low", "baja", "optional", "p3":
            return TaskPriority.low.rawValue
        default:
            return TaskPriority.medium.rawValue
        }
    }
}

/// Multi-task strategic plan awaiting user confirmation in the AI companion chat.
public struct GemmaProposedActionPlan: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public let planTitle: String
    public let tasks: [GemmaProposedPlanTask]

    public init(
        id: UUID = UUID(),
        planTitle: String,
        tasks: [GemmaProposedPlanTask]
    ) {
        self.id = id
        let trimmed = planTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        self.planTitle = trimmed.isEmpty ? "Action Plan" : trimmed
        self.tasks = tasks.filter { !$0.title.isEmpty }
    }

    public var totalSubtaskCount: Int {
        tasks.reduce(0) { $0 + $1.subtasks.count }
    }

    public var dictionaryRepresentation: [String: Any] {
        [
            "status": "preview_ready",
            "planTitle": planTitle,
            "mainTaskCount": tasks.count,
            "totalSubtaskCount": totalSubtaskCount,
            "taskTitles": tasks.map(\.title)
        ]
    }
}

private struct PlanCodingKey: CodingKey {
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

private struct RawPlanTaskItem: Decodable {
    let title: String
    let emoji: String
    let priority: String
    let durationMinutes: Int
    let subtasks: [String]
    let colorHex: String

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: PlanCodingKey.self)
        let decodedTitle = Self.decodeFirst(String.self, from: container, keys: ["title", "name", "task"]) ?? ""
        self.title = decodedTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        self.emoji = Self.decodeFirst(String.self, from: container, keys: ["emoji", "icon"]) ?? "🎯"
        self.priority = Self.decodeFirst(String.self, from: container, keys: ["priority", "priorityRaw"]) ?? "medium"
        self.durationMinutes = Self.decodeFirst(
            Int.self,
            from: container,
            keys: ["durationMinutes", "duration_minutes", "duration"]
        ) ?? 30
        self.subtasks = Self.decodeFirst(
            [String].self,
            from: container,
            keys: ["subtasks", "steps", "sub_tasks"]
        ) ?? []
        self.colorHex = Self.decodeFirst(
            String.self,
            from: container,
            keys: ["colorHex", "color_hex"]
        ) ?? "#FBF6E2"
    }

    func toPlanTask() -> GemmaProposedPlanTask {
        GemmaProposedPlanTask(
            title: title,
            emoji: emoji,
            priorityRaw: priority,
            durationMinutes: durationMinutes,
            subtasks: subtasks,
            colorHex: colorHex
        )
    }

    private static func decodeFirst<T: Decodable>(
        _ type: T.Type,
        from container: KeyedDecodingContainer<PlanCodingKey>,
        keys: [String]
    ) -> T? {
        for key in keys {
            if let value = try? container.decodeIfPresent(type, forKey: PlanCodingKey(key)) {
                return value
            }
        }
        return nil
    }
}

/// Flexible payload decoder for `create_action_plan` supporting JSON strings or inline task arrays.
public struct GemmaDecodedActionPlanPayload: Decodable, Equatable, Sendable {
    public let planTitle: String
    public let tasksJSON: String
    public let tasks: [GemmaProposedPlanTask]

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: PlanCodingKey.self)
        let title = Self.decodeFirstString(
            from: container,
            keys: ["planTitle", "plan_title", "title", "goal"]
        ) ?? "Action Plan"
        self.planTitle = title

        if let rawJSON = Self.decodeFirstString(from: container, keys: ["tasksJSON", "tasks_json", "tasks"]) {
            self.tasksJSON = rawJSON
            self.tasks = Self.parseTasksJSON(rawJSON)
            return
        }

        if let items = try? container.decodeIfPresent([RawPlanTaskItem].self, forKey: PlanCodingKey("tasks")) {
            let mapped = items.map { $0.toPlanTask() }.filter { !$0.title.isEmpty }
            self.tasks = mapped
            self.tasksJSON = (try? String(data: JSONEncoder().encode(mapped), encoding: .utf8)) ?? "[]"
            return
        }

        self.tasksJSON = "[]"
        self.tasks = []
    }

    /// Parses a JSON array (or object wrapping `tasks`) into normalized `GemmaProposedPlanTask` values.
    public static func parseTasksJSON(_ rawJSON: String) -> [GemmaProposedPlanTask] {
        let cleaned = stripMarkdownCodeFences(rawJSON)
        guard let data = cleaned.data(using: .utf8) else { return [] }
        if let items = try? JSONDecoder().decode([RawPlanTaskItem].self, from: data) {
            return items.map { $0.toPlanTask() }.filter { !$0.title.isEmpty }
        }
        struct Wrapper: Decodable { let tasks: [RawPlanTaskItem] }
        if let wrapped = try? JSONDecoder().decode(Wrapper.self, from: data) {
            return wrapped.tasks.map { $0.toPlanTask() }.filter { !$0.title.isEmpty }
        }
        return []
    }

    private static func stripMarkdownCodeFences(_ raw: String) -> String {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.hasPrefix("```") {
            if let newline = text.firstIndex(of: "\n") {
                text = String(text[text.index(after: newline)...])
            }
            if text.hasSuffix("```") {
                text = String(text.dropLast(3))
            }
        }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func decodeFirstString(
        from container: KeyedDecodingContainer<PlanCodingKey>,
        keys: [String]
    ) -> String? {
        for key in keys {
            if let value = try? container.decodeIfPresent(String.self, forKey: PlanCodingKey(key)) {
                return value
            }
        }
        return nil
    }
}

/// Heuristic detector automatically deciding when Orbitoa activates local Thinking Mode for strategic decomposition.
public enum GemmaThinkingModeDetector: Sendable {
    public static let audioDurationThresholdSeconds: Double = 10.0
    public static let wordCountThreshold: Int = 14

    private static let strategicKeywords: [String] = [
        "estrategia", "lanzamiento", "plan", "proyecto", "roadmap",
        "subtarea", "pasos", "organiza", "divide", "desglosa",
        "estructura", "objetivo", "meta", "campaña", "prioriza", "agenda",
        "strategy", "launch", "project", "breakdown", "break down",
        "milestone", "milestones", "subtask", "organize", "structure",
        "steps", "goal", "campaign", "prioritize", "schedule", "brain dump"
    ]

    private static let chainingConnectors: [String] = [
        " and ", " then ", " also ", " after that ", " plus ",
        " y ", " luego ", " después ", " despues ", " también ", " tambien ", " además ", " ademas "
    ]

    public static func shouldEnableThinking(
        text: String,
        audioClips: [GemmaAudioClip],
        userRequestedDeepPlan: Bool = false
    ) -> Bool {
        if userRequestedDeepPlan { return true }
        let validClips = audioClips.filter { !$0.wavData.isEmpty }
        if validClips.count > 1 { return true }
        let totalAudioSeconds = validClips.reduce(0.0) { $0 + $1.durationSeconds }
        if totalAudioSeconds >= audioDurationThresholdSeconds { return true }

        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        let words = trimmed.split(whereSeparator: { $0.isWhitespace || $0.isNewline })
        if words.count >= wordCountThreshold { return true }

        let lowered = " \(trimmed.lowercased()) "
        if strategicKeywords.contains(where: { lowered.contains($0) }) {
            return true
        }

        let separatorCount = trimmed.filter { $0 == "," || $0 == ";" || $0 == "\n" }.count
        if separatorCount >= 2 { return true }

        let connectorHits = chainingConnectors.reduce(0) { count, token in
            count + (lowered.contains(token) ? 1 : 0)
        }
        return connectorHits >= 2
    }
}

/// Strips leaked internal reasoning tags from model replies while preserving clean user-facing text.
public enum GemmaThoughtSanitizer: Sendable {
    public static func stripThoughtBlocks(from text: String) -> String {
        var result = text
        let patterns = [
            #"(?is)<thought>.*?</thought>"#,
            #"(?is)<\|thought\|>.*?<\|/thought\|>"#
        ]
        for pattern in patterns {
            if let regex = try? NSRegularExpression(pattern: pattern) {
                let range = NSRange(result.startIndex ..< result.endIndex, in: result)
                result = regex.stringByReplacingMatches(in: result, range: range, withTemplate: "")
            }
        }
        return result.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
