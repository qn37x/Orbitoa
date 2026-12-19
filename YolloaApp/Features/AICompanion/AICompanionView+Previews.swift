import SwiftUI

/// Preview fixtures for all 6 AI Companion states.
#Preview("01 Idle Landing") {
    AICompanionView(viewModel: AICompanionMockData.makePreviewViewModel())
}

#Preview("02 Active Typing") {
    AICompanionView(
        viewModel: AICompanionMockData.makePreviewViewModel(
            draftText: "",
            isListeningVoice: false,
            mood: .welcoming
        )
    )
}

#Preview("03 Live Voice Recording") {
    AICompanionView(
        viewModel: AICompanionMockData.makePreviewViewModel(
            draftText: "I want to",
            isListeningVoice: true,
            mood: .listening
        )
    )
}

#Preview("04 Draft Review") {
    AICompanionView(
        viewModel: AICompanionMockData.makePreviewViewModel(
            draftText: "I want to",
            isListeningVoice: false,
            mood: .listening
        )
    )
}

#Preview("05 Chat History Drawer") {
    AICompanionView(
        viewModel: AICompanionMockData.makePreviewViewModel(),
        initiallyOpenDrawer: true
    )
}

#Preview("06 Active Conversation") {
    AICompanionView(
        viewModel: AICompanionMockData.makePreviewViewModel(
            messages: AICompanionMockData.sampleConversationMessages,
            mood: .idle
        )
    )
}
