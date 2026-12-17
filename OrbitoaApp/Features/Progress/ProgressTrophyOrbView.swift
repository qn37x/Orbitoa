import SwiftUI

/// Collectible trophy orb rendering either a locked misty surface or a luminous gradient sphere.
public struct ProgressTrophyOrbView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @State private var isPulsing = false

    public let kind: TrophyKind
    public let isUnlocked: Bool
    public let isUnlockReady: Bool
    public let progressFraction: Double
    public let size: CGFloat

    public init(
        kind: TrophyKind,
        isUnlocked: Bool,
        isUnlockReady: Bool = false,
        progressFraction: Double = 0.0,
        size: CGFloat = 88
    ) {
        self.kind = kind
        self.isUnlocked = isUnlocked
        self.isUnlockReady = isUnlockReady
        self.progressFraction = min(max(progressFraction.isFinite ? progressFraction : 0.0, 0.0), 1.0)
        self.size = max(44, size)
    }

    public var body: some View {
        ZStack {
            if isUnlocked {
                unlockedOrb
            } else {
                lockedOrb
            }
        }
        .frame(width: size, height: size)
        .onAppear {
            updatePulseState()
        }
        .onChange(of: reduceMotion) { _, _ in
            updatePulseState()
        }
        .onChange(of: isUnlockReady) { _, _ in
            updatePulseState()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(displayTitle) trophy")
        .accessibilityValue(accessibilityStateDescription)
    }

    private var displayTitle: String {
        kind == .ignition ? "Ignition" : kind.title
    }

    private var gradientColors: [Color] {
        let parsed = kind.gradientHexStops.map { OrbitoaColor.hex($0) }
        if parsed.count >= 2 {
            return parsed
        }
        return [OrbitoaColor.periwinkleAccent, OrbitoaColor.periwinkleSoft]
    }

    private var primaryColor: Color {
        gradientColors.first ?? OrbitoaColor.periwinkleAccent
    }

    private var secondaryColor: Color {
        gradientColors.last ?? OrbitoaColor.periwinkleSoft
    }

    private var unlockedOrb: some View {
        ZStack {
            Circle()
                .stroke(
                    AngularGradient(
                        colors: [
                            primaryColor.opacity(0.6),
                            secondaryColor.opacity(0.35),
                            Color.white.opacity(0.75),
                            primaryColor.opacity(0.6)
                        ],
                        center: .center
                    ),
                    style: StrokeStyle(lineWidth: 2, dash: [3, 5])
                )
                .frame(width: size * 1.1, height: size * 1.1)

            Circle()
                .fill(
                    LinearGradient(
                        colors: [primaryColor, secondaryColor, primaryColor.opacity(0.85)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(
                    RadialGradient(
                        colors: [Color.white.opacity(0.55), Color.clear],
                        center: .topLeading,
                        startRadius: size * 0.04,
                        endRadius: size * 0.56
                    )
                )
                .overlay(
                    Circle()
                        .strokeBorder(Color.white.opacity(0.45), lineWidth: 1)
                )
                .shadow(color: primaryColor.opacity(0.36), radius: size * 0.14, x: 0, y: size * 0.06)

            Image(systemName: "sparkles")
                .font(.system(size: size * 0.28, weight: .semibold))
                .foregroundStyle(Color.white.opacity(0.92))
                .shadow(color: primaryColor.opacity(0.45), radius: 4, x: 0, y: 1)
        }
    }

    private var lockedOrb: some View {
        ZStack {
            if isUnlockReady {
                Circle()
                    .stroke(OrbitoaColor.periwinkleAccent.opacity(isPulsing ? 0.55 : 0.25), lineWidth: 3)
                    .frame(width: size * 1.08, height: size * 1.08)
                    .scaleEffect(!reduceMotion && isPulsing ? 1.06 : 1.0)
            }

            Circle()
                .fill(
                    LinearGradient(
                        colors: [
                            primaryColor.opacity(isUnlockReady ? 0.42 : 0.18),
                            secondaryColor.opacity(isUnlockReady ? 0.45 : 0.2)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            mistyOverlay

            Circle()
                .trim(from: 0, to: progressFraction)
                .stroke(
                    isUnlockReady ? OrbitoaColor.periwinkleAccent : OrbitoaColor.periwinkleAccent.opacity(0.45),
                    style: StrokeStyle(lineWidth: 3, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .padding(2)

            Image(systemName: isUnlockReady ? "sparkle" : "lock.fill")
                .font(.system(size: size * 0.24, weight: .semibold))
                .foregroundStyle(isUnlockReady ? OrbitoaColor.periwinkleAccent : OrbitoaColor.tertiaryInk)
        }
    }

    @ViewBuilder
    private var mistyOverlay: some View {
        if reduceTransparency {
            Circle()
                .fill(OrbitoaColor.lavenderSurface.opacity(isUnlockReady ? 0.48 : 0.78))
                .overlay(
                    Circle()
                        .strokeBorder(OrbitoaColor.divider, lineWidth: 1)
                )
        } else {
            Circle()
                .fill(.ultraThinMaterial)
                .opacity(isUnlockReady ? 0.52 : 0.85)
                .overlay(
                    Circle()
                        .strokeBorder(Color.white.opacity(0.5), lineWidth: 1)
                )
        }
    }

    private var accessibilityStateDescription: String {
        if isUnlocked {
            return "Unlocked"
        }
        if isUnlockReady {
            return "Ready to unlock"
        }
        let percent = Int((progressFraction * 100).rounded())
        return "Locked, \(percent) percent progress"
    }

    private func updatePulseState() {
        guard !reduceMotion, !isUnlocked, isUnlockReady else {
            isPulsing = false
            return
        }
        withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true)) {
            isPulsing = true
        }
    }
}
