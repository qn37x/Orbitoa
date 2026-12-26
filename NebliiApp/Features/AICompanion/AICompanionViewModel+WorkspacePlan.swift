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
        NebliiHaptics.selection()
    }

    /// Atomically applies all selected operations in `messageID`'s workspace plan and records an Undo snapshot.
    @discardableResult
    func applyWorkspacePlan(in messageID: UUID, in context: ModelContext) -> Int {
        guard let messageIndex = messages.firstIndex(where: { $0.id == messageID }),
              var plan = messages[messageIndex].workspacePlan,
              !plan.isApplied else {
            return 0
        }
        let result = NebliiWorkspaceChangeApplier.apply(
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
        NebliiHaptics.success()
        return result.appliedCount
    }

    /// Reverts the most recently applied workspace change plan and restores pre-mutation SwiftData state.
    @discardableResult
    func undoLastWorkspacePlan(in context: ModelContext) -> Bool {
        guard let snapshot = lastWorkspaceUndoSnapshot else { return false }
        let restored = NebliiWorkspaceChangeApplier.undo(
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
        NebliiHaptics.lightImpact()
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
        response: NebliiInferenceResponse,
        referenceDate: Date = Date()
    ) {
        let userMessage = AICompanionMessage(role: .user, text: userTranscript, timestamp: referenceDate)
        messages.append(userMessage)
        persistAppendedMessage(userMessage)
        applyMultimodalResponse(response, referenceDate: referenceDate)
    }
}
