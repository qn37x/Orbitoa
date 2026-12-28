import SwiftUI

/// Animated 7-step Cosmic Latte squircle companion with minimalist pie-cut pill eyes for Mood Check-In.
public struct CelestialMoodOrbView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @State private var isBreathing = false

    public let step: MoodCheckInStep
    public let size: CGFloat

    public init(step: MoodCheckInStep, size: CGFloat = 176) {
        self.step = step
        self.size = size
    }

    public var body: some View {
        ZStack {
            ambientSquircleRings
            companionBody
        }
        .frame(width: size * 1.48, height: size * 1.36)
        .onAppear { startBreathingIfNeeded() }
        .onChange(of: reduceMotion) { _, _ in startBreathingIfNeeded() }
        .accessibilityHidden(true)
    }
}

private extension CelestialMoodOrbView {
    var isDarkMode: Bool { colorScheme == .dark }

    var squircleWidth: CGFloat {
        switch step {
        case .veryUnpleasant: return size * 0.96
        case .unpleasant: return size * 0.97
        case .slightlyUnpleasant: return size * 0.98
        case .neutral: return size * 1.00
        case .slightlyPleasant: return size * 1.01
        case .pleasant: return size * 1.02
        case .veryPleasant: return size * 1.04
        }
    }

    var squircleHeight: CGFloat {
        switch step {
        case .veryUnpleasant: return size * 0.88
        case .unpleasant: return size * 0.91
        case .slightlyUnpleasant: return size * 0.94
        case .neutral: return size * 0.96
        case .slightlyPleasant: return size * 0.97
        case .pleasant: return size * 0.98
        case .veryPleasant: return size * 0.98
        }
    }

    var bodyTiltDegrees: Double {
        switch step {
        case .veryUnpleasant: return -4.0
        case .unpleasant: return -2.5
        case .slightlyUnpleasant: return -1.5
        case .neutral: return 0.0
        case .slightlyPleasant: return 1.2
        case .pleasant: return 2.2
        case .veryPleasant: return 3.0
        }
    }

    var bodyGradientColors: [Color] {
        switch step {
        case .veryUnpleasant:
            return [LiviiColor.hex("#46433E"), LiviiColor.hex("#2E2C29")]
        case .unpleasant:
            return [LiviiColor.hex("#66625B"), LiviiColor.hex("#4D4A44")]
        case .slightlyUnpleasant:
            return [LiviiColor.hex("#A69F93"), LiviiColor.hex("#8A8378")]
        case .neutral:
            return [LiviiColor.hex("#EFE7D6"), LiviiColor.hex("#DDD2BC")]
        case .slightlyPleasant:
            return [LiviiColor.hex("#F7EFDC"), LiviiColor.hex("#E7DAC0")]
        case .pleasant:
            return [LiviiColor.hex("#FCF5E3"), LiviiColor.hex("#EFE2C8")]
        case .veryPleasant:
            return [LiviiColor.hex("#FFFCF5"), LiviiColor.cosmicLatte, LiviiColor.hex("#F0E5CC")]
        }
    }

    var eyeColor: Color {
        step.rawValue <= 2 ? LiviiColor.cosmicLatte : LiviiColor.cosmicLatteInk
    }

    var rimBorderColor: Color {
        if step.rawValue <= 2 {
            return LiviiColor.cosmicLatte.opacity(isDarkMode ? 0.24 : 0.16)
        }
        return isDarkMode
            ? LiviiColor.cosmicLatte.opacity(0.32)
            : Color.black.opacity(0.12)
    }

    var ambientSquircleRings: some View {
        let baseShape = RoundedRectangle(cornerRadius: size * 0.34, style: .continuous)
        let ringTint = isDarkMode ? LiviiColor.cosmicLatte : LiviiColor.primaryInk
        let pulseScale: CGFloat = (!reduceMotion && isBreathing) ? 1.04 : 0.99
        let outerOpacity: Double = step.rawValue >= 5 ? (isDarkMode ? 0.22 : 0.12) : (isDarkMode ? 0.10 : 0.06)

        return ZStack {
            if step.rawValue >= 4 {
                baseShape
                    .strokeBorder(ringTint.opacity(outerOpacity * 0.6), lineWidth: 1.2)
                    .frame(width: squircleWidth * 1.28, height: squircleHeight * 1.28)
                    .scaleEffect(pulseScale)
            }

            baseShape
                .fill(ringTint.opacity(step.rawValue >= 6 ? (isDarkMode ? 0.08 : 0.04) : 0.02))
                .overlay(
                    baseShape.strokeBorder(ringTint.opacity(outerOpacity), lineWidth: 1.4)
                )
                .frame(width: squircleWidth * 1.14, height: squircleHeight * 1.14)
                .scaleEffect((!reduceMotion && isBreathing) ? 1.025 : 0.995)
        }
        .rotationEffect(.degrees(bodyTiltDegrees * 0.5))
    }

    var companionBody: some View {
        let shape = RoundedRectangle(cornerRadius: squircleHeight * 0.34, style: .continuous)
        let glowColor: Color = isDarkMode
            ? LiviiColor.cosmicLatte.opacity(step.rawValue >= 5 ? 0.28 : 0.12)
            : Color.black.opacity(0.08)

        return ZStack {
            shape
                .fill(
                    LinearGradient(
                        colors: bodyGradientColors,
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(shape.strokeBorder(rimBorderColor, lineWidth: 1.25))

            moodEyesView
        }
        .frame(width: squircleWidth, height: squircleHeight)
        .rotationEffect(.degrees(bodyTiltDegrees))
        .scaleEffect((!reduceMotion && isBreathing) ? 1.018 : 1.0)
        .shadow(
            color: glowColor,
            radius: isDarkMode ? size * 0.16 : 12,
            x: 0,
            y: isDarkMode ? 0 : 6
        )
    }

    @ViewBuilder
    var moodEyesView: some View {
        let eyeWidth = size * 0.115
        let spacing = size * 0.085

        switch step {
        case .veryUnpleasant:
            HStack(spacing: spacing * 1.1) {
                Capsule(style: .continuous)
                    .fill(eyeColor)
                    .frame(width: size * 0.145, height: size * 0.048)
                Capsule(style: .continuous)
                    .fill(eyeColor)
                    .frame(width: size * 0.145, height: size * 0.048)
            }
            .offset(y: squircleHeight * 0.04)

        case .unpleasant:
            HStack(spacing: spacing) {
                MoodPieCutPillEyeView(
                    width: eyeWidth,
                    height: size * 0.155,
                    color: eyeColor,
                    notchAngleDegrees: -14,
                    notchSpanDegrees: 46
                )
                MoodPieCutPillEyeView(
                    width: eyeWidth * 0.95,
                    height: size * 0.155,
                    color: eyeColor,
                    notchAngleDegrees: -14,
                    notchSpanDegrees: 46
                )
            }
            .offset(y: squircleHeight * 0.03)

        case .slightlyUnpleasant:
            HStack(spacing: spacing) {
                MoodPieCutPillEyeView(
                    width: eyeWidth,
                    height: size * 0.195,
                    color: eyeColor,
                    notchAngleDegrees: -20,
                    notchSpanDegrees: 48
                )
                MoodPieCutPillEyeView(
                    width: eyeWidth * 0.95,
                    height: size * 0.195,
                    color: eyeColor,
                    notchAngleDegrees: -20,
                    notchSpanDegrees: 48
                )
            }
            .offset(y: squircleHeight * 0.01)

        case .neutral:
            HStack(spacing: spacing) {
                MoodPieCutPillEyeView(
                    width: eyeWidth,
                    height: size * 0.225,
                    color: eyeColor,
                    notchAngleDegrees: -26,
                    notchSpanDegrees: 50
                )
                MoodPieCutPillEyeView(
                    width: eyeWidth * 0.95,
                    height: size * 0.225,
                    color: eyeColor,
                    notchAngleDegrees: -26,
                    notchSpanDegrees: 50
                )
            }
            .offset(x: squircleWidth * 0.025, y: -squircleHeight * 0.01)

        case .slightlyPleasant:
            HStack(spacing: spacing) {
                MoodPieCutPillEyeView(
                    width: eyeWidth * 1.02,
                    height: size * 0.255,
                    color: eyeColor,
                    notchAngleDegrees: -28,
                    notchSpanDegrees: 50
                )
                MoodPieCutPillEyeView(
                    width: eyeWidth * 0.96,
                    height: size * 0.255,
                    color: eyeColor,
                    notchAngleDegrees: -28,
                    notchSpanDegrees: 50
                )
            }
            .offset(x: squircleWidth * 0.03, y: -squircleHeight * 0.025)

        case .pleasant:
            HStack(spacing: spacing) {
                MoodPieCutPillEyeView(
                    width: eyeWidth * 1.06,
                    height: size * 0.270,
                    color: eyeColor,
                    notchAngleDegrees: -32,
                    notchSpanDegrees: 52
                )
                MoodPieCutPillEyeView(
                    width: eyeWidth * 1.00,
                    height: size * 0.270,
                    color: eyeColor,
                    notchAngleDegrees: -32,
                    notchSpanDegrees: 52
                )
            }
            .offset(x: squircleWidth * 0.03, y: -squircleHeight * 0.03)

        case .veryPleasant:
            HStack(spacing: spacing * 1.05) {
                MoodArcEyeShape()
                    .stroke(eyeColor, style: StrokeStyle(lineWidth: max(3, size * 0.058), lineCap: .round))
                    .frame(width: size * 0.16, height: size * 0.105)
                MoodArcEyeShape()
                    .stroke(eyeColor, style: StrokeStyle(lineWidth: max(3, size * 0.058), lineCap: .round))
                    .frame(width: size * 0.16, height: size * 0.105)
            }
            .offset(y: -squircleHeight * 0.02)
        }
    }

    func startBreathingIfNeeded() {
        guard !reduceMotion else {
            isBreathing = false
            return
        }
        isBreathing = false
        withAnimation(.easeInOut(duration: 2.8).repeatForever(autoreverses: true)) {
            isBreathing = true
        }
    }
}

/// Minimalist solid pill eye with a transparent triangular pie-cut notch carved directly out of it.
struct MoodPieCutPillEyeView: View {
    let width: CGFloat
    let height: CGFloat
    let color: Color
    let notchAngleDegrees: Double
    let notchSpanDegrees: Double

    var body: some View {
        ZStack {
            Capsule(style: .continuous)
                .fill(color)

            PieCutWedgeShape(
                notchAngleDegrees: notchAngleDegrees,
                notchSpanDegrees: notchSpanDegrees
            )
            .fill(Color.black)
            .blendMode(.destinationOut)
        }
        .compositingGroup()
        .frame(width: width, height: height)
    }
}

/// Triangular wedge anchored slightly above the eye center to punch a crisp pie-cut notch.
struct PieCutWedgeShape: Shape {
    let notchAngleDegrees: Double
    let notchSpanDegrees: Double

    func path(in rect: CGRect) -> Path {
        let apex = CGPoint(x: rect.midX, y: rect.midY - rect.height * 0.05)
        let radius = max(rect.width, rect.height) * 1.35
        let startRadians = (notchAngleDegrees - notchSpanDegrees / 2.0) * .pi / 180.0
        let endRadians = (notchAngleDegrees + notchSpanDegrees / 2.0) * .pi / 180.0

        var path = Path()
        path.move(to: apex)
        path.addLine(
            to: CGPoint(
                x: apex.x + cos(startRadians) * radius,
                y: apex.y + sin(startRadians) * radius
            )
        )
        path.addLine(
            to: CGPoint(
                x: apex.x + cos(endRadians) * radius,
                y: apex.y + sin(endRadians) * radius
            )
        )
        path.closeSubpath()
        return path
    }
}

/// Upward curved eye arc matching the joyful Livii Cosmic Latte companion expression.
private struct MoodArcEyeShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX, y: rect.maxY),
            control: CGPoint(x: rect.midX, y: rect.minY - rect.height * 0.28)
        )
        return path
    }
}

#Preview("Mood Squircle — Dark") {
    HStack(spacing: LiviiSpacing.md) {
        CelestialMoodOrbView(step: .veryUnpleasant, size: 88)
        CelestialMoodOrbView(step: .neutral, size: 88)
        CelestialMoodOrbView(step: .veryPleasant, size: 88)
    }
    .padding()
    .background(LiviiColor.canvas)
    .preferredColorScheme(.dark)
}
