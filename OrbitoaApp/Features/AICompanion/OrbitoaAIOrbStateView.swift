import SwiftUI

/// Visual feedback states for the AI companion celestial sun-and-planet stage.
public enum OrbitoaAIOrbVisualState: Equatable, Sendable {
    case idle
    case listening
    case thinking
    case completed
    case downloading(progress: Double)
    case error
}

/// Animated Cosmic Latte celestial orb with space debris, acoustic waves, orbital swirl, and clarity pulse.
public struct OrbitoaAIOrbStateView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public let state: OrbitoaAIOrbVisualState
    public let size: CGFloat

    public init(state: OrbitoaAIOrbVisualState, size: CGFloat = 152) {
        self.state = state
        self.size = size
    }

    public var body: some View {
        ZStack {
            if reduceMotion {
                staticBackdrop
            } else {
                animatedBackdrop
            }

            Image("OrbitoaAIAsterisk")
                .resizable()
                .scaledToFit()
                .frame(width: size * 0.78, height: size * 0.78)
                .shadow(
                    color: OrbitoaColor.cosmicLatte.opacity(glowOpacity),
                    radius: size * 0.18,
                    x: 0,
                    y: 0
                )
        }
        .frame(width: size * 1.45, height: size * 1.45)
        .accessibilityHidden(true)
    }

    private var glowOpacity: Double {
        switch state {
        case .listening, .completed: return 0.36
        case .thinking: return 0.30
        case .idle: return 0.22
        case .downloading: return 0.18
        case .error: return 0.12
        }
    }

    private var animatedBackdrop: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { timeline in
            let elapsed = timeline.date.timeIntervalSinceReferenceDate
            Canvas { context, canvasSize in
                drawStateLayer(in: &context, canvasSize: canvasSize, time: elapsed)
            }
        }
    }

    private var staticBackdrop: some View {
        Canvas { context, canvasSize in
            drawStateLayer(in: &context, canvasSize: canvasSize, time: 0)
        }
    }

    private func drawStateLayer(in context: inout GraphicsContext, canvasSize: CGSize, time: Double) {
        let center = CGPoint(x: canvasSize.width / 2, y: canvasSize.height / 2)
        let baseRadius = min(canvasSize.width, canvasSize.height) * 0.38

        switch state {
        case .idle:
            drawSpaceDebris(in: &context, center: center, radius: baseRadius, time: time, opacityScale: 1.0)
        case .listening:
            drawAcousticRipples(in: &context, center: center, radius: baseRadius, time: time)
            drawSpaceDebris(in: &context, center: center, radius: baseRadius * 0.86, time: time * 1.5, opacityScale: 0.9)
        case .thinking:
            drawOrbitalSwirl(in: &context, center: center, radius: baseRadius, time: time)
        case .completed:
            drawClarityPulse(in: &context, center: center, radius: baseRadius, time: time)
        case .downloading(let progress):
            drawDownloadRing(in: &context, center: center, radius: baseRadius, progress: progress)
        case .error:
            drawSpaceDebris(in: &context, center: center, radius: baseRadius, time: 0, opacityScale: 0.35)
        }
    }

    private func drawSpaceDebris(
        in context: inout GraphicsContext,
        center: CGPoint,
        radius: CGFloat,
        time: Double,
        opacityScale: Double
    ) {
        let seeds: [(angle: Double, dist: Double, size: CGFloat, speed: Double, alpha: Double)] = [
            (0.4, 1.08, 3.6, 0.12, 0.34), (1.1, 1.24, 2.2, -0.09, 0.24),
            (1.9, 1.12, 3.0, 0.10, 0.28), (2.6, 1.28, 2.0, 0.08, 0.20),
            (3.3, 1.10, 4.0, -0.11, 0.32), (4.1, 1.22, 2.5, 0.13, 0.25),
            (4.9, 1.15, 2.8, -0.07, 0.30), (5.6, 1.26, 2.1, 0.10, 0.22)
        ]

        for item in seeds {
            let angle = item.angle + time * item.speed
            let drift = sin(time * 0.7 + item.angle) * 4.0
            let dist = radius * item.dist + drift
            let point = CGPoint(x: center.x + cos(angle) * dist, y: center.y + sin(angle) * dist)
            let rect = CGRect(x: point.x - item.size / 2, y: point.y - item.size / 2, width: item.size, height: item.size)
            context.fill(
                Path(ellipseIn: rect),
                with: .color(OrbitoaColor.cosmicLatte.opacity(item.alpha * opacityScale))
            )
        }
    }

    private func drawAcousticRipples(
        in context: inout GraphicsContext,
        center: CGPoint,
        radius: CGFloat,
        time: Double
    ) {
        for index in 0..<3 {
            let phase = (time * 0.45 + Double(index) * 0.33).truncatingRemainder(dividingBy: 1.0)
            let ringRadius = radius * (0.72 + phase * 0.56)
            let alpha = max(0, (1.0 - phase) * 0.28)
            let rect = CGRect(
                x: center.x - ringRadius,
                y: center.y - ringRadius,
                width: ringRadius * 2,
                height: ringRadius * 2
            )
            context.stroke(
                Path(ellipseIn: rect),
                with: .color(OrbitoaColor.cosmicLatte.opacity(alpha)),
                lineWidth: 1.6
            )
        }
    }

    private func drawOrbitalSwirl(
        in context: inout GraphicsContext,
        center: CGPoint,
        radius: CGFloat,
        time: Double
    ) {
        let particleCount = 16
        for index in 0..<particleCount {
            let base = (Double(index) / Double(particleCount)) * (.pi * 2)
            let speed = index.isMultiple(of: 2) ? 0.85 : 0.55
            let angle = base + time * speed
            let rx = radius * (index.isMultiple(of: 2) ? 1.18 : 0.96)
            let ry = rx * 0.46
            let rotatedX = cos(angle) * rx
            let rotatedY = sin(angle) * ry
            let tilt = -0.42
            let px = center.x + rotatedX * cos(tilt) - rotatedY * sin(tilt)
            let py = center.y + rotatedX * sin(tilt) + rotatedY * cos(tilt)
            let dotSize: CGFloat = index.isMultiple(of: 3) ? 3.4 : 2.1
            let rect = CGRect(x: px - dotSize / 2, y: py - dotSize / 2, width: dotSize, height: dotSize)
            context.fill(Path(ellipseIn: rect), with: .color(OrbitoaColor.cosmicLatte.opacity(0.45)))
        }
    }

    private func drawClarityPulse(
        in context: inout GraphicsContext,
        center: CGPoint,
        radius: CGFloat,
        time: Double
    ) {
        let ringRadius = radius * (1.06 + sin(time * 1.4) * 0.04)
        let rect = CGRect(
            x: center.x - ringRadius,
            y: center.y - ringRadius,
            width: ringRadius * 2,
            height: ringRadius * 2
        )
        context.stroke(
            Path(ellipseIn: rect),
            with: .color(OrbitoaColor.cosmicLatte.opacity(0.42)),
            lineWidth: 1.5
        )
    }

    private func drawDownloadRing(
        in context: inout GraphicsContext,
        center: CGPoint,
        radius: CGFloat,
        progress: Double
    ) {
        let clamped = min(1.0, max(0.0, progress))
        let ringRadius = radius * 1.12
        let trackRect = CGRect(
            x: center.x - ringRadius,
            y: center.y - ringRadius,
            width: ringRadius * 2,
            height: ringRadius * 2
        )
        context.stroke(
            Path(ellipseIn: trackRect),
            with: .color(OrbitoaColor.cosmicLatte.opacity(0.14)),
            lineWidth: 2.5
        )
        var arc = Path()
        arc.addArc(
            center: center,
            radius: ringRadius,
            startAngle: .degrees(-90),
            endAngle: .degrees(-90 + clamped * 360),
            clockwise: false
        )
        context.stroke(
            arc,
            with: .color(OrbitoaColor.cosmicLatte.opacity(0.85)),
            style: StrokeStyle(lineWidth: 2.5, lineCap: .round)
        )
    }
}
