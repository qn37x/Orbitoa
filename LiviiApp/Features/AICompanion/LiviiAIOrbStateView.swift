import SwiftUI

/// Visual feedback states for the Grok-Bot-inspired Cosmic Latte squircle AI stage.
public enum LiviiAIOrbVisualState: Equatable, Sendable {
    case idle
    case listening
    case listeningEmpathy
    case thinking
    case speaking
    case completed
    case downloading(progress: Double)
    case error

    /// Asset catalog image name for the squircle companion matching this state.
    public var mascotAssetName: String {
        switch self {
        case .idle: return "LiviiMascot_idle"
        case .listening: return "LiviiMascot_listening"
        case .listeningEmpathy: return "LiviiMascot_listeningEmpathy"
        case .thinking: return "LiviiMascot_thinking"
        case .speaking: return "LiviiMascot_speaking"
        case .completed: return "LiviiMascot_completed"
        case .downloading: return "LiviiMascot_downloading"
        case .error: return "LiviiMascot_error"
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

/// State-driven abstract Cosmic Latte squircle stage with concentric squircle rings in Light and OLED Dark modes.
public struct LiviiAIOrbStateView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @State private var isBreathing = false

    public let state: LiviiAIOrbVisualState
    public let size: CGFloat

    public init(state: LiviiAIOrbVisualState, size: CGFloat = 152) {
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
                    radius: isDarkMode ? size * 0.16 : 10,
                    x: 0,
                    y: isDarkMode ? 0 : 4
                )
        }
        .frame(width: size * 1.56, height: size * 1.56)
        .animation(
            reduceMotion ? nil : .spring(duration: 0.36, bounce: 0.18),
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
        case .completed: return isBreathing ? 1.035 : 0.99
        case .idle, .listening, .listeningEmpathy, .speaking:
            return isBreathing ? 1.02 : 0.995
        case .thinking, .downloading, .error:
            return 1.0
        }
    }

    private var mascotVerticalOffset: CGFloat {
        guard !reduceMotion else { return 0 }
        switch state {
        case .idle, .listeningEmpathy: return isBreathing ? -2.5 : 1.5
        case .completed: return isBreathing ? -2.0 : 0
        default: return 0
        }
    }

    private var mascotTiltDegrees: Double {
        guard !reduceMotion else { return 0 }
        switch state {
        case .thinking: return isBreathing ? 2.2 : -2.2
        case .speaking: return isBreathing ? 1.4 : -1.4
        default: return 0
        }
    }

    private var primaryAccentColor: Color {
        isDarkMode ? LiviiColor.cosmicLatte : LiviiColor.primaryInk
    }

    private var softRingColor: Color {
        isDarkMode ? LiviiColor.cosmicLatte.opacity(0.65) : LiviiColor.secondaryInk
    }

    private var primaryShadowColor: Color {
        if isDarkMode {
            return LiviiColor.cosmicLatte.opacity(darkGlowOpacity)
        }
        return Color.black.opacity(0.08)
    }

    private var darkGlowOpacity: Double {
        switch state {
        case .listeningEmpathy: return 0.34
        case .speaking, .completed: return 0.28
        case .listening, .thinking: return 0.24
        case .idle, .downloading: return 0.18
        case .error: return 0.10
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

private extension LiviiAIOrbStateView {
    func ringColor(alpha: Double, primary: Bool = true) -> Color {
        let base = primary ? primaryAccentColor : softRingColor
        let scale = isDarkMode ? 1.0 : 0.72
        return base.opacity(min(1.0, max(0.0, alpha * scale)))
    }

    func squirclePath(center: CGPoint, radius: CGFloat) -> Path {
        let side = radius * 2
        let rect = CGRect(x: center.x - radius, y: center.y - radius, width: side, height: side)
        return Path(roundedRect: rect, cornerRadius: side * 0.28, style: .continuous)
    }

    func drawBackdrop(
        in context: inout GraphicsContext,
        canvasSize: CGSize,
        time: Double
    ) {
        let center = CGPoint(x: canvasSize.width / 2, y: canvasSize.height / 2)
        let baseRadius = min(canvasSize.width, canvasSize.height) * 0.31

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
        let auraRadius = radius * (1.06 + breath * 0.08)
        context.fill(
            squirclePath(center: center, radius: auraRadius),
            with: .color(ringColor(alpha: 0.05 + breath * 0.04, primary: true))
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
            let ringRadius = radius * (1.0 + phase * 0.46)
            let fadeIn = min(1.0, phase * 4.5)
            let fadeOut = max(0.0, 1.0 - phase)
            let alpha = fadeIn * fadeOut * 0.42
            context.stroke(
                squirclePath(center: center, radius: ringRadius),
                with: .color(ringColor(alpha: alpha, primary: index != 2)),
                lineWidth: 1.5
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
        let haloRadius = radius * (1.08 + breath * 0.14)
        let path = squirclePath(center: center, radius: haloRadius)
        context.fill(path, with: .color(ringColor(alpha: 0.07 + breath * 0.06, primary: true)))
        context.stroke(path, with: .color(ringColor(alpha: 0.28 + breath * 0.16, primary: true)), lineWidth: 1.5)
    }

    func drawCalmOrbitRing(
        in context: inout GraphicsContext,
        center: CGPoint,
        radius: CGFloat,
        time: Double
    ) {
        let orbitRadius = radius * 1.22
        context.stroke(
            squirclePath(center: center, radius: orbitRadius),
            with: .color(ringColor(alpha: 0.20, primary: false)),
            style: StrokeStyle(lineWidth: 1.3, dash: [4, 6])
        )
        let angle = time * 0.95
        let dotCenter = CGPoint(
            x: center.x + cos(angle) * orbitRadius,
            y: center.y + sin(angle) * orbitRadius
        )
        let dotRect = CGRect(x: dotCenter.x - 3.2, y: dotCenter.y - 3.2, width: 6.4, height: 6.4)
        context.fill(Path(ellipseIn: dotRect), with: .color(ringColor(alpha: 0.78, primary: true)))
    }

    func drawSpeakingCadence(
        in context: inout GraphicsContext,
        center: CGPoint,
        radius: CGFloat,
        time: Double
    ) {
        for index in 0..<2 {
            let wave = sin(time * 2.4 + Double(index) * .pi * 0.6)
            let ringRadius = radius * (1.06 + CGFloat(index) * 0.14 + wave * 0.05)
            let alpha = 0.34 - Double(index) * 0.10 + max(0, wave) * 0.10
            context.stroke(
                squirclePath(center: center, radius: ringRadius),
                with: .color(ringColor(alpha: alpha, primary: index == 0)),
                lineWidth: index == 0 ? 1.8 : 1.2
            )
        }
    }

    func drawClarityPulse(
        in context: inout GraphicsContext,
        center: CGPoint,
        radius: CGFloat,
        time: Double
    ) {
        let ringRadius = radius * (1.16 + sin(time * 1.5) * 0.04)
        context.stroke(
            squirclePath(center: center, radius: ringRadius),
            with: .color(ringColor(alpha: 0.40, primary: true)),
            lineWidth: 1.8
        )
    }

    func drawDownloadRing(
        in context: inout GraphicsContext,
        center: CGPoint,
        radius: CGFloat,
        progress: Double
    ) {
        let clamped = min(1.0, max(0.0, progress))
        let ringRadius = radius * 1.22
        let track = squirclePath(center: center, radius: ringRadius)
        context.stroke(track, with: .color(ringColor(alpha: 0.16, primary: false)), lineWidth: 2.5)
        context.stroke(
            track.trimmedPath(from: 0, to: clamped),
            with: .color(ringColor(alpha: 0.88, primary: true)),
            style: StrokeStyle(lineWidth: 2.5, lineCap: .round)
        )
    }

    func drawCalmMutedHalo(
        in context: inout GraphicsContext,
        center: CGPoint,
        radius: CGFloat
    ) {
        let mutedColor = LiviiColor.secondaryInk.opacity(isDarkMode ? 0.22 : 0.18)
        context.stroke(
            squirclePath(center: center, radius: radius * 1.10),
            with: .color(mutedColor),
            lineWidth: 1.4
        )
    }
}

#Preview("Squircle States — Light") {
    HStack(spacing: LiviiSpacing.md) {
        LiviiAIOrbStateView(state: .idle, size: 108)
        LiviiAIOrbStateView(state: .listeningEmpathy, size: 108)
        LiviiAIOrbStateView(state: .downloading(progress: 0.65), size: 108)
    }
    .padding()
    .background(LiviiColor.canvas)
    .preferredColorScheme(.light)
}

#Preview("Squircle States — Dark") {
    HStack(spacing: LiviiSpacing.md) {
        LiviiAIOrbStateView(state: .idle, size: 108)
        LiviiAIOrbStateView(state: .listeningEmpathy, size: 108)
        LiviiAIOrbStateView(state: .downloading(progress: 0.65), size: 108)
    }
    .padding()
    .background(LiviiColor.canvas)
    .preferredColorScheme(.dark)
}
