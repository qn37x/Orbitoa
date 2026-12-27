import SwiftUI

/// Expressive states for the handcrafted clay Livii mascot.
public enum LiviiOrbMood: String, CaseIterable, Sendable {
    case idle
    case happy
    case thinking
    case waving

    /// Asset catalog image name matching each mascot mood.
    public var mascotAssetName: String {
        switch self {
        case .idle: return "LiviiMascot_idle"
        case .happy: return "LiviiMascot_completed"
        case .thinking: return "LiviiMascot_thinking"
        case .waving: return "LiviiMascot_speaking"
        }
    }
}

/// Handcrafted clay mascot rendered with Solar Calm depth in Light and Dark modes.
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
                radius: colorScheme == .dark ? size * 0.16 : max(4, size * 0.12),
                x: 0,
                y: colorScheme == .dark ? 0 : max(2, size * 0.08)
            )
            .shadow(
                color: secondaryShadowColor,
                radius: size * 0.08,
                x: 0,
                y: 0
            )
            .animation(
                reduceMotion ? nil : .spring(duration: 0.34, bounce: 0.2),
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
        case .happy: return 1.04
        case .thinking, .waving, .idle: return 1.025
        }
    }

    private var activeTilt: Double {
        switch mood {
        case .waving: return 4.0
        case .thinking: return -2.5
        case .happy, .idle: return 0
        }
    }

    private var primaryShadowColor: Color {
        if colorScheme == .dark {
            return LiviiColor.hex("#F9EBCF").opacity(mood == .happy ? 0.34 : 0.22)
        }
        return LiviiColor.hex("#111111").opacity(0.12)
    }

    private var secondaryShadowColor: Color {
        if colorScheme == .dark {
            return LiviiColor.hex("#E68B5C").opacity(0.24)
        }
        return .clear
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

#Preview("Clay Mascot — Light") {
    HStack(spacing: LiviiSpacing.md) {
        ForEach(LiviiOrbMood.allCases, id: \.self) { mood in
            LiviiOrbMascotView(mood: mood, size: 64)
        }
    }
    .padding()
    .background(LiviiColor.canvas)
    .preferredColorScheme(.light)
}

#Preview("Clay Mascot — Dark") {
    HStack(spacing: LiviiSpacing.md) {
        ForEach(LiviiOrbMood.allCases, id: \.self) { mood in
            LiviiOrbMascotView(mood: mood, size: 64)
        }
    }
    .padding()
    .background(LiviiColor.canvas)
    .preferredColorScheme(.dark)
}
