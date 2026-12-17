import Foundation
import SwiftData

/// Main-actor SwiftData persistence and widget-sync helpers used by `AICompanionViewModel`.
@MainActor
enum AICompanionTaskPersistence {
    static func insertTask(
        from proposal: AICompanionProposedTask,
        calendar: Calendar,
        in context: ModelContext
    ) -> YolloaTask {
        let scheduledDay = proposal.suggestedStartTime.map { calendar.startOfDay(for: $0) }
        let task = YolloaTask(
            title: proposal.title,
            emoji: proposal.emoji,
            badgeColor: proposal.badgeColor,
            section: proposal.section,
            scheduledDate: scheduledDay,
            startTime: proposal.suggestedStartTime,
            durationMinutes: proposal.durationMinutes
        )
        context.insert(task)

        for (index, step) in proposal.subtasks.enumerated() {
            let cleanStep = step.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !cleanStep.isEmpty else { continue }
            let subtask = SubTask(title: cleanStep, isCompleted: false, sortOrder: index)
            context.insert(subtask)
            task.subtasks.append(subtask)
        }
        return task
    }

    static func incrementBrainDumperTrophy(by amount: Int, in context: ModelContext) {
        guard amount > 0 else { return }
        let trophies = (try? context.fetch(FetchDescriptor<TrophyRecord>())) ?? []
        if let trophy = trophies.first(where: { $0.kind == .brainDumper }) {
            trophy.incrementProgress(by: amount)
        } else {
            let trophy = TrophyRecord(kind: .brainDumper, progressCount: 0, isUnlocked: false)
            context.insert(trophy)
            trophy.incrementProgress(by: amount)
        }
    }

    static func persistAndSync(
        context: ModelContext,
        sharedDefaults: YolloaSharedDefaults,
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
        sharedDefaults: YolloaSharedDefaults,
        calendar: Calendar,
        forDay day: Date
    ) {
        let allTasks = (try? context.fetch(FetchDescriptor<YolloaTask>())) ?? []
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
        imageCount: Int,
        audioClips: [GemmaAudioClip]
    ) -> String {
        if !trimmedText.isEmpty { return trimmedText }
        let hasImages = imageCount > 0
        let hasAudio = !audioClips.isEmpty
        let audioSeconds = Int(audioClips.map(\.durationSeconds).reduce(0.0, +).rounded())
        let photoLabel = imageCount == 1 ? "Attached photo" : "Attached \(imageCount) photos"
        if hasImages && hasAudio {
            return "\(photoLabel) & voice note (\(audioSeconds)s)"
        }
        if hasAudio {
            return "Voice note (\(audioSeconds)s)"
        }
        return photoLabel
    }
}
