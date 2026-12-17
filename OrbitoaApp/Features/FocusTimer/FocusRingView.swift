import SwiftUI

/// Signature thick periwinkle focus ring with a glowing sparkle star riding the arc tip and inner emoji disc.
public struct FocusRingView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isSparklePulsing = false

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
        size: CGFloat = 264,
        ringWidth: CGFloat = 26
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
                .fill(badgeColor.fillColor)
                .frame(width: innerSize, height: innerSize)
                .overlay(
                    Circle()
                        .strokeBorder(OrbitoaColor.divider.opacity(0.45), lineWidth: 1)
                )

            Text(emoji)
                .font(.system(size: innerSize * 0.42))
                .accessibilityHidden(true)

            Circle()
                .stroke(OrbitoaColor.lavenderSurface, lineWidth: ringWidth)
                .frame(width: ringDiameter, height: ringDiameter)

            progressArc(diameter: ringDiameter)

            sparkleTipIndicator(radius: ringRadius)
        }
        .frame(width: size, height: size)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.35), value: normalizedProgress)
        .onAppear {
            updatePulseState()
        }
        .onChange(of: isRunning) { _, _ in
            updatePulseState()
        }
        .onChange(of: reduceMotion) { _, _ in
            updatePulseState()
        }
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
                            OrbitoaColor.periwinkleAccent,
                            OrbitoaColor.hex("#A190FF")
                        ],
                        startPoint: .top,
                        endPoint: .bottomTrailing
                    ),
                    style: StrokeStyle(lineWidth: ringWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .frame(width: diameter, height: diameter)
        } else {
            Circle()
                .fill(OrbitoaColor.periwinkleAccent)
                .frame(width: ringWidth, height: ringWidth)
                .offset(y: -diameter / 2)
        }
    }

    private func sparkleTipIndicator(radius: CGFloat) -> some View {
        let angle = -Double.pi / 2 + normalizedProgress * 2 * Double.pi
        let offsetX = cos(angle) * radius
        let offsetY = sin(angle) * radius
        let sparkleSize = max(14, ringWidth * 0.68)
        let shouldPulse = isRunning && !reduceMotion && isSparklePulsing

        return ZStack {
            Circle()
                .fill(OrbitoaColor.periwinkleAccent.opacity(0.35))
                .frame(width: sparkleSize * 1.45, height: sparkleSize * 1.45)
                .blur(radius: 3)

            FocusSparkleStarShape()
                .fill(Color.white)
                .frame(width: sparkleSize, height: sparkleSize)
                .shadow(color: Color.white.opacity(0.95), radius: 4)
        }
        .scaleEffect(shouldPulse ? 1.15 : 1.0)
        .offset(x: offsetX, y: offsetY)
        .accessibilityHidden(true)
    }

    private func updatePulseState() {
        if isRunning && !reduceMotion {
            withAnimation(.easeInOut(duration: 1.4).repeatForever(autoreverses: true)) {
                isSparklePulsing = true
            }
        } else {
            isSparklePulsing = false
        }
    }
}

private struct FocusSparkleStarShape: Shape {
    func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let halfWidth = rect.width / 2
        let halfHeight = rect.height / 2
        let pinchX = halfWidth * 0.28
        let pinchY = halfHeight * 0.28

        var path = Path()
        path.move(to: CGPoint(x: center.x, y: rect.minY))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX, y: center.y),
            control: CGPoint(x: center.x + pinchX, y: center.y - pinchY)
        )
        path.addQuadCurve(
            to: CGPoint(x: center.x, y: rect.maxY),
            control: CGPoint(x: center.x + pinchX, y: center.y + pinchY)
        )
        path.addQuadCurve(
            to: CGPoint(x: rect.minX, y: center.y),
            control: CGPoint(x: center.x - pinchX, y: center.y + pinchY)
        )
        path.addQuadCurve(
            to: CGPoint(x: center.x, y: rect.minY),
            control: CGPoint(x: center.x - pinchX, y: center.y - pinchY)
        )
        path.closeSubpath()
        return path
    }
}
