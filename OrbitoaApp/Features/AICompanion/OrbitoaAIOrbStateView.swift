import SwiftUI

/// Visual feedback states for the AI companion celestial sun-and-planet stage.
public enum OrbitoaAIOrbVisualState: Equatable, Sendable {
    case idle
    case listening
    case listeningEmpathy
    case thinking
    case speaking
    case completed
    case downloading(progress: Double)
    case error

    static func resolve(
        hasError: Bool,
        isListening: Bool,
        isListeningEmpathy: Bool = false,
        isThinking: Bool,
        isSpeaking: Bool = false,
        downloadState: ModelDownloadState,
        hasStatus: Bool
    ) -> Self {
        if hasError { return .error }
        if isListeningEmpathy { return .listeningEmpathy }
        if isListening { return .listening }
        if isThinking { return .thinking }
        if isSpeaking { return .speaking }
        if case .downloading(let progress, _, _) = downloadState {
            return .downloading(progress: progress)
        }
        return hasStatus ? .completed : .idle
    }
}

private struct DebrisSeed {
    let angle: Double
    let dist: Double
    let size: CGFloat
    let speed: Double
    let alpha: Double
}

/// Animated Cosmic Latte celestial orb with space debris, acoustic waves, empathy halo, and speaking cadence.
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
        case .listeningEmpathy: return 0.44
        case .speaking: return 0.40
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
            drawAcousticRipples(in: &context, center: center, radius: baseRadius, time: time, cadence: 0.45)
            drawSpaceDebris(in: &context, center: center, radius: baseRadius * 0.86, time: time * 1.5, opacityScale: 0.9)
        case .listeningEmpathy:
            drawEmpathyHalo(in: &context, center: center, radius: baseRadius, time: time)
            drawAcousticRipples(in: &context, center: center, radius: baseRadius * 0.96, time: time, cadence: 0.28)
        case .thinking:
            drawOrbitalSwirl(in: &context, center: center, radius: baseRadius, time: time)
        case .speaking:
            drawSpeakingCadence(in: &context, center: center, radius: baseRadius, time: time)
            drawSpaceDebris(in: &context, center: center, radius: baseRadius * 0.92, time: time * 0.9, opacityScale: 0.85)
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
        let seeds: [DebrisSeed] = [
            DebrisSeed(angle: 0.4, dist: 1.08, size: 3.6, speed: 0.12, alpha: 0.34),
            DebrisSeed(angle: 1.1, dist: 1.24, size: 2.2, speed: -0.09, alpha: 0.24),
            DebrisSeed(angle: 1.9, dist: 1.12, size: 3.0, speed: 0.10, alpha: 0.28),
            DebrisSeed(angle: 2.6, dist: 1.28, size: 2.0, speed: 0.08, alpha: 0.20),
            DebrisSeed(angle: 3.3, dist: 1.10, size: 4.0, speed: -0.11, alpha: 0.32),
            DebrisSeed(angle: 4.1, dist: 1.22, size: 2.5, speed: 0.13, alpha: 0.25),
            DebrisSeed(angle: 4.9, dist: 1.15, size: 2.8, speed: -0.07, alpha: 0.30),
            DebrisSeed(angle: 5.6, dist: 1.26, size: 2.1, speed: 0.10, alpha: 0.22)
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
        time: Double,
        cadence: Double
    ) {
        for index in 0..<3 {
            let phase = (time * cadence + Double(index) * 0.33).truncatingRemainder(dividingBy: 1.0)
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

    private func drawEmpathyHalo(
        in context: inout GraphicsContext,
        center: CGPoint,
        radius: CGFloat,
        time: Double
    ) {
        let breath = 0.5 + 0.5 * sin(time * 1.15)
        let haloRadius = radius * (0.94 + breath * 0.16)
        let haloRect = CGRect(
            x: center.x - haloRadius,
            y: center.y - haloRadius,
            width: haloRadius * 2,
            height: haloRadius * 2
        )
        context.fill(
            Path(ellipseIn: haloRect),
            with: .color(OrbitoaColor.cosmicLatte.opacity(0.08 + breath * 0.08))
        )
        context.stroke(
            Path(ellipseIn: haloRect),
            with: .color(OrbitoaColor.cosmicLatte.opacity(0.32 + breath * 0.18)),
            lineWidth: 2.0
        )
    }

    private func drawSpeakingCadence(
        in context: inout GraphicsContext,
        center: CGPoint,
        radius: CGFloat,
        time: Double
    ) {
        for index in 0..<2 {
            let wave = sin(time * 2.6 + Double(index) * .pi * 0.65)
            let ringRadius = radius * (0.92 + CGFloat(index) * 0.16 + wave * 0.05)
            let alpha = 0.36 - Double(index) * 0.12 + max(0, wave) * 0.10
            let rect = CGRect(
                x: center.x - ringRadius,
                y: center.y - ringRadius,
                width: ringRadius * 2,
                height: ringRadius * 2
            )
            context.stroke(
                Path(ellipseIn: rect),
                with: .color(OrbitoaColor.cosmicLatte.opacity(alpha)),
                lineWidth: index == 0 ? 2.2 : 1.4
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

#Preview("Orbitoa AI Orb States") {
    HStack(spacing: OrbitoaSpacing.lg) {
        OrbitoaAIOrbStateView(state: .listeningEmpathy, size: 112)
        OrbitoaAIOrbStateView(state: .speaking, size: 112)
    }
    .padding()
    .background(OrbitoaColor.oledSurface)
    .preferredColorScheme(.dark)
}
