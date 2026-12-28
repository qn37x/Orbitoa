import SwiftUI

/// Expressive states for the Grok-Bot-inspired abstract Cosmic Latte squircle companion.
public enum LiviiOrbMood: String, CaseIterable, Sendable {
    case idle
    case happy
    case thinking
    case waving

    /// Asset catalog image name matching each companion expression.
    public var mascotAssetName: String {
        switch self {
        case .idle: return "LiviiMascot_idle"
        case .happy: return "LiviiMascot_completed"
        case .thinking: return "LiviiMascot_thinking"
        case .waving: return "LiviiMascot_speaking"
        }
    }
}

/// Minimalist Cosmic Latte abstract squircle AI companion with calm motion in Light and OLED Dark modes.
public struct LiviiOrbMascotView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @State private var isAnimating = false

    public let mood: LiviiOrbMood
    public let size: CGFloat

    public init(mood: LiviiOrbMood = .idle, size: CGFloat = 48) {
        self.mood = mood
        self.size = size
    }

    public var body: some View {
        Image(mood.mascotAssetName)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .scaleEffect(shouldAnimate && isAnimating ? activeScale : 1.0)
            .rotationEffect(.degrees(shouldAnimate && isAnimating ? activeTilt : 0))
            .shadow(
                color: primaryShadowColor,
                radius: colorScheme == .dark ? size * 0.14 : max(3, size * 0.08),
                x: 0,
                y: colorScheme == .dark ? 0 : max(2, size * 0.05)
            )
            .animation(
                reduceMotion ? nil : .spring(duration: 0.34, bounce: 0.18),
                value: mood
            )
            .onAppear { updateAnimation(active: shouldAnimate) }
            .onChange(of: reduceMotion) { _, isReduced in
                updateAnimation(active: !isReduced)
            }
            .accessibilityHidden(true)
    }

    private var shouldAnimate: Bool {
        !reduceMotion
    }

    private var activeScale: CGFloat {
        switch mood {
        case .happy: return 1.035
        case .thinking, .waving, .idle: return 1.02
        }
    }

    private var activeTilt: Double {
        switch mood {
        case .waving: return 3.0
        case .thinking: return -2.2
        case .happy, .idle: return 0
        }
    }

    private var primaryShadowColor: Color {
        if colorScheme == .dark {
            return LiviiColor.cosmicLatte.opacity(mood == .happy ? 0.28 : 0.18)
        }
        return Color.black.opacity(0.08)
    }

    private func updateAnimation(active: Bool) {
        guard active else {
            isAnimating = false
            return
        }
        let duration: Double = mood == .thinking ? 1.8 : 2.8
        withAnimation(.easeInOut(duration: duration).repeatForever(autoreverses: true)) {
            isAnimating = true
        }
    }
}

#Preview("Squircle Companion — Light") {
    HStack(spacing: LiviiSpacing.md) {
        ForEach(LiviiOrbMood.allCases, id: \.self) { mood in
            LiviiOrbMascotView(mood: mood, size: 64)
        }
    }
    .padding()
    .background(LiviiColor.canvas)
    .preferredColorScheme(.light)
}

#Preview("Squircle Companion — Dark") {
    HStack(spacing: LiviiSpacing.md) {
        ForEach(LiviiOrbMood.allCases, id: \.self) { mood in
            LiviiOrbMascotView(mood: mood, size: 64)
        }
    }
    .padding()
    .background(LiviiColor.canvas)
    .preferredColorScheme(.dark)
}
