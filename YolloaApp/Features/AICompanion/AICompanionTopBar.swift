import SwiftUI

/// Minimal top navigation bar for the AI Companion with the Cosmic Latte menu trigger.
public struct AICompanionTopBar: View {
    public let onTapMenu: () -> Void

    public init(onTapMenu: @escaping () -> Void) {
        self.onTapMenu = onTapMenu
    }

    public var body: some View {
        HStack {
            Button(action: onTapMenu) {
                staggeredMenuIcon
                    .frame(width: 44, height: 44)
                    .background(YolloaColor.cosmicLatte, in: Circle())
                    .overlay(
                        Circle()
                            .strokeBorder(YolloaColor.cosmicLatteBorder, lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Chat history")
            .accessibilityHint("Opens previous AI Companion conversations")

            Spacer(minLength: 0)
        }
        .padding(.horizontal, YolloaSpacing.md)
        .padding(.top, YolloaSpacing.xs)
    }

    private var staggeredMenuIcon: some View {
        VStack(alignment: .leading, spacing: 5) {
            Capsule()
                .fill(YolloaColor.cosmicLatteInk)
                .frame(width: 16, height: 2)

            Capsule()
                .fill(YolloaColor.cosmicLatteInk)
                .frame(width: 10, height: 2)
        }
        .accessibilityHidden(true)
    }
}

#Preview("Top Bar") {
    ZStack(alignment: .top) {
        YolloaColor.aiCanvas.ignoresSafeArea()
        AICompanionTopBar(onTapMenu: {})
    }
    .preferredColorScheme(.dark)
}
