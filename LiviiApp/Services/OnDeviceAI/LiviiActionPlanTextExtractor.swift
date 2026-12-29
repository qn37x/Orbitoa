import Foundation
#if canImport(NaturalLanguage)
import NaturalLanguage
#endif

/// Converts structured Markdown plans into interactive `LiviiProposedActionPlan` cards when an
/// on-device model responds in prose instead of invoking `create_action_plan`, and cleans raw markup.
public enum LiviiActionPlanTextExtractor: Sendable {
    private static let maxExtractedTasks = 6
    private static let maxSubtasksPerTask = 5
    private static let verboseReplyThreshold = 340

    private static let englishMarkers: [String] = [
        " the ", " for ", " and ", " with ", " want ", " help ", " make ",
        " launch ", " strategy ", " waitlist ", " campaign ", " content ", " tasks ", " plan "
    ]

    private static let taskIntentKeywords: [String] = [
        "agrega", "agregar", "añade", "añadir", "crea", "crear", "tarea", "tareas",
        "pendiente", "pendientes", "recordatorio", "organiza", "organizar", "plan",
        "add", "create", "task", "tasks", "todo", "to-do", "remind", "schedule", "organize"
    ]

    /// Extracts a structured `LiviiProposedActionPlan` from numbered, stepped, checkbox, or bulleted replies.
    public static func extractPlanIfStructured(
        from rawReply: String,
        userRequestText: String
    ) -> LiviiProposedActionPlan? {
        let cleaned = sanitizeDisplayMarkdown(rawReply)
        guard !cleaned.isEmpty else { return nil }

        let hasExplicitTaskIntent = indicatesTaskIntent(userRequestText)
        var parsed = parseSteps(from: cleaned)
        if parsed.isEmpty {
            parsed = parseStandaloneBulletTasks(from: cleaned)
        }
        let minimumCount = hasExplicitTaskIntent ? 1 : 2
        guard parsed.count >= minimumCount else { return nil }

        let limited = Array(parsed.prefix(maxExtractedTasks))
        let tasks = limited.enumerated().map { index, item in
            let priority: TaskPriority = if index < 2 {
                .high
            } else if index < 4 {
                .medium
            } else {
                .low
            }
            let duration = item.subtasks.count >= 3 ? 45 : 30
            return LiviiProposedPlanTask(
                title: item.title,
                emoji: inferredEmoji(for: item.title),
                priorityRaw: priority.rawValue,
                durationMinutes: duration,
                subtasks: Array(item.subtasks.prefix(maxSubtasksPerTask))
            )
        }

        let planTitle = inferredPlanTitle(from: userRequestText)
        return LiviiProposedActionPlan(planTitle: planTitle, tasks: tasks)
    }

    /// Returns true when a reply accompanying an already-created plan card is still a verbose Markdown dump.
    public static func shouldReplaceVerbosePlanReply(_ reply: String) -> Bool {
        let trimmed = reply.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.count > verboseReplyThreshold { return true }
        let markers = ["### ", "## ", "**Step ", "**Paso ", "**Tarea ", "* **Action", "* **Acción"]
        return markers.contains { trimmed.contains($0) }
    }

    /// Builds a concise 1-sentence chat bubble intro matching the user's language for visual plan cards.
    public static func compactSummary(
        for plan: LiviiProposedActionPlan,
        userRequestText: String
    ) -> String {
        let taskCount = plan.tasks.count
        let subtaskCount = plan.totalSubtaskCount
        let languageSignal = userRequestText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? ([plan.planTitle] + plan.tasks.map(\.title)).joined(separator: " ")
            : userRequestText
        if isLikelySpanish(languageSignal) {
            let taskWord = taskCount == 1 ? "tarea principal" : "tareas principales"
            if subtaskCount == 0 {
                return "Preparé \(taskCount) \(taskWord). Revisa las tarjetas abajo para agregarlas a tu día."
            }
            let subWord = subtaskCount == 1 ? "subtarea" : "subtareas"
            return "Organicé tu plan en \(taskCount) \(taskWord) y \(subtaskCount) \(subWord). "
                + "Revisa las tarjetas abajo para agregarlas a tu día."
        }
        let taskWord = taskCount == 1 ? "task" : "tasks"
        if subtaskCount == 0 {
            return "I prepared \(taskCount) \(taskWord). Review the cards below to add them to your day."
        }
        let subWord = subtaskCount == 1 ? "subtask" : "subtasks"
        return "I organized your plan into \(taskCount) main \(taskWord) and \(subtaskCount) \(subWord). "
            + "Review the cards below to add them to your day."
    }

    /// Detects whether `text` is phrased in Spanish using Apple NaturalLanguage with lexical fallback.
    public static func isLikelySpanish(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        #if canImport(NaturalLanguage)
        let recognizer = NLLanguageRecognizer()
        recognizer.processString(trimmed)
        if let dominant = recognizer.dominantLanguage {
            if dominant == .spanish { return true }
            if dominant == .english { return false }
        }
        #endif
        let padded = " \(trimmed.lowercased()) "
        if padded.contains("ñ") || padded.contains("¿") || padded.contains("¡") { return true }
        let spanishMarkers = [
            " para ", " con ", " que ", " una ", " los ", " las ", " del ", " por ",
            " hoy ", " mañana ", " tareas ", " tarea ", " quiero ", " necesito ",
            " hacer ", " tengo ", " organizar ", " agrega ", " añade ", " crea "
        ]
        let hits = spanishMarkers.reduce(0) { $0 + (padded.contains($1) ? 1 : 0) }
        return hits >= 2
    }

    /// Cleans stray LaTeX arrows and raw heading hashes so chat bubbles render cleanly.
    public static func sanitizeDisplayMarkdown(_ raw: String) -> String {
        var text = raw
            .replacingOccurrences(of: "$\\rightarrow$", with: "→")
            .replacingOccurrences(of: "\\rightarrow", with: "→")
            .replacingOccurrences(of: "$\\to$", with: "→")
            .replacingOccurrences(of: "\r\n", with: "\n")

        let lines = text.components(separatedBy: "\n").map { line -> String in
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("### ") || trimmed.hasPrefix("## ") || trimmed.hasPrefix("# ") {
                let heading = trimmed.drop(while: { $0 == "#" || $0 == " " })
                return "**\(heading)**"
            }
            return line
        }
        text = lines.joined(separator: "\n")
        while text.contains("\n\n\n") {
            text = text.replacingOccurrences(of: "\n\n\n", with: "\n\n")
        }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Heuristic check identifying English-phrased user requests.
    public static func isLikelyEnglish(_ text: String) -> Bool {
        let padded = " \(text.lowercased()) "
        return englishMarkers.contains { padded.contains($0) }
    }
}

private extension LiviiActionPlanTextExtractor {
    struct ParsedStep {
        let title: String
        var subtasks: [String]
    }

    static func indicatesTaskIntent(_ userText: String) -> Bool {
        let lowered = userText.lowercased()
        return taskIntentKeywords.contains { lowered.contains($0) }
    }

    static func parseSteps(from text: String) -> [ParsedStep] {
        var steps: [ParsedStep] = []
        var current: ParsedStep?

        for rawLine in text.components(separatedBy: "\n") {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty else { continue }

            if let stepTitle = extractStepHeading(from: line) {
                if let existing = current { steps.append(existing) }
                current = ParsedStep(title: stepTitle, subtasks: [])
                continue
            }

            if let bullet = extractSubtaskBullet(from: line), current != nil {
                if !isOutcomeOnlyBullet(line) {
                    current?.subtasks.append(bullet)
                }
            }
        }

        if let existing = current { steps.append(existing) }
        return steps.filter { !$0.title.isEmpty }
    }

    static func parseStandaloneBulletTasks(from text: String) -> [ParsedStep] {
        var steps: [ParsedStep] = []
        for rawLine in text.components(separatedBy: "\n") {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty else { continue }
            guard let bullet = extractSubtaskBullet(from: line), !isOutcomeOnlyBullet(line) else {
                continue
            }
            steps.append(ParsedStep(title: truncate(bullet, limit: 80), subtasks: []))
        }
        return steps
    }

    static func extractStepHeading(from line: String) -> String? {
        if isIgnoredSectionHeading(line) { return nil }

        let patterns = [
            #"^\*\*(?:Step|Paso|Tarea|Task)\s*\d+[:.\-–]?\s*(.+?)\*\*$"#,
            #"^(?:Step|Paso|Tarea|Task)\s*\d+[:.\-–]\s*(.+)$"#,
            #"^[-*•]\s+\[[ xX]\]\s+(.+)$"#,
            #"^\d+[.)]\s+\*\*(.+?)\*\*(?:[:.\-–]\s*(.*))?$"#,
            #"^\d+[.)]\s+(.+)$"#
        ]
        for pattern in patterns {
            if let captured = firstCapture(pattern: pattern, in: line) {
                let clean = stripInlineMarkdown(captured)
                if clean.count >= 4 { return truncate(clean, limit: 80) }
            }
        }
        return nil
    }

    static func extractSubtaskBullet(from line: String) -> String? {
        let stripped: String
        if line.hasPrefix("* ") || line.hasPrefix("- ") || line.hasPrefix("• ") {
            stripped = String(line.dropFirst(2)).trimmingCharacters(in: .whitespaces)
        } else {
            return nil
        }
        var body = stripped
        if body.hasPrefix("[ ] ") || body.hasPrefix("[x] ") || body.hasPrefix("[X] ") {
            body = String(body.dropFirst(4)).trimmingCharacters(in: .whitespaces)
        }
        body = stripInlineMarkdown(body)
        let prefixes = ["Action:", "Task:", "Step:", "Acción:", "Accion:", "Tarea:", "Paso:", "Subtarea:"]
        for prefix in prefixes where body.lowercased().hasPrefix(prefix.lowercased()) {
            body = String(body.dropFirst(prefix.count)).trimmingCharacters(in: .whitespaces)
            break
        }
        guard body.count >= 4 else { return nil }
        return truncate(body, limit: 110)
    }

    static func isOutcomeOnlyBullet(_ line: String) -> Bool {
        let clean = stripInlineMarkdown(String(line.dropFirst(2))).lowercased()
        return clean.hasPrefix("result:") || clean.hasPrefix("outcome:") || clean.hasPrefix("resultado:")
    }

    static func isIgnoredSectionHeading(_ line: String) -> Bool {
        let lower = stripInlineMarkdown(line).lowercased()
        let ignored = ["phase ", "fase ", "priority summary", "summary:", "resumen:"]
        return ignored.contains { lower.hasPrefix($0) }
    }

    static func inferredPlanTitle(from userText: String) -> String {
        let trimmed = userText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "Action Plan" }
        let lower = trimmed.lowercased()
        if lower.contains("launch") { return "Launch Strategy" }
        if lower.contains("lanzamiento") { return "Plan de lanzamiento" }
        if lower.contains("kickstarter") || lower.contains("waitlist") {
            return "Waitlist & Launch Plan"
        }
        return isLikelySpanish(trimmed) ? "Plan de acción" : "Action Plan"
    }

    static func inferredEmoji(for title: String) -> String {
        let lower = title.lowercased()
        if lower.contains("content") || lower.contains("video") { return "🎬" }
        if lower.contains("waitlist") || lower.contains("landing") || lower.contains("payment") { return "💳" }
        if lower.contains("kickstarter") || lower.contains("launch") || lower.contains("lanzamiento") { return "🚀" }
        if lower.contains("community") || lower.contains("social") { return "💬" }
        if lower.contains("value") || lower.contains("proposal") { return "✨" }
        if lower.contains("comprar") || lower.contains("buy") || lower.contains("súper") { return "🛒" }
        return "🎯"
    }

    static func stripInlineMarkdown(_ text: String) -> String {
        text
            .replacingOccurrences(of: "**", with: "")
            .replacingOccurrences(of: "__", with: "")
            .replacingOccurrences(of: "*", with: "")
            .replacingOccurrences(of: "`", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func truncate(_ text: String, limit: Int) -> String {
        guard text.count > limit else { return text }
        let end = text.index(text.startIndex, offsetBy: max(1, limit - 1))
        return "\(text[..<end].trimmingCharacters(in: .whitespacesAndNewlines))…"
    }

    static func firstCapture(pattern: String, in text: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            return nil
        }
        let range = NSRange(text.startIndex ..< text.endIndex, in: text)
        guard let match = regex.firstMatch(in: text, range: range),
              match.numberOfRanges > 1,
              let captureRange = Range(match.range(at: 1), in: text) else {
            return nil
        }
        return String(text[captureRange]).trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
