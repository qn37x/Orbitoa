import Foundation
import SwiftData

/// Main-actor SwiftData persistence and widget-sync helpers used by `AICompanionViewModel`.
@MainActor
enum AICompanionTaskPersistence {
    static func insertTask(
        from proposal: AICompanionProposedTask,
        calendar: Calendar,
        in context: ModelContext
    ) -> NebliiTask {
        let scheduledDay = proposal.suggestedStartTime.map { calendar.startOfDay(for: $0) }
        let task = NebliiTask(
            title: proposal.title,
            emoji: proposal.emoji,
            badgeColor: proposal.badgeColor,
            section: proposal.section,
            priority: proposal.priority,
            scheduledDate: scheduledDay,
            startTime: proposal.suggestedStartTime,
            durationMinutes: proposal.durationMinutes,
            categoryName: proposal.categoryName
        )
        context.insert(task)

        for (index, step) in proposal.subtasks.enumerated() {
            let cleanStep = step.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !cleanStep.isEmpty else { continue }
            let subtask = SubTask(title: cleanStep, isCompleted: false, sortOrder: index, parentTask: task)
            context.insert(subtask)
            task.subtasks.append(subtask)
        }
        return task
    }

    static func persistAndSync(
        context: ModelContext,
        sharedDefaults: NebliiSharedDefaults,
        calendar: Calendar,
        syncDay: Date,
        successText: String
    ) -> String {
        do {
            try context.save()
            syncWidgetSnapshots(in: context, sharedDefaults: sharedDefaults, calendar: calendar, forDay: syncDay)
            return successText
        } catch {
            return error.localizedDescription
        }
    }

    private static func syncWidgetSnapshots(
        in context: ModelContext,
        sharedDefaults: NebliiSharedDefaults,
        calendar: Calendar,
        forDay day: Date
    ) {
        let allTasks = (try? context.fetch(FetchDescriptor<NebliiTask>())) ?? []
        let filtered = TodayReshuffleEngine.filterTasks(
            allTasks,
            forDay: day,
            includeAnytime: true,
            calendar: calendar
        )
        let sorted = TodayReshuffleEngine.sortTasks(filtered, by: .chronological)
        sharedDefaults.saveWidgetTasks(sorted.map { WidgetTaskSnapshot(task: $0) })
    }

    static func makeMultimodalUserLabel(
        trimmedText: String,
        imageCount: Int
    ) -> String {
        if !trimmedText.isEmpty { return trimmedText }
        return imageCount == 1 ? "Attached photo" : "Attached \(imageCount) photos"
    }

    static func makeProposedTasks(
        from plans: [NebliiProposedActionPlan]
    ) -> (title: String?, tasks: [AICompanionProposedTask]) {
        guard let firstPlan = plans.first else { return (nil, []) }
        let proposals = plans.flatMap { plan in
            plan.tasks.map { item in
                AICompanionProposedTask(
                    title: item.title,
                    emoji: item.emoji,
                    badgeColor: NebliiBadgeColorMapper.nearestBadgeColor(forHex: item.colorHex),
                    section: .anytime,
                    priority: item.resolvedPriority,
                    categoryName: compactCategoryLabel(from: plan.planTitle),
                    durationMinutes: item.durationMinutes,
                    suggestedStartTime: nil,
                    subtasks: item.subtasks
                )
            }
        }
        return (firstPlan.planTitle, proposals)
    }

    static func compactCategoryLabel(from planTitle: String, maxLength: Int = 28) -> String? {
        let trimmed = planTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let base = trimmed.split(separator: ":", maxSplits: 1).first.map(String.init) ?? trimmed
        let clean = base.trimmingCharacters(in: .whitespacesAndNewlines)
        guard clean.count > maxLength else { return clean }
        return String(clean.prefix(maxLength - 1)).trimmingCharacters(in: .whitespacesAndNewlines) + "…"
    }
}
