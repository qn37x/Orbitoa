import Foundation
import SwiftData

public extension AICompanionViewModel {
    /// Toggles selection of a single operation inside a proposed workspace change plan.
    func toggleWorkspaceChange(messageID: UUID, operationID: UUID) {
        guard let messageIndex = messages.firstIndex(where: { $0.id == messageID }),
              var plan = messages[messageIndex].workspacePlan,
              !plan.isApplied,
              let opIndex = plan.operations.firstIndex(where: { $0.id == operationID }) else {
            return
        }
        plan.operations[opIndex].isSelected.toggle()
        messages[messageIndex].workspacePlan = plan
        persistUpdatedMessage(messages[messageIndex])
        LiviiHaptics.selection()
    }

    /// Atomically applies all selected operations in `messageID`'s workspace plan and records an Undo snapshot.
    @discardableResult
    func applyWorkspacePlan(in messageID: UUID, in context: ModelContext) -> Int {
        guard let messageIndex = messages.firstIndex(where: { $0.id == messageID }),
              var plan = messages[messageIndex].workspacePlan,
              !plan.isApplied else {
            return 0
        }
        let result = LiviiWorkspaceChangeApplier.apply(
            plan, in: context, sharedDefaults: sharedDefaults, calendar: calendar
        )
        guard result.appliedCount > 0 else {
            statusMessage = result.statusText
            return 0
        }
        plan.isApplied = true
        messages[messageIndex].workspacePlan = plan
        persistUpdatedMessage(messages[messageIndex])
        lastWorkspaceUndoSnapshot = result.undoSnapshot
        lastWorkspaceUndoMessageID = messageID
        statusMessage = result.statusText
        orbMood = .happy
        LiviiHaptics.success()
        recordSuccessfulActionPlanIfNeeded()
        return result.appliedCount
    }

    /// Reverts the most recently applied workspace change plan and restores pre-mutation SwiftData state.
    @discardableResult
    func undoLastWorkspacePlan(in context: ModelContext) -> Bool {
        guard let snapshot = lastWorkspaceUndoSnapshot else { return false }
        let restored = LiviiWorkspaceChangeApplier.undo(
            snapshot, in: context, sharedDefaults: sharedDefaults, calendar: calendar
        )
        if let messageID = lastWorkspaceUndoMessageID,
           let messageIndex = messages.firstIndex(where: { $0.id == messageID }),
           var plan = messages[messageIndex].workspacePlan {
            plan.isApplied = false
            messages[messageIndex].workspacePlan = plan
            persistUpdatedMessage(messages[messageIndex])
        }
        lastWorkspaceUndoSnapshot = nil
        lastWorkspaceUndoMessageID = nil
        statusMessage = restored ? "Changes undone" : "Couldn't undo changes"
        LiviiHaptics.lightImpact()
        return restored
    }

    /// Discards an unapplied workspace change plan card from the transcript.
    func dismissWorkspacePlan(in messageID: UUID) {
        guard let index = messages.firstIndex(where: { $0.id == messageID }) else { return }
        messages[index].workspacePlan = nil
        persistUpdatedMessage(messages[index])
        statusMessage = "Changes dismissed"
    }

    /// Appends a voice-originated turn (user prompt + assistant reply + optional change plan) into chat history.
    func appendQuickVoiceExchange(
        userTranscript: String,
        response: LiviiInferenceResponse,
        referenceDate: Date = Date()
    ) {
        let userMessage = AICompanionMessage(role: .user, text: userTranscript, timestamp: referenceDate)
        messages.append(userMessage)
        persistAppendedMessage(userMessage)
        applyMultimodalResponse(response, referenceDate: referenceDate)
    }

    /// Re-packs incomplete scheduled tasks from `anchor` forward and persists updates.
    @discardableResult
    func applyReshuffle(
        tasks: [LiviiTask],
        anchor: Date = Date(),
        in context: ModelContext
    ) -> Int {
        let slots = TodayReshuffleEngine.computeReshuffleSlots(
            for: tasks,
            startingAt: anchor,
            bufferMinutes: AICompanionPlannerEngine.defaultBufferMinutes,
            dayEndHour: AICompanionPlannerEngine.defaultDayEndHour,
            calendar: calendar
        )
        let taskByID = Dictionary(
            tasks.map { ($0.id, $0) },
            uniquingKeysWith: { first, _ in first }
        )

        var updatedCount = 0
        for slot in slots {
            guard let task = taskByID[slot.taskID] else { continue }
            let dayStart = calendar.startOfDay(for: slot.newStartTime)
            task.reschedule(to: dayStart, startTime: slot.newStartTime, section: slot.newSection)
            updatedCount += 1
        }

        guard updatedCount > 0 else {
            statusMessage = "Everything on your timeline is already settled"
            return 0
        }

        let noun = updatedCount == 1 ? "task" : "tasks"
        let result = AICompanionTaskPersistence.persistAndSync(
            context: context,
            sharedDefaults: sharedDefaults,
            calendar: calendar,
            syncDay: anchor,
            successText: "Reshuffled \(updatedCount) \(noun) gently",
            saveContext: persistContext
        )
        switch result {
        case .success(let message):
            voiceErrorMessage = nil
            statusMessage = message
            orbMood = .happy
            LiviiHaptics.success()
            recordSuccessfulActionPlanIfNeeded()
            return updatedCount
        case .failure(let error):
            statusMessage = nil
            voiceErrorMessage = "Couldn’t save reshuffled schedule: \(error.localizedDescription)"
            LiviiHaptics.error()
            return 0
        }
    }

    /// Applies reshuffle for a specific chat action card and marks the action applied.
    @discardableResult
    func applyReshuffleAction(
        messageID: UUID,
        tasks: [LiviiTask],
        anchor: Date = Date(),
        in context: ModelContext
    ) -> Int {
        let updatedCount = applyReshuffle(tasks: tasks, anchor: anchor, in: context)
        guard updatedCount > 0 else { return 0 }
        if let index = messages.firstIndex(where: { $0.id == messageID }),
           case .reshuffleDay(let slots, _) = messages[index].suggestedAction {
            messages[index].suggestedAction = .reshuffleDay(slots: slots, isApplied: true)
            persistUpdatedMessage(messages[index])
        }
        return updatedCount
    }

}
