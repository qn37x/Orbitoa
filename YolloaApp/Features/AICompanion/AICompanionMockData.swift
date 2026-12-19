import Foundation
import SwiftData

/// Realistic preview fixtures covering all 6 AI Companion states.
public enum AICompanionMockData {
    public static var sampleConversationMessages: [AICompanionMessage] {
        [
            AICompanionMessage(
                role: .user,
                text: "Ask what’s on my mind, then help turn it into actionable tasks and choose "
                    + "one small next step. Ask one question at a time. Confirm before adding or changing tasks.",
                timestamp: Date().addingTimeInterval(-120)
            ),
            AICompanionMessage(
                role: .assistant,
                text: "What’s on your mind right now? Something you'd like to break down into tasks?",
                timestamp: Date().addingTimeInterval(-100)
            )
        ]
    }

    public static var sampleProposal: AICompanionProposedTask {
        AICompanionProposedTask(
            title: "Sketch mind map nodes",
            emoji: "🧠",
            badgeColor: .cream,
            section: .morning,
            durationMinutes: 25,
            suggestedStartTime: Date().addingTimeInterval(1800),
            subtasks: ["Write central topic", "Add 3 main branches", "Pick one small next step"]
        )
    }

    public static var sampleHistoryRecords: [AICompanionThreadRecord] {
        let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: Date()) ?? Date()
        return [
            AICompanionThreadRecord(
                title: "Mind Mapping Steps",
                updatedAt: yesterday,
                messages: sampleConversationMessages
            )
        ]
    }

    @MainActor
    public static func makePreviewViewModel(
        messages: [AICompanionMessage] = [],
        draftText: String = "",
        isListeningVoice: Bool = false,
        mood: YolloaOrbMood = .welcoming
    ) -> AICompanionViewModel {
        let viewModel = AICompanionViewModel()
        viewModel.messages = messages
        viewModel.draftText = draftText
        viewModel.isListeningVoice = isListeningVoice
        viewModel.orbMood = mood
        return viewModel
    }
}
