import SwiftUI

/// Left-aligned vertical stack of quick-start prompt capsules on the AI idle landing screen.
public struct AICompanionQuickPromptsStack: View {
    public let prompts: [AICompanionQuickPrompt]
    public let onSelectPrompt: (AICompanionQuickPrompt) -> Void

    public init(
        prompts: [AICompanionQuickPrompt],
        onSelectPrompt: @escaping (AICompanionQuickPrompt) -> Void
    ) {
        self.prompts = prompts
        self.onSelectPrompt = onSelectPrompt
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(prompts) { prompt in
                Button {
                    onSelectPrompt(prompt)
                } label: {
                    HStack(spacing: YolloaSpacing.xs) {
                        Text(prompt.emoji)
                            .font(.system(size: 16))
                            .accessibilityHidden(true)

                        Text(prompt.title)
                            .font(YolloaTypography.aiQuickPrompt)
                            .foregroundStyle(YolloaColor.aiQuickPromptInk)
                            .lineLimit(1)
                    }
                    .padding(.vertical, 12)
                    .padding(.horizontal, YolloaSpacing.md)
                    .frame(minHeight: 44)
                    .background(YolloaColor.aiSurfaceElevated, in: Capsule())
                    .overlay(
                        Capsule()
                            .strokeBorder(YolloaColor.aiSurfaceBorder, lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
                .accessibilityLabel(prompt.title)
                .accessibilityHint("Starts a conversation with this prompt")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, YolloaSpacing.md)
    }
}

#Preview("Quick Prompts Stack") {
    ZStack(alignment: .bottomLeading) {
        YolloaColor.aiCanvas.ignoresSafeArea()
        AICompanionQuickPromptsStack(
            prompts: AICompanionQuickPrompt.defaultPrompts,
            onSelectPrompt: { _ in }
        )
        .padding(.bottom, YolloaSpacing.lg)
    }
    .preferredColorScheme(.dark)
}
