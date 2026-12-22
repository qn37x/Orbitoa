import SwiftUI

/// Visual feedback states for the AI companion celestial sun-and-planet stage.
public enum NebliiAIOrbVisualState: Equatable, Sendable {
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
    let isWarmAccent: Bool
}

/// Animated celestial orb with solar-cream and terracotta-Mars accents adapted for Light and Dark modes.
public struct NebliiAIOrbStateView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    public let state: NebliiAIOrbVisualState
    public let size: CGFloat

    public init(state: NebliiAIOrbVisualState, size: CGFloat = 152) {
        self.state = state
        self.size = size
    }

    public var body: some View {
        ZStack {
            orbLayer(isForeground: false)

            Image("NebliiAIAsterisk")
                .resizable()
                .scaledToFit()
                .frame(width: size * 0.78, height: size * 0.78)
                .shadow(
                    color: orbGlowColor,
                    radius: size * 0.18,
                    x: 0,
                    y: 0
                )
                .shadow(
                    color: marsRimGlowColor,
                    radius: size * 0.08,
                    x: size * 0.06,
                    y: -size * 0.06
                )

            if state == .thinking {
                orbLayer(isForeground: true)
            }
        }
        .frame(width: size * 1.72, height: size * 1.72)
        .accessibilityHidden(true)
    }

    private var isDarkMode: Bool {
        colorScheme == .dark
    }

    private var particleBaseColor: Color {
        isDarkMode ? NebliiColor.cosmicLatte : NebliiColor.hex("#2C2820")
    }

    private var marsAccentColor: Color {
        isDarkMode ? NebliiColor.hex("#E68B5C") : NebliiColor.hex("#B8502D")
    }

    private var orbGlowColor: Color {
        if isDarkMode {
            return NebliiColor.hex("#F9EBCF").opacity(glowOpacity)
        }
        return NebliiColor.hex("#C5A470").opacity(glowOpacity * 0.72)
    }

    private var marsRimGlowColor: Color {
        let opacity = isDarkMode ? glowOpacity * 0.45 : glowOpacity * 0.28
        return marsAccentColor.opacity(opacity)
    }

    private var glowOpacity: Double {
        switch state {
        case .listeningEmpathy: return 0.50
        case .speaking: return 0.46
        case .listening, .completed: return 0.42
        case .thinking: return 0.36
        case .idle: return 0.28
        case .downloading: return 0.24
        case .error: return 0.18
        }
    }

    private func particleColor(alpha: Double, warmAccent: Bool = false) -> Color {
        let boost = isDarkMode ? 1.0 : 1.18
        let base = warmAccent ? marsAccentColor : particleBaseColor
        return base.opacity(min(1.0, max(0.0, alpha * boost)))
    }

    @ViewBuilder
    private func orbLayer(isForeground: Bool) -> some View {
        if reduceMotion {
            Canvas { context, canvasSize in
                drawStateLayer(in: &context, canvasSize: canvasSize, time: 0, isForeground: isForeground)
            }
        } else {
            TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { timeline in
                let elapsed = timeline.date.timeIntervalSinceReferenceDate
                Canvas { context, canvasSize in
                    drawStateLayer(in: &context, canvasSize: canvasSize, time: elapsed, isForeground: isForeground)
                }
            }
        }
    }
}

private extension NebliiAIOrbStateView {
    func drawStateLayer(
        in context: inout GraphicsContext,
        canvasSize: CGSize,
        time: Double,
        isForeground: Bool
    ) {
        let center = CGPoint(x: canvasSize.width / 2, y: canvasSize.height / 2)
        let baseRadius = min(canvasSize.width, canvasSize.height) * 0.31

        if isForeground {
            if state == .thinking {
                drawOrbitalSwirl(in: &context, center: center, radius: baseRadius, time: time, frontHalfOnly: true)
            }
            return
        }

        switch state {
        case .idle:
            drawSpaceDebris(in: &context, center: center, radius: baseRadius, time: time, opacityScale: 1.0)
        case .listening:
            drawAcousticRipples(in: &context, center: center, radius: baseRadius, time: time, cadence: 0.48)
            drawSpaceDebris(in: &context, center: center, radius: baseRadius * 1.04, time: time * 1.5, opacityScale: 0.95)
        case .listeningEmpathy:
            drawEmpathyHalo(in: &context, center: center, radius: baseRadius, time: time)
            drawAcousticRipples(in: &context, center: center, radius: baseRadius * 1.02, time: time, cadence: 0.32)
        case .thinking:
            drawOrbitalSwirl(in: &context, center: center, radius: baseRadius, time: time, frontHalfOnly: false)
        case .speaking:
            drawSpeakingCadence(in: &context, center: center, radius: baseRadius, time: time)
            drawSpaceDebris(in: &context, center: center, radius: baseRadius * 1.02, time: time * 0.9, opacityScale: 0.9)
        case .completed:
            drawClarityPulse(in: &context, center: center, radius: baseRadius, time: time)
        case .downloading(let progress):
            drawDownloadRing(in: &context, center: center, radius: baseRadius, progress: progress)
        case .error:
            drawSpaceDebris(in: &context, center: center, radius: baseRadius, time: 0, opacityScale: 0.45)
        }
    }

    func drawSpaceDebris(
        in context: inout GraphicsContext,
        center: CGPoint,
        radius: CGFloat,
        time: Double,
        opacityScale: Double
    ) {
        let seeds: [DebrisSeed] = [
            DebrisSeed(angle: 0.35, dist: 1.12, size: 4.4, speed: 0.14, alpha: 0.64, isWarmAccent: false),
            DebrisSeed(angle: 1.05, dist: 1.30, size: 3.4, speed: -0.10, alpha: 0.56, isWarmAccent: true),
            DebrisSeed(angle: 1.85, dist: 1.18, size: 3.8, speed: 0.12, alpha: 0.56, isWarmAccent: false),
            DebrisSeed(angle: 2.55, dist: 1.38, size: 3.0, speed: 0.09, alpha: 0.48, isWarmAccent: true),
            DebrisSeed(angle: 3.25, dist: 1.14, size: 4.8, speed: -0.12, alpha: 0.64, isWarmAccent: false),
            DebrisSeed(angle: 4.05, dist: 1.32, size: 3.4, speed: 0.14, alpha: 0.54, isWarmAccent: true),
            DebrisSeed(angle: 4.85, dist: 1.20, size: 3.6, speed: -0.08, alpha: 0.58, isWarmAccent: false),
            DebrisSeed(angle: 5.55, dist: 1.36, size: 3.0, speed: 0.11, alpha: 0.50, isWarmAccent: false)
        ]

        let guideRadius = radius * 1.22
        let guideRect = CGRect(
            x: center.x - guideRadius,
            y: center.y - guideRadius,
            width: guideRadius * 2,
            height: guideRadius * 2
        )
        context.stroke(
            Path(ellipseIn: guideRect),
            with: .color(particleColor(alpha: 0.14 * opacityScale, warmAccent: false)),
            style: StrokeStyle(lineWidth: 1.0, dash: [3, 6])
        )

        for item in seeds {
            let angle = item.angle + time * item.speed
            let drift = sin(time * 0.75 + item.angle) * 3.5
            let twinkle = 0.78 + 0.22 * sin(time * 1.9 + item.angle * 2.0)
            let dist = radius * item.dist + drift
            let point = CGPoint(x: center.x + cos(angle) * dist, y: center.y + sin(angle) * dist)
            let dotSize = item.size * max(0.65, size / 140.0)
            let rect = CGRect(x: point.x - dotSize / 2, y: point.y - dotSize / 2, width: dotSize, height: dotSize)
            context.fill(
                Path(ellipseIn: rect),
                with: .color(particleColor(alpha: item.alpha * opacityScale * twinkle, warmAccent: item.isWarmAccent))
            )
        }
    }

    func drawAcousticRipples(
        in context: inout GraphicsContext,
        center: CGPoint,
        radius: CGFloat,
        time: Double,
        cadence: Double
    ) {
        for index in 0..<3 {
            let phase = (time * cadence + Double(index) * 0.33).truncatingRemainder(dividingBy: 1.0)
            let ringRadius = radius * (0.94 + phase * 0.58)
            let fadeIn = min(1.0, phase * 5.0)
            let fadeOut = max(0.0, 1.0 - phase)
            let alpha = fadeIn * fadeOut * 0.66
            let rect = CGRect(
                x: center.x - ringRadius,
                y: center.y - ringRadius,
                width: ringRadius * 2,
                height: ringRadius * 2
            )
            context.stroke(
                Path(ellipseIn: rect),
                with: .color(particleColor(alpha: alpha, warmAccent: index == 1)),
                lineWidth: 2.0
            )
        }
    }

    func drawEmpathyHalo(
        in context: inout GraphicsContext,
        center: CGPoint,
        radius: CGFloat,
        time: Double
    ) {
        let breath = 0.5 + 0.5 * sin(time * 1.15)
        let haloRadius = radius * (1.02 + breath * 0.18)
        let haloRect = CGRect(
            x: center.x - haloRadius,
            y: center.y - haloRadius,
            width: haloRadius * 2,
            height: haloRadius * 2
        )
        context.fill(
            Path(ellipseIn: haloRect),
            with: .color(particleColor(alpha: 0.10 + breath * 0.08, warmAccent: true))
        )
        context.stroke(
            Path(ellipseIn: haloRect),
            with: .color(particleColor(alpha: 0.44 + breath * 0.22, warmAccent: true)),
            lineWidth: 2.2
        )
    }

    func drawSpeakingCadence(
        in context: inout GraphicsContext,
        center: CGPoint,
        radius: CGFloat,
        time: Double
    ) {
        for index in 0..<2 {
            let wave = sin(time * 2.6 + Double(index) * .pi * 0.65)
            let ringRadius = radius * (1.02 + CGFloat(index) * 0.18 + wave * 0.06)
            let alpha = 0.52 - Double(index) * 0.14 + max(0, wave) * 0.14
            let rect = CGRect(
                x: center.x - ringRadius,
                y: center.y - ringRadius,
                width: ringRadius * 2,
                height: ringRadius * 2
            )
            context.stroke(
                Path(ellipseIn: rect),
                with: .color(particleColor(alpha: alpha, warmAccent: index == 1)),
                lineWidth: index == 0 ? 2.4 : 1.6
            )
        }
    }

    func drawOrbitalSwirl(
        in context: inout GraphicsContext,
        center: CGPoint,
        radius: CGFloat,
        time: Double,
        frontHalfOnly: Bool
    ) {
        let particleCount = 18
        let tilt = -0.42
        let scale = max(0.65, size / 140.0)

        for index in 0..<particleCount {
            let base = (Double(index) / Double(particleCount)) * (.pi * 2)
            let speed = index.isMultiple(of: 2) ? 1.05 : 0.72
            let angle = base + time * speed
            let isFront = sin(angle) >= 0
            if isFront != frontHalfOnly { continue }

            let rx = radius * (index.isMultiple(of: 2) ? 1.38 : 1.16)
            let ry = rx * 0.44
            let rotatedX = cos(angle) * rx
            let rotatedY = sin(angle) * ry
            let px = center.x + rotatedX * cos(tilt) - rotatedY * sin(tilt)
            let py = center.y + rotatedX * sin(tilt) + rotatedY * cos(tilt)
            let dotSize: CGFloat = (index.isMultiple(of: 3) ? 4.6 : 3.2) * scale
            let depthAlpha = isFront ? 0.80 : 0.44
            let isMarsParticle = index.isMultiple(of: 3)
            let rect = CGRect(x: px - dotSize / 2, y: py - dotSize / 2, width: dotSize, height: dotSize)
            context.fill(
                Path(ellipseIn: rect),
                with: .color(particleColor(alpha: depthAlpha, warmAccent: isMarsParticle))
            )
        }
    }

    func drawClarityPulse(
        in context: inout GraphicsContext,
        center: CGPoint,
        radius: CGFloat,
        time: Double
    ) {
        let ringRadius = radius * (1.14 + sin(time * 1.4) * 0.05)
        let rect = CGRect(
            x: center.x - ringRadius,
            y: center.y - ringRadius,
            width: ringRadius * 2,
            height: ringRadius * 2
        )
        context.stroke(
            Path(ellipseIn: rect),
            with: .color(particleColor(alpha: 0.56, warmAccent: true)),
            lineWidth: 2.0
        )
    }

    func drawDownloadRing(
        in context: inout GraphicsContext,
        center: CGPoint,
        radius: CGFloat,
        progress: Double
    ) {
        let clamped = min(1.0, max(0.0, progress))
        let ringRadius = radius * 1.18
        let trackRect = CGRect(
            x: center.x - ringRadius,
            y: center.y - ringRadius,
            width: ringRadius * 2,
            height: ringRadius * 2
        )
        context.stroke(
            Path(ellipseIn: trackRect),
            with: .color(particleColor(alpha: 0.18)),
            lineWidth: 2.8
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
            with: .color(particleColor(alpha: 0.88, warmAccent: true)),
            style: StrokeStyle(lineWidth: 2.8, lineCap: .round)
        )
    }
}

#Preview("Neblii AI Orb States") {
    HStack(spacing: NebliiSpacing.lg) {
        NebliiAIOrbStateView(state: .listening, size: 112)
        NebliiAIOrbStateView(state: .thinking, size: 112)
    }
    .padding()
    .background(NebliiColor.canvas)
}
