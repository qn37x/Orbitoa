import SwiftUI

/// Thick OLED focus progress ring with warm cream arc, directional capsule tip, and inner emoji disc.
public struct FocusRingView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isTipPulsing = false

    public let progress: Double
    public let emoji: String
    public let badgeColor: OrbitoaBadgeColor
    public let isRunning: Bool
    public let size: CGFloat
    public let ringWidth: CGFloat

    public init(
        progress: Double,
        emoji: String,
        badgeColor: OrbitoaBadgeColor = .cream,
        isRunning: Bool = false,
        size: CGFloat = 276,
        ringWidth: CGFloat = 34
    ) {
        self.progress = progress
        self.emoji = emoji
        self.badgeColor = badgeColor
        self.isRunning = isRunning
        self.size = size
        self.ringWidth = ringWidth
    }

    /// Clamped progress value in `0...1` safely handling non-finite inputs.
    public var normalizedProgress: Double {
        guard progress.isFinite else {
            return 0.0
        }
        return min(max(progress, 0.0), 1.0)
    }

    public var body: some View {
        let ringDiameter = max(44, size - ringWidth)
        let ringRadius = ringDiameter / 2
        let innerSize = max(44, size - (ringWidth * 2) - 18)

        ZStack {
            Circle()
                .fill(OrbitoaColor.warmCream.opacity(0.08))
                .frame(width: size + 24, height: size + 24)
                .blur(radius: 18)
                .accessibilityHidden(true)

            Circle()
                .fill(badgeColor.fillColor.opacity(isRunning ? 0.96 : 0.72))
                .frame(width: innerSize, height: innerSize)
                .overlay(
                    Circle()
                        .strokeBorder(OrbitoaColor.divider.opacity(0.45), lineWidth: 1)
                )

            Text(emoji)
                .font(.system(size: innerSize * 0.44))
                .accessibilityHidden(true)

            Circle()
                .stroke(OrbitoaColor.hex("#262624"), lineWidth: ringWidth)
                .frame(width: ringDiameter, height: ringDiameter)

            progressArc(diameter: ringDiameter)

            tipCapsuleIndicator(radius: ringRadius)
        }
        .frame(width: size, height: size)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.35), value: normalizedProgress)
        .onAppear { updatePulseState() }
        .onChange(of: isRunning) { _, _ in updatePulseState() }
        .onChange(of: reduceMotion) { _, _ in updatePulseState() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Focus progress ring for \(emoji)")
        .accessibilityValue("\(Int((normalizedProgress * 100).rounded())) percent complete")
    }

    @ViewBuilder
    private func progressArc(diameter: CGFloat) -> some View {
        if normalizedProgress > 0.001 {
            Circle()
                .trim(from: 0, to: normalizedProgress)
                .stroke(
                    LinearGradient(
                        colors: [
                            OrbitoaColor.warmCream,
                            OrbitoaColor.hex("#E6D9B5")
                        ],
                        startPoint: .top,
                        endPoint: .bottomTrailing
                    ),
                    style: StrokeStyle(lineWidth: ringWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .frame(width: diameter, height: diameter)
                .shadow(color: OrbitoaColor.warmCream.opacity(0.28), radius: 10, x: 0, y: 0)
        }
    }

    private func tipCapsuleIndicator(radius: CGFloat) -> some View {
        let angle = -Double.pi / 2 + normalizedProgress * 2 * Double.pi
        let offsetX = cos(angle) * radius
        let offsetY = sin(angle) * radius
        let shouldPulse = isRunning && !reduceMotion && isTipPulsing

        return ZStack {
            Capsule()
                .fill(OrbitoaColor.warmCream)
                .frame(width: max(36, ringWidth * 1.4), height: max(22, ringWidth * 0.88))
                .shadow(color: OrbitoaColor.warmCream.opacity(0.35), radius: 8, x: 0, y: 0)

            Image(systemName: "arrow.right")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(OrbitoaColor.invertedInk)
        }
        .rotationEffect(.radians(angle + Double.pi / 2))
        .scaleEffect(shouldPulse ? 1.05 : 1.0)
        .offset(x: offsetX, y: offsetY)
        .accessibilityHidden(true)
    }

    private func updatePulseState() {
        if isRunning && !reduceMotion {
            withAnimation(.easeInOut(duration: 1.4).repeatForever(autoreverses: true)) {
                isTipPulsing = true
            }
        } else {
            isTipPulsing = false
        }
    }
}
