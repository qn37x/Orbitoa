import SwiftUI

/// Hero copy variants matched to the idle, live recording, and draft review states.
public enum AICompanionHeroCopy: Equatable, Sendable {
    case idle
    case recording
    case draftReview

    public var headline: String {
        switch self {
        case .idle:
            return "Brain dump it all. I’ll\nsort and structure it."
        case .recording:
            return "Drop your thoughts.\nI’ll turn them into a plan."
        case .draftReview:
            return "Empty your head\nhere. I’ll make the plan."
        }
    }

    public var orbMood: YolloaOrbMood {
        switch self {
        case .idle:
            return .welcoming
        case .recording, .draftReview:
            return .listening
        }
    }
}

/// Centered AI Companion orb mascot and Outfit display headline.
public struct AICompanionHeroView: View {
    public let copy: AICompanionHeroCopy
    public let isCompact: Bool

    public init(copy: AICompanionHeroCopy, isCompact: Bool = false) {
        self.copy = copy
        self.isCompact = isCompact
    }

    public var body: some View {
        VStack(spacing: YolloaSpacing.xl) {
            YolloaOrbMascotView(
                mood: copy.orbMood,
                size: isCompact ? 116 : 128
            )

            Text(copy.headline)
                .font(YolloaTypography.aiHeroHeadline)
                .foregroundStyle(Color.white)
                .multilineTextAlignment(.center)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, YolloaSpacing.lg)
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview("Idle Hero") {
    ZStack {
        YolloaColor.aiCanvas.ignoresSafeArea()
        AICompanionHeroView(copy: .idle)
    }
    .preferredColorScheme(.dark)
}

#Preview("Recording Hero") {
    ZStack {
        YolloaColor.aiCanvas.ignoresSafeArea()
        AICompanionHeroView(copy: .recording)
    }
    .preferredColorScheme(.dark)
}

#Preview("Draft Review Hero") {
    ZStack {
        YolloaColor.aiCanvas.ignoresSafeArea()
        AICompanionHeroView(copy: .draftReview, isCompact: true)
    }
    .preferredColorScheme(.dark)
}
