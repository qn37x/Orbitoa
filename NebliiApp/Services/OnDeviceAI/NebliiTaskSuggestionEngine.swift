import Foundation

/// Lightweight completion transport for isolated structured JSON suggestions via on-device MLX.
public protocol NebliiStructuredTextCompleting: Sendable {
    func completeJSON(systemPrompt: String, userPrompt: String, maxTokens: Int) async throws -> String?
}

/// Production completer reusing the shared `NebliiPlannerEngine` when a local MLX model is ready.
public struct LiveNebliiStructuredTextCompleter: NebliiStructuredTextCompleting {
    private let engine: NebliiPlannerEngine

    public init(engine: NebliiPlannerEngine = .shared) {
        self.engine = engine
    }

    public func completeJSON(
        systemPrompt: String,
        userPrompt: String,
        maxTokens: Int
    ) async throws -> String? {
        let modelURL = await MainActor.run {
            NebliiModelDownloadManager.shared.state.modelURL
        }
        guard let modelURL else { return nil }
        return try await engine.completeOneShot(
            systemPrompt: systemPrompt,
            userPrompt: userPrompt,
            modelURL: modelURL,
            maxTokens: maxTokens
        )
    }
}

/// Snapshot of the currently selected To-Do list and its tasks for relevance-gated AI suggestions.
public struct NebliiListSuggestionContext: Equatable, Sendable {
    public let listName: String?
    public let listDetails: String
    public let listCategory: String?
    public let existingTaskTitles: [String]
    public let completedTaskTitles: [String]

    public init(
        listName: String?,
        listDetails: String = "",
        listCategory: String? = nil,
        existingTaskTitles: [String] = [],
        completedTaskTitles: [String] = []
    ) {
        self.listName = listName
        self.listDetails = listDetails
        self.listCategory = listCategory
        self.existingTaskTitles = existingTaskTitles
        self.completedTaskTitles = completedTaskTitles
    }

    /// True when there is enough concrete list context to suggest relevant tasks.
    public var hasMeaningfulSignal: Bool {
        let name = listName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let details = listDetails.trimmingCharacters(in: .whitespacesAndNewlines)
        let category = listCategory?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let hasCategory = !category.isEmpty && category.lowercased() != "general"
        return !name.isEmpty || !details.isEmpty || hasCategory || !existingTaskTitles.isEmpty
    }
}

/// Snapshot of a task for relevance-gated AI subtask generation.
public struct NebliiSubtaskSuggestionContext: Equatable, Sendable {
    public let title: String
    public let notes: String
    public let listName: String?
    public let existingSubtasks: [String]

    public init(
        title: String,
        notes: String = "",
        listName: String? = nil,
        existingSubtasks: [String] = []
    ) {
        self.title = title
        self.notes = notes
        self.listName = listName
        self.existingSubtasks = existingSubtasks
    }
}

/// On-device AI engine generating strictly relevant list task suggestions and task subtasks.
/// Returns an empty array whenever no genuinely useful, non-filler items apply.
public final class NebliiTaskSuggestionEngine: Sendable {
    public static let shared = NebliiTaskSuggestionEngine()

    private let completer: any NebliiStructuredTextCompleting

    public init(completer: any NebliiStructuredTextCompleting = LiveNebliiStructuredTextCompleter()) {
        self.completer = completer
    }

    // MARK: - List-Aware Suggested Tasks

    /// Suggests up to `maxCount` genuinely relevant tasks for the selected list, or `[]` if none apply.
    public func suggestTasks(
        for context: NebliiListSuggestionContext,
        refreshSeed: Int = 0,
        maxCount: Int = 3
    ) async -> [TodoSuggestedTask] {
        guard maxCount > 0, context.hasMeaningfulSignal else { return [] }

        if let rawJSON = try? await completer.completeJSON(
            systemPrompt: Self.listSuggestionSystemPrompt,
            userPrompt: Self.buildListSuggestionPrompt(context: context, refreshSeed: refreshSeed, maxCount: maxCount),
            maxTokens: 380
        ) {
            if Self.isExplicitEmptyJSONArray(rawJSON) {
                return []
            }
            let parsed = Self.parseSuggestedTasksJSON(rawJSON)
            if !parsed.isEmpty {
                return Self.filterSuggestedTasks(parsed, context: context, maxCount: maxCount)
            }
        }

        return Self.deterministicListSuggestions(for: context, refreshSeed: refreshSeed, maxCount: maxCount)
    }

    // MARK: - Relevant-Only Subtasks

    /// Suggests up to `maxCount` concrete, actionable subtasks, or `[]` when a task is atomic or has no useful steps.
    public func suggestSubtasks(
        for context: NebliiSubtaskSuggestionContext,
        maxCount: Int = 4
    ) async -> [String] {
        let cleanTitle = context.title.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanNotes = context.notes.trimmingCharacters(in: .whitespacesAndNewlines)
        guard maxCount > 0, !cleanTitle.isEmpty || !cleanNotes.isEmpty else { return [] }
        guard !Self.isAtomicTask(title: cleanTitle, notes: cleanNotes) else { return [] }

        if let rawJSON = try? await completer.completeJSON(
            systemPrompt: Self.subtaskSystemPrompt,
            userPrompt: Self.buildSubtaskPrompt(context: context, maxCount: maxCount),
            maxTokens: 320
        ) {
            if Self.isExplicitEmptyJSONArray(rawJSON) {
                return []
            }
            let parsed = Self.parseSubtaskStringsJSON(rawJSON)
            if !parsed.isEmpty {
                return Self.filterSubtasks(parsed, context: context, maxCount: maxCount)
            }
        }

        let fallback = TaskBreakdownEngine.suggestSubtasks(forTitle: cleanTitle, notes: cleanNotes)
        return Self.filterSubtasks(fallback, context: context, maxCount: maxCount)
    }
}

// MARK: - Prompt Construction

extension NebliiTaskSuggestionEngine {
    static let listSuggestionSystemPrompt = """
    You are Neblii's on-device task suggestion engine.
    Given a user's selected To-Do list (name, description, category, and current tasks), suggest 0 to 3 \
    genuinely useful, specific, actionable tasks that fit this exact list.
    STRICT RULES:
    - Return ONLY a valid JSON array of objects: [{"title":"...","durationMinutes":20,"priority":"medium"}]
    - Write every suggested task in the same language as the user's list and existing tasks.
    - priority must be "low", "medium", or "high".
    - Never repeat or paraphrase tasks already on the list.
    - Never output generic filler chores (like "Review to-do list", "Organize desk", "Set goals", "Stay productive").
    - If the list is too vague, already complete, or you have no genuinely useful suggestions, return [].
    - No prose, no markdown fences, JSON array only.
    """

    static let subtaskSystemPrompt = """
    You are Neblii's on-device subtask breakdown engine.
    Given a task title, optional notes, and any existing subtasks, return 0 to 4 concrete, specific, \
    actionable subtasks that genuinely help complete the task.
    STRICT RULES:
    - Return ONLY a valid JSON array of short strings: ["Step 1", "Step 2"]
    - Write every suggested subtask in the same language as the user's task title and notes.
    - Never output generic filler like "Set up your space", "Gather what you need", \
    "Take a 5-minute first step", "Keep a steady pace", or "Wrap up and celebrate".
    - Never repeat the parent task title or existing subtasks.
    - If the task is already simple/atomic, too vague, or existing subtasks already cover it, return [].
    - No prose, no markdown fences, JSON array only.
    """

    static func buildListSuggestionPrompt(
        context: NebliiListSuggestionContext,
        refreshSeed: Int,
        maxCount: Int
    ) -> String {
        var lines: [String] = []
        if let name = context.listName?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty {
            lines.append("Selected list: \(name)")
        } else {
            lines.append("Selected list: All To-Dos")
        }
        let details = context.listDetails.trimmingCharacters(in: .whitespacesAndNewlines)
        if !details.isEmpty { lines.append("List description: \(details)") }
        if let category = context.listCategory?.trimmingCharacters(in: .whitespacesAndNewlines),
           !category.isEmpty, category.lowercased() != "general" {
            lines.append("Category: \(category)")
        }
        if !context.existingTaskTitles.isEmpty {
            let joined = context.existingTaskTitles.prefix(12).joined(separator: "; ")
            lines.append("Existing active tasks (do not duplicate): \(joined)")
        }
        if !context.completedTaskTitles.isEmpty {
            let joined = context.completedTaskTitles.prefix(6).joined(separator: "; ")
            lines.append("Recently completed in this list: \(joined)")
        }
        if refreshSeed > 0 {
            lines.append("Variation #\(refreshSeed): suggest different relevant angles if genuinely useful, else [].")
        }
        lines.append("Return a JSON array of 0 to \(maxCount) tasks, or [] if none are genuinely useful.")
        return lines.joined(separator: "\n")
    }

    static func buildSubtaskPrompt(context: NebliiSubtaskSuggestionContext, maxCount: Int) -> String {
        var lines: [String] = ["Task: \(context.title.trimmingCharacters(in: .whitespacesAndNewlines))"]
        let notes = context.notes.trimmingCharacters(in: .whitespacesAndNewlines)
        if !notes.isEmpty { lines.append("Notes: \(notes)") }
        if let listName = context.listName?.trimmingCharacters(in: .whitespacesAndNewlines), !listName.isEmpty {
            lines.append("List: \(listName)")
        }
        if !context.existingSubtasks.isEmpty {
            lines.append("Existing subtasks (do not duplicate): \(context.existingSubtasks.joined(separator: "; "))")
        }
        lines.append("Return a JSON array of 0 to \(maxCount) specific subtasks, or [] if none are needed.")
        return lines.joined(separator: "\n")
    }
}

// MARK: - Parsing, Anti-Filler Filtering & Strict Relevance Gate

extension NebliiTaskSuggestionEngine {
    private struct RawSuggestedTaskPayload: Decodable {
        let title: String
        let durationMinutes: Int?
        let priority: String?

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: NebliiFlexibleCodingKey.self)
            self.title = Self.decodeFirst(
                String.self,
                from: container,
                keys: ["title", "task", "name", "text"]
            ) ?? ""
            if let intDuration = Self.decodeFirst(
                Int.self,
                from: container,
                keys: ["durationMinutes", "duration_minutes", "duration"]
            ) {
                self.durationMinutes = intDuration
            } else if let strDuration = Self.decodeFirst(
                String.self,
                from: container,
                keys: ["durationMinutes", "duration_minutes", "duration"]
            ) {
                let digits = strDuration.filter(\.isNumber)
                self.durationMinutes = Int(digits)
            } else {
                self.durationMinutes = nil
            }
            self.priority = try? container.decodeIfPresent(String.self, forKey: NebliiFlexibleCodingKey("priority"))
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

    static func stripModelWrappers(from raw: String) -> String {
        var cleaned = NebliiThoughtSanitizer.stripThoughtBlocks(from: raw)
        cleaned = cleaned
            .replacingOccurrences(of: "```json", with: "", options: .caseInsensitive)
            .replacingOccurrences(of: "```", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if let start = cleaned.firstIndex(of: "["), let end = cleaned.lastIndex(of: "]"), start <= end {
            return String(cleaned[start...end])
        }
        return cleaned
    }

    static func isExplicitEmptyJSONArray(_ raw: String) -> Bool {
        let compact = stripModelWrappers(from: raw)
            .replacingOccurrences(of: #"\s+"#, with: "", options: .regularExpression)
        return compact == "[]"
    }

    static func extractBulletLines(from raw: String) -> [String] {
        let stripped = NebliiThoughtSanitizer.stripThoughtBlocks(from: raw)
            .replacingOccurrences(of: "```json", with: "", options: .caseInsensitive)
            .replacingOccurrences(of: "```", with: "")
        let bulletPattern = #"^(\d+[\.\)\:]|[-•*])\s+(.+)$"#
        var lines: [String] = []
        for rawLine in stripped.components(separatedBy: .newlines) {
            let trimmed = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            guard trimmed.range(of: bulletPattern, options: .regularExpression) != nil else { continue }
            let cleaned = cleanStepString(trimmed)
                .trimmingCharacters(in: CharacterSet(charactersIn: "\"\'`,"))
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard !cleaned.isEmpty, !cleaned.hasPrefix("{"), !cleaned.hasPrefix("[") else { continue }
            lines.append(cleaned)
        }
        return lines
    }

    static func parseSuggestedTasksJSON(_ raw: String) -> [TodoSuggestedTask] {
        let jsonSlice = stripModelWrappers(from: raw)
        if let data = jsonSlice.data(using: .utf8) {
            if let decoded = try? JSONDecoder().decode([RawSuggestedTaskPayload].self, from: data) {
                return decoded.compactMap {
                    makeSuggestedTask(title: $0.title, duration: $0.durationMinutes, priorityRaw: $0.priority)
                }
            }
            if let stringList = try? JSONDecoder().decode([String].self, from: data) {
                return stringList.compactMap { makeSuggestedTask(title: $0, duration: nil, priorityRaw: nil) }
            }
        }
        return extractBulletLines(from: raw).compactMap {
            makeSuggestedTask(title: $0, duration: nil, priorityRaw: nil)
        }
    }

    static func parseSubtaskStringsJSON(_ raw: String) -> [String] {
        let jsonSlice = stripModelWrappers(from: raw)
        if let data = jsonSlice.data(using: .utf8),
           let decoded = try? JSONDecoder().decode([String].self, from: data) {
            return decoded.map(cleanStepString)
        }
        return extractBulletLines(from: raw)
    }

    static func filterSuggestedTasks(
        _ candidates: [TodoSuggestedTask],
        context: NebliiListSuggestionContext,
        maxCount: Int
    ) -> [TodoSuggestedTask] {
        var accepted: [TodoSuggestedTask] = []
        let existingTokenSets = context.existingTaskTitles.map(normalizedTokens)

        for item in candidates {
            let trimmed = item.title.trimmingCharacters(in: .whitespacesAndNewlines)
            guard trimmed.count >= 4, trimmed.count <= 90 else { continue }
            guard !isGenericTaskFiller(trimmed) else { continue }
            let candidateTokens = normalizedTokens(trimmed)
            guard !candidateTokens.isEmpty else { continue }

            let isDuplicateExisting = existingTokenSets.contains { isNearDuplicate(candidateTokens, $0, threshold: 0.65) }
            if isDuplicateExisting { continue }
            let isDuplicateAccepted = accepted.contains {
                isNearDuplicate(candidateTokens, normalizedTokens($0.title), threshold: 0.65)
            }
            if isDuplicateAccepted { continue }

            accepted.append(item)
            if accepted.count >= maxCount { break }
        }
        return accepted
    }

    static func filterSubtasks(
        _ candidates: [String],
        context: NebliiSubtaskSuggestionContext,
        maxCount: Int
    ) -> [String] {
        let parentTokens = normalizedTokens(context.title)
        let existingTokenSets = context.existingSubtasks.map(normalizedTokens)
        var accepted: [String] = []

        for rawStep in candidates {
            let step = cleanStepString(rawStep)
            guard step.count >= 4, step.count <= 120 else { continue }
            guard !isGenericSubtaskFiller(step) else { continue }

            let stepTokens = normalizedTokens(step)
            guard !stepTokens.isEmpty else { continue }
            if !parentTokens.isEmpty && isNearDuplicate(stepTokens, parentTokens, threshold: 0.80) { continue }
            if existingTokenSets.contains(where: { isNearDuplicate(stepTokens, $0, threshold: 0.68) }) { continue }
            if accepted.contains(where: { isNearDuplicate(stepTokens, normalizedTokens($0), threshold: 0.68) }) { continue }

            accepted.append(step)
            if accepted.count >= maxCount { break }
        }
        return accepted
    }

    /// Returns true for trivial single-action tasks that should not be padded with subtasks.
    public static func isAtomicTask(title: String, notes: String = "") -> Bool {
        let trimmedNotes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedNotes.count >= 25 { return false }

        let lower = title.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !lower.isEmpty else { return trimmedNotes.isEmpty }
        let tokens = normalizedTokens(lower)
        if tokens.isEmpty { return true }

        let atomicPhrases = [
            "drink water", "fill water", "take medication", "take meds", "take pill", "take vitamin",
            "brush teeth", "wash face", "lock door", "turn off lights", "check mail", "feed cat",
            "feed dog", "water plants", "take out trash", "take out the trash", "weigh in",
            "stretch 5", "stand up", "take a break", "open window", "charge phone"
        ]
        if atomicPhrases.contains(where: { lower.contains($0) }) { return true }
        return false
    }

    private static func makeSuggestedTask(
        title: String,
        duration: Int?,
        priorityRaw: String?
    ) -> TodoSuggestedTask? {
        let cleaned = cleanStepString(title)
        guard !cleaned.isEmpty else { return nil }
        let style = TaskBreakdownEngine.inferVisualStyle(forTitle: cleaned)
        let clampedDuration = min(180, max(5, duration ?? 20))
        let priority: TaskPriority
        switch priorityRaw?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "high": priority = .high
        case "low": priority = .low
        default: priority = .medium
        }
        let slug = cleaned.folding(options: .diacriticInsensitive, locale: .current)
            .lowercased()
            .replacingOccurrences(of: "[^a-z0-9]+", with: "-", options: .regularExpression)
        return TodoSuggestedTask(
            id: "ai-\(slug)",
            title: cleaned,
            emoji: style.emoji,
            durationMinutes: clampedDuration,
            badgeColor: style.color,
            priority: priority
        )
    }

    private static func cleanStepString(_ raw: String) -> String {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        text = text.replacingOccurrences(
            of: #"^(\d+[\.\)\:]|[-•*])\s+"#,
            with: "",
            options: .regularExpression
        )
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func isGenericTaskFiller(_ text: String) -> Bool {
        let lower = text.lowercased()
        let banned = [
            "review to-do list", "check to-do list", "organize your life", "be productive",
            "stay productive", "plan your day", "set goals", "general task", "misc task",
            "do something", "work on tasks", "check tasks"
        ]
        return banned.contains { lower == $0 || lower.contains($0) }
    }

    private static func isGenericSubtaskFiller(_ text: String) -> Bool {
        let lower = text.lowercased()
        let banned = [
            "set up your space", "gather what you need", "gather anything you need",
            "5-minute first step", "tiny 5-minute", "keep a steady pace",
            "without aiming for perfection", "wrap up and celebrate", "celebrate checking it off",
            "check off your progress", "work through the main part", "take a deep breath",
            "stay focused", "get started on", "finish the task"
        ]
        return banned.contains { lower.contains($0) }
    }

    private static func normalizedTokens(_ text: String) -> Set<String> {
        let stopwords: Set<String> = [
            "a", "an", "the", "to", "for", "of", "in", "on", "at", "and", "or", "with", "my", "your", "this", "that"
        ]
        let words = text.lowercased()
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { $0.count >= 2 && !stopwords.contains($0) }
        return Set(words)
    }

    private static func isNearDuplicate(_ lhs: Set<String>, _ rhs: Set<String>, threshold: Double) -> Bool {
        guard !lhs.isEmpty, !rhs.isEmpty else { return false }
        if lhs == rhs { return true }
        let intersection = lhs.intersection(rhs).count
        let union = lhs.union(rhs).count
        guard union > 0 else { return false }
        return Double(intersection) / Double(union) >= threshold
    }
}
