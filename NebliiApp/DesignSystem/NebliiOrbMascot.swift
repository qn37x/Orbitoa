import SwiftUI

/// Expressive states for the Neblii AI celestial sun-and-planet emblem.
public enum NebliiOrbMood: String, CaseIterable, Sendable {
    case idle
    case happy
    case thinking
    case waving
}

/// Luminous warm-cream solar sphere paired with its terracotta Mars companion planet.
public struct NebliiOrbMascotView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @State private var isAnimating = false

    public let mood: NebliiOrbMood
    public let size: CGFloat

    public init(mood: NebliiOrbMood = .idle, size: CGFloat = 48) {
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
        let glowColor = colorScheme == .dark
            ? NebliiColor.cosmicLatte.opacity(mood == .happy ? 0.46 : 0.30)
            : NebliiColor.hex("#C9A978").opacity(mood == .happy ? 0.34 : 0.22)

        return Circle()
            .fill(
                RadialGradient(
                    colors: [
                        NebliiColor.hex("#FFFDF6"),
                        NebliiColor.cosmicLatte,
                        NebliiColor.hex("#F3E5CA"),
                        NebliiColor.hex("#E1CAA4")
                    ],
                    center: .topLeading,
                    startRadius: sunSize * 0.06,
                    endRadius: sunSize * 0.78
                )
            )
            .frame(width: sunSize, height: sunSize)
            .offset(x: -size * 0.05, y: size * 0.05)
            .shadow(color: glowColor, radius: size * 0.17, x: 0, y: 0)
    }

    private var planetSatellite: some View {
        let planetSize = max(7, size * 0.19)
        let orbitOffset = size * 0.33
        let tiltDegrees: Double = {
            switch mood {
            case .thinking: return isAnimating ? 24 : -12
            case .waving: return isAnimating ? 10 : -8
            case .happy: return isAnimating ? 5 : 0
            case .idle: return 0
            }
        }()

        return ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            NebliiColor.hex("#F09D6B"),
                            NebliiColor.hex("#C9613B"),
                            NebliiColor.hex("#7D2E1B"),
                            NebliiColor.hex("#3D140B")
                        ],
                        center: UnitPoint(x: 0.28, y: 0.68),
                        startRadius: planetSize * 0.08,
                        endRadius: planetSize * 0.82
                    )
                )

            // Subtle sunlit atmospheric rim facing the solar sphere.
            Circle()
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            NebliiColor.hex("#FCE0BD").opacity(0.68),
                            Color.clear,
                            Color.clear
                        ],
                        startPoint: .bottomLeading,
                        endPoint: .topTrailing
                    ),
                    lineWidth: max(0.75, planetSize * 0.08)
                )

            // Polar ice cap highlight at the top of the Mars companion.
            Ellipse()
                .fill(NebliiColor.hex("#F6EFE6").opacity(0.82))
                .frame(width: planetSize * 0.28, height: planetSize * 0.12)
                .offset(y: -planetSize * 0.40)
        }
        .frame(width: planetSize, height: planetSize)
        .clipShape(Circle())
        .shadow(
            color: NebliiColor.hex("#D97A4E").opacity(colorScheme == .dark ? 0.38 : 0.24),
            radius: size * 0.07
        )
        .offset(x: orbitOffset, y: -orbitOffset)
        .rotationEffect(.degrees(shouldAnimate ? tiltDegrees : 0))
    }
}
