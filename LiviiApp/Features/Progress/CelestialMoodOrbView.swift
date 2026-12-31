import SwiftUI

/// Animated 7-step hand-drawn Livii AI mascot companion for Mood Check-In.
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
            ambientAura
            mascotIllustration
        }
        .frame(width: size * 1.52, height: size * 1.52)
        .onAppear { startBreathingIfNeeded() }
        .onChange(of: reduceMotion) { _, _ in startBreathingIfNeeded() }
        .onChange(of: step) { _, _ in startBreathingIfNeeded() }
        .accessibilityHidden(true)
    }
}

private extension CelestialMoodOrbView {
    var isDarkMode: Bool { colorScheme == .dark }

    var bodyTiltDegrees: Double {
        switch step {
        case .veryUnpleasant: return -3.5
        case .unpleasant: return -2.2
        case .slightlyUnpleasant: return -1.2
        case .neutral: return 0.0
        case .slightlyPleasant: return 1.2
        case .pleasant: return 2.2
        case .veryPleasant: return 3.2
        }
    }

    var verticalPostureOffset: CGFloat {
        switch step {
        case .veryUnpleasant: return size * 0.04
        case .unpleasant: return size * 0.025
        case .slightlyUnpleasant: return size * 0.012
        case .neutral: return 0
        case .slightlyPleasant: return -size * 0.01
        case .pleasant: return -size * 0.02
        case .veryPleasant: return -size * 0.035
        }
    }

    var breathingScale: CGFloat {
        guard !reduceMotion, isBreathing else { return 1.0 }
        switch step {
        case .veryUnpleasant, .unpleasant:
            return 1.012
        case .slightlyUnpleasant, .neutral:
            return 1.022
        case .slightlyPleasant, .pleasant:
            return 1.032
        case .veryPleasant:
            return 1.045
        }
    }

    var breathingDuration: Double {
        switch step {
        case .veryUnpleasant, .unpleasant: return 3.4
        case .slightlyUnpleasant, .neutral: return 2.8
        case .slightlyPleasant, .pleasant: return 2.3
        case .veryPleasant: return 1.9
        }
    }

    var auraColor: Color {
        switch step {
        case .veryUnpleasant:
            return isDarkMode ? LiviiColor.hex("#7D786E") : LiviiColor.hex("#8A8479")
        case .unpleasant:
            return isDarkMode ? LiviiColor.hex("#9A9386") : LiviiColor.hex("#A69F93")
        case .slightlyUnpleasant:
            return isDarkMode ? LiviiColor.hex("#BEB6A5") : LiviiColor.hex("#BFB8A8")
        case .neutral:
            return LiviiColor.cosmicLatte
        case .slightlyPleasant:
            return LiviiColor.hex("#FFF3D4")
        case .pleasant:
            return LiviiColor.hex("#FFEAB8")
        case .veryPleasant:
            return LiviiColor.hex("#FFE299")
        }
    }

    var auraOpacity: Double {
        if isDarkMode {
            switch step {
            case .veryUnpleasant: return 0.24
            case .unpleasant: return 0.22
            case .slightlyUnpleasant: return 0.24
            case .neutral: return 0.28
            case .slightlyPleasant: return 0.34
            case .pleasant: return 0.42
            case .veryPleasant: return 0.52
            }
        }
        switch step {
        case .veryUnpleasant, .unpleasant: return 0.20
        case .slightlyUnpleasant, .neutral: return 0.16
        case .slightlyPleasant: return 0.26
        case .pleasant: return 0.34
        case .veryPleasant: return 0.46
        }
    }

    var ambientAura: some View {
        let pulseScale: CGFloat = (!reduceMotion && isBreathing) ? 1.05 : 0.97

        return ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            auraColor.opacity(auraOpacity),
                            auraColor.opacity(auraOpacity * 0.35),
                            .clear
                        ],
                        center: .center,
                        startRadius: size * 0.12,
                        endRadius: size * 0.76
                    )
                )
                .frame(width: size * 1.52, height: size * 1.52)
                .scaleEffect(pulseScale)

            if step.rawValue >= 6 {
                Circle()
                    .strokeBorder(
                        auraColor.opacity(isDarkMode ? 0.30 : 0.38),
                        lineWidth: 1.25
                    )
                    .frame(width: size * 1.32, height: size * 1.32)
                    .scaleEffect(pulseScale)
            }
        }
    }

    var mascotIllustration: some View {
        let shadowColor: Color = isDarkMode
            ? auraColor.opacity(step.rawValue >= 5 ? 0.34 : 0.18)
            : Color.black.opacity(0.10)

        return Image(step.mascotAssetName)
            .resizable()
            .scaledToFit()
            .frame(width: size * 1.44, height: size * 1.44)
            .id(step.mascotAssetName)
            .transition(
                reduceMotion
                    ? .identity
                    : .opacity.combined(with: .scale(scale: 0.94))
            )
            .rotationEffect(.degrees(bodyTiltDegrees))
            .offset(y: verticalPostureOffset)
            .scaleEffect(breathingScale)
            .shadow(
                color: shadowColor,
                radius: isDarkMode ? size * 0.14 : 10,
                x: 0,
                y: isDarkMode ? 0 : 6
            )
    }

    func startBreathingIfNeeded() {
        guard !reduceMotion else {
            isBreathing = false
            return
        }
        isBreathing = false
        withAnimation(.easeInOut(duration: breathingDuration).repeatForever(autoreverses: true)) {
            isBreathing = true
        }
    }
}

#Preview("Mood Mascot — Dark") {
    HStack(spacing: LiviiSpacing.md) {
        CelestialMoodOrbView(step: .veryUnpleasant, size: 96)
        CelestialMoodOrbView(step: .neutral, size: 96)
        CelestialMoodOrbView(step: .veryPleasant, size: 96)
    }
    .padding()
    .background(LiviiColor.canvas)
    .preferredColorScheme(.dark)
}
