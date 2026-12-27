import SwiftUI

/// Visual feedback states for the handcrafted clay assistant stage.
public enum NebliiAIOrbVisualState: Equatable, Sendable {
    case idle
    case listening
    case listeningEmpathy
    case thinking
    case speaking
    case completed
    case downloading(progress: Double)
    case error

    /// Asset catalog image name for the clay mascot corresponding to this state.
    public var mascotAssetName: String {
        switch self {
        case .idle: return "OrbitoaMascot_idle"
        case .listening: return "OrbitoaMascot_listening"
        case .listeningEmpathy: return "OrbitoaMascot_listeningEmpathy"
        case .thinking: return "OrbitoaMascot_thinking"
        case .speaking: return "OrbitoaMascot_speaking"
        case .completed: return "OrbitoaMascot_completed"
        case .downloading: return "OrbitoaMascot_downloading"
        case .error: return "OrbitoaMascot_error"
        }
    }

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

/// State-driven handcrafted clay mascot stage adapted for Solar Calm Light and OLED Dark modes.
public struct NebliiAIOrbStateView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @State private var isBreathing = false

    public let state: NebliiAIOrbVisualState
    public let size: CGFloat

    public init(state: NebliiAIOrbVisualState, size: CGFloat = 152) {
        self.state = state
        self.size = size
    }

    public var body: some View {
        ZStack {
            backdropLayer

            Image(state.mascotAssetName)
                .resizable()
                .scaledToFit()
                .frame(width: size * 0.86, height: size * 0.86)
                .id(state.mascotAssetName)
                .transition(
                    reduceMotion
                        ? .opacity
                        : .opacity.combined(with: .scale(scale: 0.94))
                )
                .scaleEffect(mascotScale)
                .offset(y: mascotVerticalOffset)
                .rotationEffect(.degrees(mascotTiltDegrees))
                .shadow(
                    color: primaryShadowColor,
                    radius: isDarkMode ? size * 0.18 : 12,
                    x: 0,
                    y: isDarkMode ? 0 : 6
                )
                .shadow(
                    color: secondaryShadowColor,
                    radius: isDarkMode ? size * 0.10 : 0,
                    x: 0,
                    y: 0
                )
        }
        .frame(width: size * 1.56, height: size * 1.56)
        .animation(
            reduceMotion ? nil : .spring(duration: 0.38, bounce: 0.22),
            value: state.mascotAssetName
        )
        .onAppear { updateBreathing(active: !reduceMotion) }
        .onChange(of: reduceMotion) { _, isReduced in
            updateBreathing(active: !isReduced)
        }
        .onChange(of: state.mascotAssetName) { _, _ in
            updateBreathing(active: !reduceMotion)
        }
        .accessibilityHidden(true)
    }

    private var isDarkMode: Bool {
        colorScheme == .dark
    }

    private var mascotScale: CGFloat {
        guard !reduceMotion else { return 1.0 }
        switch state {
        case .completed: return isBreathing ? 1.04 : 0.99
        case .idle, .listening, .listeningEmpathy, .speaking:
            return isBreathing ? 1.02 : 0.995
        case .thinking, .downloading, .error:
            return 1.0
        }
    }

    private var mascotVerticalOffset: CGFloat {
        guard !reduceMotion else { return 0 }
        switch state {
        case .idle, .listeningEmpathy: return isBreathing ? -3.0 : 2.0
        case .completed: return isBreathing ? -2.5 : 0
        default: return 0
        }
    }

    private var mascotTiltDegrees: Double {
        guard !reduceMotion else { return 0 }
        switch state {
        case .thinking: return isBreathing ? 2.4 : -2.4
        case .speaking: return isBreathing ? 1.4 : -1.4
        default: return 0
        }
    }

    private var warmAccentColor: Color {
        isDarkMode ? NebliiColor.hex("#E68B5C") : NebliiColor.hex("#D96B43")
    }

    private var softRingColor: Color {
        isDarkMode ? NebliiColor.cosmicLatte : NebliiColor.hex("#C9613B")
    }

    private var primaryShadowColor: Color {
        if isDarkMode {
            return NebliiColor.hex("#F9EBCF").opacity(darkGlowOpacity)
        }
        return NebliiColor.hex("#111111").opacity(0.12)
    }

    private var secondaryShadowColor: Color {
        guard isDarkMode else { return .clear }
        return NebliiColor.hex("#E68B5C").opacity(darkGlowOpacity * 0.55)
    }

    private var darkGlowOpacity: Double {
        switch state {
        case .listeningEmpathy: return 0.40
        case .speaking, .completed: return 0.34
        case .listening, .thinking: return 0.28
        case .idle, .downloading: return 0.22
        case .error: return 0.14
        }
    }

    private func updateBreathing(active: Bool) {
        guard active else {
            isBreathing = false
            return
        }
        let duration: Double = {
            switch state {
            case .thinking: return 2.2
            case .speaking: return 1.5
            case .completed: return 1.2
            default: return 3.0
            }
        }()
        isBreathing = false
        withAnimation(.easeInOut(duration: duration).repeatForever(autoreverses: true)) {
            isBreathing = true
        }
    }

    @ViewBuilder
    private var backdropLayer: some View {
        if reduceMotion {
            Canvas { context, canvasSize in
                drawBackdrop(in: &context, canvasSize: canvasSize, time: 0)
            }
        } else {
            TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
                let elapsed = timeline.date.timeIntervalSinceReferenceDate
                Canvas { context, canvasSize in
                    drawBackdrop(in: &context, canvasSize: canvasSize, time: elapsed)
                }
            }
        }
    }
}

private extension NebliiAIOrbStateView {
    func ringColor(alpha: Double, warmAccent: Bool = true) -> Color {
        let base = warmAccent ? warmAccentColor : softRingColor
        let scale = isDarkMode ? 1.0 : 0.92
        return base.opacity(min(1.0, max(0.0, alpha * scale)))
    }

    func drawBackdrop(
        in context: inout GraphicsContext,
        canvasSize: CGSize,
        time: Double
    ) {
        let center = CGPoint(x: canvasSize.width / 2, y: canvasSize.height / 2)
        let baseRadius = min(canvasSize.width, canvasSize.height) * 0.34

        switch state {
        case .idle:
            drawGentleAura(in: &context, center: center, radius: baseRadius, time: time)
        case .listening:
            drawAcousticRipples(in: &context, center: center, radius: baseRadius, time: time, cadence: 0.42)
        case .listeningEmpathy:
            drawEmpathyHalo(in: &context, center: center, radius: baseRadius, time: time)
        case .thinking:
            drawCalmOrbitRing(in: &context, center: center, radius: baseRadius, time: time)
        case .speaking:
            drawSpeakingCadence(in: &context, center: center, radius: baseRadius, time: time)
        case .completed:
            drawClarityPulse(in: &context, center: center, radius: baseRadius, time: time)
        case .downloading(let progress):
            drawDownloadRing(in: &context, center: center, radius: baseRadius, progress: progress)
        case .error:
            drawCalmMutedHalo(in: &context, center: center, radius: baseRadius)
        }
    }

    func drawGentleAura(
        in context: inout GraphicsContext,
        center: CGPoint,
        radius: CGFloat,
        time: Double
    ) {
        let breath = 0.5 + 0.5 * sin(time * 1.1)
        let auraRadius = radius * (1.02 + breath * 0.08)
        let rect = circleRect(center: center, radius: auraRadius)
        context.fill(
            Path(ellipseIn: rect),
            with: .color(ringColor(alpha: 0.05 + breath * 0.04, warmAccent: true))
        )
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
            let ringRadius = radius * (0.96 + phase * 0.46)
            let fadeIn = min(1.0, phase * 4.5)
            let fadeOut = max(0.0, 1.0 - phase)
            let alpha = fadeIn * fadeOut * 0.45
            context.stroke(
                Path(ellipseIn: circleRect(center: center, radius: ringRadius)),
                with: .color(ringColor(alpha: alpha, warmAccent: index != 2)),
                lineWidth: 1.8
            )
        }
    }

    func drawEmpathyHalo(
        in context: inout GraphicsContext,
        center: CGPoint,
        radius: CGFloat,
        time: Double
    ) {
        let breath = 0.5 + 0.5 * sin(time * 1.05)
        let haloRadius = radius * (1.05 + breath * 0.16)
        let rect = circleRect(center: center, radius: haloRadius)
        context.fill(
            Path(ellipseIn: rect),
            with: .color(ringColor(alpha: 0.08 + breath * 0.08, warmAccent: true))
        )
        context.stroke(
            Path(ellipseIn: rect),
            with: .color(ringColor(alpha: 0.30 + breath * 0.18, warmAccent: true)),
            lineWidth: 1.8
        )
    }

    func drawCalmOrbitRing(
        in context: inout GraphicsContext,
        center: CGPoint,
        radius: CGFloat,
        time: Double
    ) {
        let orbitRadius = radius * 1.16
        context.stroke(
            Path(ellipseIn: circleRect(center: center, radius: orbitRadius)),
            with: .color(ringColor(alpha: 0.18, warmAccent: false)),
            style: StrokeStyle(lineWidth: 1.5, dash: [4, 6])
        )
        let angle = time * 0.9
        let dotCenter = CGPoint(
            x: center.x + cos(angle) * orbitRadius,
            y: center.y + sin(angle) * orbitRadius
        )
        context.fill(
            Path(ellipseIn: circleRect(center: dotCenter, radius: 3.5)),
            with: .color(ringColor(alpha: 0.72, warmAccent: true))
        )
    }

    func drawSpeakingCadence(
        in context: inout GraphicsContext,
        center: CGPoint,
        radius: CGFloat,
        time: Double
    ) {
        for index in 0..<2 {
            let wave = sin(time * 2.4 + Double(index) * .pi * 0.6)
            let ringRadius = radius * (1.02 + CGFloat(index) * 0.14 + wave * 0.05)
            let alpha = 0.38 - Double(index) * 0.12 + max(0, wave) * 0.10
            context.stroke(
                Path(ellipseIn: circleRect(center: center, radius: ringRadius)),
                with: .color(ringColor(alpha: alpha, warmAccent: index == 0)),
                lineWidth: index == 0 ? 2.0 : 1.4
            )
        }
    }

    func drawClarityPulse(
        in context: inout GraphicsContext,
        center: CGPoint,
        radius: CGFloat,
        time: Double
    ) {
        let ringRadius = radius * (1.12 + sin(time * 1.5) * 0.04)
        context.stroke(
            Path(ellipseIn: circleRect(center: center, radius: ringRadius)),
            with: .color(ringColor(alpha: 0.44, warmAccent: true)),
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
        context.stroke(
            Path(ellipseIn: circleRect(center: center, radius: ringRadius)),
            with: .color(ringColor(alpha: 0.18, warmAccent: false)),
            lineWidth: 3.0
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
            with: .color(ringColor(alpha: 0.90, warmAccent: true)),
            style: StrokeStyle(lineWidth: 3.0, lineCap: .round)
        )
    }

    func drawCalmMutedHalo(
        in context: inout GraphicsContext,
        center: CGPoint,
        radius: CGFloat
    ) {
        let rect = circleRect(center: center, radius: radius * 1.06)
        let mutedColor = isDarkMode
            ? NebliiColor.secondaryInk.opacity(0.16)
            : NebliiColor.secondaryInk.opacity(0.12)
        context.stroke(Path(ellipseIn: rect), with: .color(mutedColor), lineWidth: 1.5)
    }

    func circleRect(center: CGPoint, radius: CGFloat) -> CGRect {
        CGRect(
            x: center.x - radius,
            y: center.y - radius,
            width: radius * 2,
            height: radius * 2
        )
    }
}

#Preview("Mascot States — Light") {
    HStack(spacing: NebliiSpacing.md) {
        NebliiAIOrbStateView(state: .idle, size: 108)
        NebliiAIOrbStateView(state: .listeningEmpathy, size: 108)
        NebliiAIOrbStateView(state: .downloading(progress: 0.65), size: 108)
    }
    .padding()
    .background(NebliiColor.canvas)
    .preferredColorScheme(.light)
}

#Preview("Mascot States — Dark") {
    HStack(spacing: NebliiSpacing.md) {
        NebliiAIOrbStateView(state: .idle, size: 108)
        NebliiAIOrbStateView(state: .listeningEmpathy, size: 108)
        NebliiAIOrbStateView(state: .downloading(progress: 0.65), size: 108)
    }
    .padding()
    .background(NebliiColor.canvas)
    .preferredColorScheme(.dark)
}
