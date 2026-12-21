import Foundation

/// Converts structured Markdown plans into interactive `GemmaProposedActionPlan` cards when an
/// on-device model responds in prose instead of invoking `create_action_plan`, and cleans raw markup.
public enum GemmaActionPlanTextExtractor: Sendable {
    private static let maxExtractedTasks = 6
    private static let maxSubtasksPerTask = 5
    private static let verboseReplyThreshold = 340

    private static let englishMarkers: [String] = [
        " the ", " for ", " and ", " with ", " want ", " help ", " make ",
        " launch ", " strategy ", " waitlist ", " campaign ", " content ", " tasks ", " plan "
    ]

    private static let spanishMarkers: [String] = [
        " el ", " la ", " los ", " las ", " para ", " con ", " quiero ",
        " ayuda ", " estrategia ", " lanzamiento ", " tareas ", " pasos ", " campaña "
    ]

    /// Extracts a structured `GemmaProposedActionPlan` when `rawReply` contains 2+ actionable steps.
    public static func extractPlanIfStructured(
        from rawReply: String,
        userRequestText: String
    ) -> GemmaProposedActionPlan? {
        let cleaned = sanitizeDisplayMarkdown(rawReply)
        guard !cleaned.isEmpty else { return nil }

        let parsed = parseSteps(from: cleaned)
        guard parsed.count >= 2 else { return nil }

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
            return GemmaProposedPlanTask(
                title: item.title,
                emoji: inferredEmoji(for: item.title),
                priorityRaw: priority.rawValue,
                durationMinutes: duration,
                subtasks: Array(item.subtasks.prefix(maxSubtasksPerTask))
            )
        }

        let planTitle = inferredPlanTitle(from: userRequestText, fallbackEnglish: isLikelyEnglish(userRequestText))
        return GemmaProposedActionPlan(planTitle: planTitle, tasks: tasks)
    }

    /// Reconciles tool-created plans or synthesizes visual plan cards from structured prose replies.
    public static func resolvePlanAndReply(
        sanitizedReply: String,
        rawReply: String,
        newlyCreated: [GemmaCreatedTaskResult],
        newPlans: [GemmaProposedActionPlan],
        userRequestText: String
    ) -> (reply: String, plans: [GemmaProposedActionPlan]) {
        var resolvedPlans = newPlans
        if resolvedPlans.isEmpty && newlyCreated.isEmpty,
           let extracted = extractPlanIfStructured(from: sanitizedReply, userRequestText: userRequestText) {
            resolvedPlans = [extracted]
        }

        if let firstPlan = resolvedPlans.first,
           GemmaInferenceResponse.isDegradedReply(sanitizedReply) || shouldReplaceVerbosePlanReply(sanitizedReply) {
            return (compactSummary(for: firstPlan, userRequestText: userRequestText), resolvedPlans)
        }
        if !newlyCreated.isEmpty && GemmaInferenceResponse.isDegradedReply(sanitizedReply) {
            return (GemmaInferenceResponse.positiveConfirmationText(for: newlyCreated), resolvedPlans)
        }
        let cleaned = sanitizeDisplayMarkdown(sanitizedReply.isEmpty ? rawReply : sanitizedReply)
        return (cleaned, resolvedPlans)
    }

    /// Returns true when a reply accompanying an already-created plan card is still a verbose Markdown dump.
    public static func shouldReplaceVerbosePlanReply(_ reply: String) -> Bool {
        let trimmed = reply.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.count > verboseReplyThreshold { return true }
        let markers = ["### ", "## ", "**Paso ", "**Step ", "* **Acción", "* **Action"]
        return markers.contains { trimmed.contains($0) }
    }

    /// Builds a concise 1-sentence chat bubble intro matching the user's language for visual plan cards.
    public static func compactSummary(
        for plan: GemmaProposedActionPlan,
        userRequestText: String
    ) -> String {
        let taskCount = plan.tasks.count
        let subtaskCount = plan.totalSubtaskCount
        if isLikelyEnglish(userRequestText) {
            let taskWord = taskCount == 1 ? "task" : "tasks"
            let subWord = subtaskCount == 1 ? "subtask" : "subtasks"
            return "I organized your plan into \(taskCount) main \(taskWord) and \(subtaskCount) \(subWord). "
                + "Review the cards below to add them to your day."
        }
        let taskWord = taskCount == 1 ? "tarea principal" : "tareas principales"
        let subWord = subtaskCount == 1 ? "subtarea" : "subtareas"
        return "Organicé tu plan en \(taskCount) \(taskWord) y \(subtaskCount) \(subWord). "
            + "Revisa las tarjetas abajo para agregarlas a tu día."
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

    /// Heuristic language check favoring English when the user's prompt is written in English.
    public static func isLikelyEnglish(_ text: String) -> Bool {
        let padded = " \(text.lowercased()) "
        let enHits = englishMarkers.reduce(0) { $0 + (padded.contains($1) ? 1 : 0) }
        let esHits = spanishMarkers.reduce(0) { $0 + (padded.contains($1) ? 1 : 0) }
        return enHits > esHits
    }
}

private extension GemmaActionPlanTextExtractor {
    struct ParsedStep {
        let title: String
        var subtasks: [String]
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

    static func extractStepHeading(from line: String) -> String? {
        if isIgnoredSectionHeading(line) { return nil }

        let patterns = [
            #"^\*\*(?:Paso|Step)\s*\d+[:.\-–]?\s*(.+?)\*\*$"#,
            #"^(?:Paso|Step)\s*\d+[:.\-–]\s*(.+)$"#,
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
        guard line.hasPrefix("* ") || line.hasPrefix("- ") || line.hasPrefix("• ") else {
            return nil
        }
        var body = String(line.dropFirst(2)).trimmingCharacters(in: .whitespaces)
        body = stripInlineMarkdown(body)
        for prefix in ["Acción:", "Action:", "Tarea:", "Task:", "Paso:", "Step:"] {
            if body.lowercased().hasPrefix(prefix.lowercased()) {
                body = String(body.dropFirst(prefix.count)).trimmingCharacters(in: .whitespaces)
                break
            }
        }
        guard body.count >= 4 else { return nil }
        return truncate(body, limit: 110)
    }

    static func isOutcomeOnlyBullet(_ line: String) -> Bool {
        let clean = stripInlineMarkdown(String(line.dropFirst(2))).lowercased()
        return clean.hasPrefix("resultado:") || clean.hasPrefix("result:") || clean.hasPrefix("outcome:")
    }

    static func isIgnoredSectionHeading(_ line: String) -> Bool {
        let lower = stripInlineMarkdown(line).lowercased()
        let ignored = ["fase ", "phase ", "resumen de prioridades", "priority summary", "summary:"]
        return ignored.contains { lower.hasPrefix($0) }
    }

    static func inferredPlanTitle(from userText: String, fallbackEnglish: Bool) -> String {
        let trimmed = userText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return fallbackEnglish ? "Action Plan" : "Plan de acción" }
        let lower = trimmed.lowercased()
        if lower.contains("launch") || lower.contains("lanzamiento") {
            return fallbackEnglish ? "Launch Strategy" : "Estrategia de lanzamiento"
        }
        if lower.contains("kickstarter") || lower.contains("waitlist") {
            return fallbackEnglish ? "Waitlist & Launch Plan" : "Plan de waitlist y lanzamiento"
        }
        return fallbackEnglish ? "Action Plan" : "Plan de acción"
    }

    static func inferredEmoji(for title: String) -> String {
        let lower = title.lowercased()
        if lower.contains("content") || lower.contains("contenido") || lower.contains("video") { return "🎬" }
        if lower.contains("waitlist") || lower.contains("landing") || lower.contains("pago") { return "💳" }
        if lower.contains("kickstarter") || lower.contains("launch") || lower.contains("lanzamiento") { return "🚀" }
        if lower.contains("community") || lower.contains("comunidad") || lower.contains("social") { return "💬" }
        if lower.contains("value") || lower.contains("valor") || lower.contains("propuesta") { return "✨" }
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
