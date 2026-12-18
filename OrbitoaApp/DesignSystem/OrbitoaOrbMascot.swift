import SwiftUI

/// Expressive states for the Orbitoa AI orb mascot.
public enum OrbitoaOrbMood: String, CaseIterable, Sendable {
    case idle
    case happy
    case thinking
    case waving
}

/// Glowing radial Cosmic Latte orb mascot with mood-aware `#111111` ink expression.
public struct OrbitoaOrbMascotView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isBreathing = false

    public let mood: OrbitoaOrbMood
    public let size: CGFloat

    public init(mood: OrbitoaOrbMood = .idle, size: CGFloat = 48) {
        self.mood = mood
        self.size = size
    }

    public var body: some View {
        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            OrbitoaColor.cosmicLatte,
                            OrbitoaColor.hex("#F3E8CE"),
                            OrbitoaColor.hex("#E4D5B3")
                        ],
                        center: .topLeading,
                        startRadius: size * 0.08,
                        endRadius: size * 0.72
                    )
                )
                .shadow(
                    color: OrbitoaColor.cosmicLatte.opacity(0.28),
                    radius: size * 0.16,
                    x: 0,
                    y: size * 0.06
                )

            faceOverlay
        }
        .frame(width: size, height: size)
        .scaleEffect(shouldAnimateBreathing && isBreathing ? 1.04 : 1.0)
        .onAppear {
            guard shouldAnimateBreathing else { return }
            withAnimation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true)) {
                isBreathing = true
            }
        }
        .onChange(of: reduceMotion) { _, isReduced in
            if isReduced {
                isBreathing = false
            } else {
                withAnimation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true)) {
                    isBreathing = true
                }
            }
        }
        .accessibilityHidden(true)
    }

    private var shouldAnimateBreathing: Bool {
        !reduceMotion
    }

    @ViewBuilder
    private var faceOverlay: some View {
        let eyeSize = max(2.5, size * 0.095)
        let eyeSpacing = size * 0.22
        let ink = OrbitoaColor.cosmicLatteInk

        VStack(spacing: size * 0.07) {
            HStack(spacing: eyeSpacing) {
                eyeView(isLeft: true, size: eyeSize, ink: ink)
                eyeView(isLeft: false, size: eyeSize, ink: ink)
            }
            .offset(x: mood == .thinking ? size * 0.05 : 0, y: mood == .thinking ? -size * 0.03 : 0)

            mouthView(ink: ink)
        }
        .offset(y: size * 0.03)
    }

    @ViewBuilder
    private func eyeView(isLeft: Bool, size eyeSize: CGFloat, ink: Color) -> some View {
        switch mood {
        case .happy:
            Capsule()
                .fill(ink)
                .frame(width: eyeSize * 1.3, height: eyeSize * 0.55)
        case .waving where !isLeft:
            Capsule()
                .fill(ink)
                .frame(width: eyeSize * 1.25, height: eyeSize * 0.5)
        case .idle, .thinking, .waving:
            Circle()
                .fill(ink)
                .frame(width: eyeSize, height: eyeSize)
        }
    }

    @ViewBuilder
    private func mouthView(ink: Color) -> some View {
        let width = size * 0.24
        let height = size * 0.11

        switch mood {
        case .thinking:
            Capsule()
                .fill(ink)
                .frame(width: width * 0.7, height: max(2, size * 0.045))
        case .idle, .happy, .waving:
            OrbSmileShape()
                .stroke(ink, style: StrokeStyle(lineWidth: max(1.8, size * 0.055), lineCap: .round))
                .frame(width: width, height: height)
        }
    }
}

private struct OrbSmileShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX, y: rect.minY),
            control: CGPoint(x: rect.midX, y: rect.maxY)
        )
        return path
    }
}
