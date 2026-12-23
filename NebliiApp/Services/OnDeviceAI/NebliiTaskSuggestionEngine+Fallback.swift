import Foundation

// MARK: - Offline Relevance-Gated Fallback

extension NebliiTaskSuggestionEngine {
    private struct DomainListTemplate {
        let keywords: [String]
        let items: [(title: String, duration: Int, priority: TaskPriority)]
    }

    private static let domainTemplates: [DomainListTemplate] = [
        DomainListTemplate(
            keywords: ["grocer", "supermarket", "pantry", "shopping", "market", "meal", "food"],
            items: [
                ("Check pantry and fridge staples before shopping", 10, .medium),
                ("Pick up fresh produce and weekly proteins", 25, .medium),
                ("Restock household basics (soap, paper goods)", 15, .low),
                ("Prep washed fruit and grab-and-go snacks", 15, .low)
            ]
        ),
        DomainListTemplate(
            keywords: ["work", "sprint", "product", "project", "office", "career", "engineering", "design", "launch"],
            items: [
                ("Unblock highest-impact deliverable for this sprint", 45, .high),
                ("Follow up on open reviews or pending decisions", 15, .medium),
                ("Write a brief progress update for stakeholders", 15, .low),
                ("Clean up open notes and capture next milestone", 20, .low)
            ]
        ),
        DomainListTemplate(
            keywords: ["fitness", "workout", "gym", "run", "training", "health", "wellness", "exercise"],
            items: [
                ("Complete 10-minute mobility and warm-up routine", 10, .medium),
                ("Log workout weights, pace, or recovery notes", 10, .low),
                ("Pack gym gear and refill electrolyte bottle", 10, .low),
                ("Schedule next training session on the calendar", 10, .medium)
            ]
        ),
        DomainListTemplate(
            keywords: ["study", "school", "exam", "class", "course", "university", "homework", "research", "learn"],
            items: [
                ("Review weak-spot flashcards from last session", 20, .high),
                ("Summarize key concepts in your own words", 25, .medium),
                ("Complete one timed practice set without notes", 30, .high),
                ("List open questions to resolve before the deadline", 15, .low)
            ]
        ),
        DomainListTemplate(
            keywords: ["home", "house", "clean", "chore", "apartment", "kitchen", "laundry", "maintenance"],
            items: [
                ("Clear and wipe kitchen counters and sink", 15, .medium),
                ("Run and fold one load of laundry", 30, .medium),
                ("Sort mail, packages, and recycling", 15, .low),
                ("Vacuum high-traffic floors and rugs", 20, .low)
            ]
        ),
        DomainListTemplate(
            keywords: ["finance", "bill", "tax", "budget", "money", "bank", "invoice", "admin"],
            items: [
                ("Review upcoming bills and autopay due dates", 15, .high),
                ("Reconcile recent transactions and receipts", 20, .medium),
                ("Cancel unused subscriptions or recurring charges", 15, .medium),
                ("Check monthly savings or budget target", 15, .low)
            ]
        ),
        DomainListTemplate(
            keywords: ["travel", "trip", "flight", "vacation", "pack", "hotel", "itinerary"],
            items: [
                ("Confirm flight check-in, boarding pass, and ID", 10, .high),
                ("Pack chargers, adapters, and travel toiletries", 20, .medium),
                ("Download offline maps and hotel confirmation", 10, .medium),
                ("Set travel notifications and home lock-up checklist", 10, .low)
            ]
        )
    ]

    static func deterministicListSuggestions(
        for context: NebliiListSuggestionContext,
        refreshSeed: Int,
        maxCount: Int
    ) -> [TodoSuggestedTask] {
        // Strict relevance gate: only suggest offline when the list itself clearly matches a domain.
        let listSignal = [
            context.listName ?? "",
            context.listDetails,
            context.listCategory ?? ""
        ]
        .joined(separator: " ")
        .trimmingCharacters(in: .whitespacesAndNewlines)
        .lowercased()

        let taskSignal = context.existingTaskTitles.prefix(6).joined(separator: " ").lowercased()
        let combinedSignal = listSignal.isEmpty ? taskSignal : "\(listSignal) \(taskSignal)"
        guard !combinedSignal.isEmpty else { return [] }

        guard let matchedTemplate = domainTemplates.first(where: { template in
            template.keywords.contains { combinedSignal.contains($0) }
        }) else {
            return []
        }

        let candidates: [TodoSuggestedTask] = matchedTemplate.items.compactMap { entry in
            let style = TaskBreakdownEngine.inferVisualStyle(forTitle: entry.title)
            let slug = entry.title.lowercased()
                .replacingOccurrences(of: "[^a-z0-9]+", with: "-", options: .regularExpression)
            return TodoSuggestedTask(
                id: "list-\(slug)",
                title: entry.title,
                emoji: style.emoji,
                durationMinutes: entry.duration,
                badgeColor: style.color,
                priority: entry.priority
            )
        }

        let filtered = filterSuggestedTasks(candidates, context: context, maxCount: candidates.count)
        guard !filtered.isEmpty else { return [] }
        let offset = refreshSeed % filtered.count
        let rotated = Array(filtered[offset...]) + Array(filtered[..<offset])
        return Array(rotated.prefix(maxCount))
    }
}
