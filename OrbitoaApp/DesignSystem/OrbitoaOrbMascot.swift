import SwiftUI

/// Expressive states for the Orbitoa AI celestial sun-and-planet emblem.
public enum OrbitoaOrbMood: String, CaseIterable, Sendable {
    case idle
    case happy
    case thinking
    case waving
}

/// Tactile Cosmic Latte sun sphere paired with its companion planet in pure OLED contrast.
public struct OrbitoaOrbMascotView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isAnimating = false

    public let mood: OrbitoaOrbMood
    public let size: CGFloat

    public init(mood: OrbitoaOrbMood = .idle, size: CGFloat = 48) {
        self.mood = mood
        self.size = size
    }

    public var body: some View {
        ZStack {
            sunSphere
            planetSatellite
        }
        .frame(width: size, height: size)
        .scaleEffect(shouldAnimate && isAnimating ? 1.03 : 1.0)
        .onAppear { updateAnimation(active: shouldAnimate) }
        .onChange(of: reduceMotion) { _, isReduced in
            updateAnimation(active: !isReduced)
        }
        .accessibilityHidden(true)
    }

    private var shouldAnimate: Bool {
        !reduceMotion
    }

    private func updateAnimation(active: Bool) {
        guard active else {
            isAnimating = false
            return
        }
        let duration: Double = mood == .thinking ? 1.4 : 2.8
        withAnimation(.easeInOut(duration: duration).repeatForever(autoreverses: true)) {
            isAnimating = true
        }
    }

    private var sunSphere: some View {
        let sunSize = size * 0.72
        return Circle()
            .fill(
                RadialGradient(
                    colors: [
                        OrbitoaColor.cosmicLatte,
                        OrbitoaColor.hex("#F6EED8"),
                        OrbitoaColor.hex("#E6D7B7")
                    ],
                    center: .topLeading,
                    startRadius: sunSize * 0.08,
                    endRadius: sunSize * 0.78
                )
            )
            .frame(width: sunSize, height: sunSize)
            .offset(x: -size * 0.04, y: size * 0.04)
            .shadow(
                color: OrbitoaColor.cosmicLatte.opacity(mood == .happy ? 0.42 : 0.26),
                radius: size * 0.16,
                x: 0,
                y: 0
            )
    }

    private var planetSatellite: some View {
        let planetSize = max(5, size * 0.145)
        let orbitOffset = size * 0.34
        let tiltDegrees: Double = {
            switch mood {
            case .thinking: return isAnimating ? 24 : -12
            case .waving: return isAnimating ? 10 : -8
            case .happy: return isAnimating ? 4 : 0
            case .idle: return 0
            }
        }()

        return Circle()
            .fill(
                RadialGradient(
                    colors: [
                        OrbitoaColor.cosmicLatte,
                        OrbitoaColor.hex("#E8D9BA")
                    ],
                    center: .topLeading,
                    startRadius: planetSize * 0.1,
                    endRadius: planetSize * 0.85
                )
            )
            .frame(width: planetSize, height: planetSize)
            .shadow(color: OrbitoaColor.cosmicLatte.opacity(0.32), radius: size * 0.06)
            .offset(x: orbitOffset, y: -orbitOffset)
            .rotationEffect(.degrees(shouldAnimate ? tiltDegrees : 0))
    }
}
