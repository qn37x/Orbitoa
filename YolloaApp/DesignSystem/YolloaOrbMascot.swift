import SwiftUI

/// Expressive states for the Orbitoa AI orb mascot.
public enum YolloaOrbMood: String, CaseIterable, Sendable {
    case idle
    case happy
    case thinking
    case waving
    case welcoming
    case listening
    case dockStylus
}

/// Glowing Cosmic Latte orb mascot with mood-aware expression and line-art poses.
public struct YolloaOrbMascotView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isBreathing = false

    public let mood: YolloaOrbMood
    public let size: CGFloat

    public init(mood: YolloaOrbMood = .idle, size: CGFloat = 48) {
        self.mood = mood
        self.size = size
    }

    public var body: some View {
        ZStack {
            orbGlowBody

            if mood == .listening {
                headsetOverlay
            }

            faceOverlay

            if mood == .welcoming {
                welcomingHandsOverlay
            } else if mood == .listening {
                restingHandOverlay
            } else if mood == .dockStylus {
                dockStylusOverlay
            }
        }
        .frame(width: size, height: size)
        .scaleEffect(shouldAnimateBreathing && isBreathing ? 1.03 : 1.0)
        .onAppear {
            guard shouldAnimateBreathing else { return }
            withAnimation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true)) {
                isBreathing = true
            }
        }
        .onChange(of: reduceMotion) { _, isReduced in
            if isReduced {
                isBreathing = false
            } else {
                withAnimation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true)) {
                    isBreathing = true
                }
            }
        }
        .accessibilityHidden(true)
    }

    private var shouldAnimateBreathing: Bool {
        !reduceMotion && mood != .dockStylus
    }

    private var orbDiameter: CGFloat {
        switch mood {
        case .welcoming, .listening:
            return size * 0.72
        case .dockStylus:
            return size * 0.88
        case .idle, .happy, .thinking, .waving:
            return size
        }
    }

    private var orbGlowBody: some View {
        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            Color.white,
                            YolloaColor.cosmicLatte,
                            YolloaColor.cosmicLatte.opacity(0.0)
                        ],
                        center: .center,
                        startRadius: orbDiameter * 0.08,
                        endRadius: orbDiameter * 0.68
                    )
                )
                .frame(width: orbDiameter * 1.24, height: orbDiameter * 1.24)

            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            Color.white,
                            YolloaColor.cosmicLatte
                        ],
                        center: .top,
                        startRadius: orbDiameter * 0.06,
                        endRadius: orbDiameter * 0.62
                    )
                )
                .frame(width: orbDiameter, height: orbDiameter)
                .shadow(
                    color: YolloaColor.cosmicLatte.opacity(0.28),
                    radius: size * 0.14,
                    x: 0,
                    y: size * 0.04
                )
        }
        .offset(y: mood == .welcoming || mood == .listening ? -size * 0.06 : 0)
    }

    @ViewBuilder
    private var faceOverlay: some View {
        let eyeWidth = max(4, orbDiameter * 0.21)
        let eyeHeight = max(3, orbDiameter * 0.13)
        let ink = YolloaColor.cosmicLatteInk

        VStack(spacing: orbDiameter * 0.08) {
            HStack(spacing: orbDiameter * 0.04) {
                eyeView(isLeft: true, width: eyeWidth, height: eyeHeight, ink: ink)
                eyeView(isLeft: false, width: eyeWidth, height: eyeHeight, ink: ink)
            }
            .offset(
                x: mood == .thinking ? orbDiameter * 0.04 : 0,
                y: mood == .thinking ? -orbDiameter * 0.02 : 0
            )

            mouthView(ink: ink)
        }
        .offset(y: mood == .welcoming || mood == .listening ? -size * 0.09 : size * 0.01)
    }

    @ViewBuilder
    private func eyeView(isLeft: Bool, width: CGFloat, height: CGFloat, ink: Color) -> some View {
        switch mood {
        case .happy:
            Capsule()
                .fill(ink)
                .frame(width: width * 0.85, height: height * 0.45)
        case .waving where !isLeft:
            Capsule()
                .fill(ink)
                .frame(width: width * 0.8, height: height * 0.42)
        case .idle, .thinking, .waving, .welcoming, .listening, .dockStylus:
            ZStack {
                Ellipse()
                    .fill(Color.white)
                    .overlay(
                        Ellipse().stroke(ink, lineWidth: max(1.2, orbDiameter * 0.022))
                    )
                Circle()
                    .fill(ink)
                    .frame(width: height * 0.84, height: height * 0.84)
                    .offset(x: mood == .dockStylus ? width * 0.08 : 0)
            }
            .frame(width: width, height: height)
        }
    }

    @ViewBuilder
    private func mouthView(ink: Color) -> some View {
        let width = orbDiameter * 0.18
        let height = orbDiameter * 0.09

        switch mood {
        case .thinking:
            Capsule()
                .fill(ink)
                .frame(width: width * 0.75, height: max(2, orbDiameter * 0.04))
        case .listening:
            EmptyView()
        case .idle, .happy, .waving, .welcoming, .dockStylus:
            OrbSmileShape()
                .stroke(ink, style: StrokeStyle(lineWidth: max(1.5, orbDiameter * 0.032), lineCap: .round))
                .frame(width: width, height: height)
        }
    }

    private var headsetOverlay: some View {
        let ink = YolloaColor.cosmicLatteInk
        let strokeWidth = max(2.5, orbDiameter * 0.085)

        return ZStack {
            HeadsetBandShape()
                .stroke(
                    LinearGradient(
                        colors: [YolloaColor.aiControlSurface, ink],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    style: StrokeStyle(lineWidth: strokeWidth, lineCap: .round)
                )
                .frame(width: orbDiameter * 1.04, height: orbDiameter * 0.74)
                .offset(y: -orbDiameter * 0.18)

            BoomMicShape()
                .stroke(ink, style: StrokeStyle(lineWidth: max(2.2, orbDiameter * 0.065), lineCap: .round))
                .frame(width: orbDiameter * 0.56, height: orbDiameter * 0.34)
                .offset(x: orbDiameter * 0.16, y: orbDiameter * 0.12)

            Capsule()
                .fill(YolloaColor.cosmicLatte)
                .overlay(Capsule().stroke(ink, lineWidth: max(1.4, orbDiameter * 0.025)))
                .frame(width: orbDiameter * 0.14, height: orbDiameter * 0.085)
                .offset(x: -orbDiameter * 0.02, y: orbDiameter * 0.11)
        }
        .offset(y: -size * 0.06)
    }

    private var welcomingHandsOverlay: some View {
        let ink = YolloaColor.cosmicLatteInk
        let lineWidth = max(1.6, size * 0.018)

        return HStack(spacing: size * 0.04) {
            OrbOpenHandShape()
                .fill(YolloaColor.cosmicLatte)
                .overlay(
                    OrbOpenHandShape()
                        .stroke(ink, style: StrokeStyle(lineWidth: lineWidth, lineJoin: .round))
                )
                .frame(width: size * 0.42, height: size * 0.24)
                .rotationEffect(.degrees(16))

            OrbOpenHandShape()
                .fill(YolloaColor.cosmicLatte)
                .overlay(
                    OrbOpenHandShape()
                        .stroke(ink, style: StrokeStyle(lineWidth: lineWidth, lineJoin: .round))
                )
                .frame(width: size * 0.42, height: size * 0.24)
                .scaleEffect(x: -1, y: 1)
                .rotationEffect(.degrees(-16))
        }
        .offset(y: size * 0.25)
    }

    private var restingHandOverlay: some View {
        let ink = YolloaColor.cosmicLatteInk
        let lineWidth = max(1.6, size * 0.018)

        return OrbOpenHandShape()
            .fill(YolloaColor.cosmicLatte)
            .overlay(
                OrbOpenHandShape()
                    .stroke(ink, style: StrokeStyle(lineWidth: lineWidth, lineJoin: .round))
            )
            .frame(width: size * 0.44, height: size * 0.22)
            .offset(x: size * 0.08, y: size * 0.30)
    }

    private var dockStylusOverlay: some View {
        let ink = YolloaColor.cosmicLatteInk
        let lineWidth = max(1.1, size * 0.028)

        return ZStack {
            Capsule()
                .fill(YolloaColor.cosmicLatte)
                .overlay(Capsule().stroke(ink, lineWidth: lineWidth))
                .frame(width: size * 0.34, height: size * 0.10)
                .rotationEffect(.degrees(-32))
                .offset(x: size * 0.02, y: size * 0.18)

            Ellipse()
                .fill(YolloaColor.cosmicLatte)
                .overlay(Ellipse().stroke(ink, lineWidth: lineWidth))
                .frame(width: size * 0.26, height: size * 0.34)
                .rotationEffect(.degrees(-14))
                .offset(x: -size * 0.10, y: size * 0.22)
        }
    }
}

private struct OrbSmileShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX, y: rect.minY),
            control: CGPoint(x: rect.midX, y: rect.maxY)
        )
        return path
    }
}

private struct HeadsetBandShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addCurve(
            to: CGPoint(x: rect.maxX, y: rect.maxY),
            control1: CGPoint(x: rect.minX, y: rect.minY),
            control2: CGPoint(x: rect.maxX, y: rect.minY)
        )
        return path
    }
}

private struct BoomMicShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addQuadCurve(
            to: CGPoint(x: rect.minX, y: rect.maxY * 0.72),
            control: CGPoint(x: rect.maxX * 0.88, y: rect.maxY)
        )
        return path
    }
}

private struct OrbOpenHandShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + rect.width * 0.12, y: rect.midY))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX - rect.width * 0.08, y: rect.minY + rect.height * 0.22),
            control: CGPoint(x: rect.midX, y: rect.minY)
        )
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX - rect.width * 0.06, y: rect.maxY - rect.height * 0.18),
            control: CGPoint(x: rect.maxX + rect.width * 0.04, y: rect.midY)
        )
        path.addQuadCurve(
            to: CGPoint(x: rect.minX + rect.width * 0.12, y: rect.midY),
            control: CGPoint(x: rect.midX, y: rect.maxY)
        )
        path.closeSubpath()
        return path
    }
}
