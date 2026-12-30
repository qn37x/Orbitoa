import Foundation
import SwiftData

/// Main-actor SwiftData persistence and widget-sync helpers used by `AICompanionViewModel`.
@MainActor
enum AICompanionTaskPersistence {
    static func insertTask(
        from proposal: AICompanionProposedTask,
        calendar: Calendar,
        in context: ModelContext
    ) -> LiviiTask {
        let scheduledDay = proposal.suggestedStartTime.map { calendar.startOfDay(for: $0) }
        let task = LiviiTask(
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
        sharedDefaults: LiviiSharedDefaults,
        calendar: Calendar,
        syncDay: Date,
        successText: String,
        saveContext: (ModelContext) throws -> Void = { try $0.save() }
    ) -> Result<String, Error> {
        do {
            try saveContext(context)
            sharedDefaults.syncWidgetSnapshots(in: context, forDay: syncDay, calendar: calendar)
            return .success(successText)
        } catch {
            LiviiPersistenceLog.error("AI companion task save failed: \(error.localizedDescription)")
            context.rollback()
            return .failure(error)
        }
    }

    static func makeMultimodalUserLabel(
        trimmedText: String,
        imageCount: Int
    ) -> String {
        if !trimmedText.isEmpty { return trimmedText }
        return imageCount == 1 ? "Attached photo" : "Attached \(imageCount) photos"
    }

    static func makeProposedTasks(
        from plans: [LiviiProposedActionPlan]
    ) -> (title: String?, tasks: [AICompanionProposedTask]) {
        guard let firstPlan = plans.first else { return (nil, []) }
        let proposals = plans.flatMap { plan in
            plan.tasks.map { item in
                AICompanionProposedTask(
                    title: item.title,
                    emoji: item.emoji,
                    badgeColor: LiviiBadgeColorMapper.nearestBadgeColor(forHex: item.colorHex),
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

    static func makeAcceptedProposals(
        from createdTasks: [LiviiCreatedTaskResult]
    ) -> [AICompanionProposedTask] {
        let isoParser = ISO8601DateFormatter()
        return createdTasks.map { created in
            let parsedStart = created.scheduledStartISO.flatMap { isoParser.date(from: $0) }
            let section = TimeOfDaySection(rawValue: created.sectionRaw) ?? .anytime
            return AICompanionProposedTask(
                title: created.title,
                emoji: created.emoji,
                badgeColor: LiviiBadgeColorMapper.nearestBadgeColor(forHex: created.badgeColorHex),
                section: section,
                priority: .medium,
                durationMinutes: created.durationMinutes,
                suggestedStartTime: parsedStart,
                isAccepted: true
            )
        }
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
