import SwiftUI

private struct MeteoriteSpec {
    let startX: CGFloat
    let startY: CGFloat
    let dx: CGFloat
    let dy: CGFloat
    let headSize: CGFloat
    let tailLength: CGFloat
    let speed: Double
    let phaseOffset: Double
}

/// Animated celestial mood sphere with tilted orbit, terracotta Mars companion, and incoming meteorites on low states.
public struct CelestialMoodOrbView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    public let step: MoodCheckInStep
    public let size: CGFloat

    public init(step: MoodCheckInStep, size: CGFloat = 176) {
        self.step = step
        self.size = size
    }

    public var body: some View {
        ZStack {
            ambientCorona
            orbitCanvas(isForeground: false)
            mainCelestialSphere
            marsCompanion
            orbitCanvas(isForeground: true)
            if step.rawValue <= 3 {
                meteoriteLayer
            }
        }
        .frame(width: size * 1.56, height: size * 1.32)
        .accessibilityHidden(true)
    }
}

private extension CelestialMoodOrbView {
    var isDarkMode: Bool { colorScheme == .dark }

    var ambientCorona: some View {
        let coronaColor: Color = {
            switch step {
            case .veryUnpleasant: return NebliiColor.hex("#C45A34")
            case .unpleasant: return NebliiColor.hex("#6D7888")
            case .slightlyUnpleasant: return NebliiColor.hex("#A69682")
            case .neutral: return NebliiColor.hex("#E6D5B8")
            case .slightlyPleasant: return NebliiColor.hex("#F2DFBA")
            case .pleasant: return NebliiColor.hex("#F9E7C2")
            case .veryPleasant: return NebliiColor.hex("#FFF5DF")
            }
        }()
        let opacity: Double = {
            let base: Double
            switch step {
            case .veryUnpleasant: base = 0.24
            case .unpleasant: base = 0.16
            case .slightlyUnpleasant: base = 0.18
            case .neutral: base = 0.24
            case .slightlyPleasant: base = 0.30
            case .pleasant: base = 0.38
            case .veryPleasant: base = 0.48
            }
            return isDarkMode ? base : base * 0.65
        }()

        return Circle()
            .fill(coronaColor.opacity(opacity))
            .frame(width: size * 1.28, height: size * 1.28)
            .blur(radius: size * 0.16)
    }

    @ViewBuilder
    var mainCelestialSphere: some View {
        switch step {
        case .veryUnpleasant:
            eclipseSphere
        case .unpleasant:
            waningShadowSphere
        default:
            luminousSphere
        }
    }

    var eclipseSphere: some View {
        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            NebliiColor.hex("#0B0908"),
                            NebliiColor.hex("#15100D"),
                            NebliiColor.hex("#2A1811")
                        ],
                        center: .center,
                        startRadius: size * 0.10,
                        endRadius: size * 0.54
                    )
                )

            Circle()
                .strokeBorder(
                    AngularGradient(
                        colors: [
                            NebliiColor.hex("#F5B076").opacity(0.92),
                            NebliiColor.hex("#D4673C").opacity(0.68),
                            NebliiColor.hex("#5A2414").opacity(0.32),
                            NebliiColor.hex("#8F3B20").opacity(0.55),
                            NebliiColor.hex("#F5B076").opacity(0.92)
                        ],
                        center: .center,
                        startAngle: .degrees(-150),
                        endAngle: .degrees(210)
                    ),
                    lineWidth: max(2.2, size * 0.022)
                )
        }
        .frame(width: size, height: size)
        .shadow(color: NebliiColor.hex("#D96B3E").opacity(isDarkMode ? 0.45 : 0.28), radius: size * 0.12)
    }

    var waningShadowSphere: some View {
        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            NebliiColor.hex("#48505C"),
                            NebliiColor.hex("#303640"),
                            NebliiColor.hex("#1D2229")
                        ],
                        center: UnitPoint(x: 0.62, y: 0.45),
                        startRadius: size * 0.08,
                        endRadius: size * 0.62
                    )
                )

            Circle()
                .fill(
                    LinearGradient(
                        colors: [
                            NebliiColor.hex("#F4E9D2"),
                            NebliiColor.hex("#CBB99B")
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomLeading
                    )
                )
                .mask {
                    ZStack {
                        Circle()
                        Circle()
                            .offset(x: size * 0.22)
                            .blendMode(.destinationOut)
                    }
                    .compositingGroup()
                }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .shadow(color: NebliiColor.hex("#6D7888").opacity(isDarkMode ? 0.30 : 0.22), radius: size * 0.10)
    }

    var luminousSphere: some View {
        let colors: [Color] = {
            switch step {
            case .slightlyUnpleasant:
                return [NebliiColor.hex("#ADA192"), NebliiColor.hex("#857A6D"), NebliiColor.hex("#595148")]
            case .neutral:
                return [NebliiColor.hex("#FBF3E2"), NebliiColor.hex("#EBDAC0"), NebliiColor.hex("#C9B494")]
            case .slightlyPleasant:
                return [NebliiColor.hex("#FDF6E7"), NebliiColor.hex("#F2E1C3"), NebliiColor.hex("#D4BC96")]
            case .pleasant:
                return [NebliiColor.hex("#FFFBF0"), NebliiColor.hex("#F7E6C4"), NebliiColor.hex("#DFC496")]
            default:
                return [NebliiColor.hex("#FFFDF7"), NebliiColor.hex("#FAF0DA"), NebliiColor.hex("#E6CEAA")]
            }
        }()
        let shadowColor: Color = isDarkMode
            ? NebliiColor.hex("#F9EBCF").opacity(step == .veryPleasant ? 0.50 : 0.26)
            : NebliiColor.hex("#B89E74").opacity(0.28)

        return Circle()
            .fill(
                RadialGradient(
                    colors: colors,
                    center: UnitPoint(x: 0.34, y: 0.30),
                    startRadius: size * 0.06,
                    endRadius: size * 0.72
                )
            )
            .frame(width: size, height: size)
            .overlay {
                if !isDarkMode {
                    Circle().strokeBorder(NebliiColor.hex("#CBB898").opacity(0.35), lineWidth: 1)
                }
            }
            .shadow(color: shadowColor, radius: size * (step == .veryPleasant ? 0.18 : 0.12))
    }

    var marsCompanion: some View {
        let marsSize: CGFloat = {
            switch step {
            case .veryUnpleasant: return size * 0.18
            case .unpleasant: return size * 0.13
            case .slightlyUnpleasant: return size * 0.16
            case .neutral: return size * 0.17
            case .slightlyPleasant: return size * 0.18
            case .pleasant: return size * 0.19
            case .veryPleasant: return size * 0.21
            }
        }()
        let brightness: Double = {
            switch step {
            case .veryUnpleasant: return 0.56
            case .unpleasant: return 0.52
            case .slightlyUnpleasant: return 0.72
            case .neutral: return 0.86
            case .slightlyPleasant: return 0.92
            case .pleasant: return 0.96
            case .veryPleasant: return 1.0
            }
        }()
        let offsetX = size * (step == .unpleasant ? 0.62 : 0.54)
        let offsetY = -size * (step == .veryPleasant ? 0.42 : 0.32)

        return ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            NebliiColor.hex("#F09D6B").opacity(brightness),
                            NebliiColor.hex("#C9613B").opacity(brightness),
                            NebliiColor.hex("#742A18"),
                            NebliiColor.hex("#331109")
                        ],
                        center: UnitPoint(x: 0.28, y: 0.66),
                        startRadius: marsSize * 0.06,
                        endRadius: marsSize * 0.84
                    )
                )

            if step.rawValue >= 4 {
                Ellipse()
                    .fill(NebliiColor.hex("#F6EFE6").opacity(0.80 * brightness))
                    .frame(width: marsSize * 0.28, height: marsSize * 0.12)
                    .offset(y: -marsSize * 0.39)
            }
        }
        .frame(width: marsSize, height: marsSize)
        .clipShape(Circle())
        .shadow(
            color: NebliiColor.hex("#D97A4E").opacity(isDarkMode ? 0.35 * brightness : 0.20 * brightness),
            radius: size * 0.05
        )
        .offset(x: offsetX, y: offsetY)
    }

    @ViewBuilder
    func orbitCanvas(isForeground: Bool) -> some View {
        if reduceMotion {
            Canvas { context, canvasSize in
                drawOrbit(in: &context, canvasSize: canvasSize, time: 0, isForeground: isForeground)
            }
        } else {
            TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
                let elapsed = timeline.date.timeIntervalSinceReferenceDate
                Canvas { context, canvasSize in
                    drawOrbit(in: &context, canvasSize: canvasSize, time: elapsed, isForeground: isForeground)
                }
            }
        }
    }

    @ViewBuilder
    var meteoriteLayer: some View {
        if reduceMotion {
            Canvas { context, canvasSize in
                drawMeteorites(in: &context, canvasSize: canvasSize, time: 0.35)
            }
        } else {
            TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { timeline in
                let elapsed = timeline.date.timeIntervalSinceReferenceDate
                Canvas { context, canvasSize in
                    drawMeteorites(in: &context, canvasSize: canvasSize, time: elapsed)
                }
            }
        }
    }

    func drawOrbit(
        in context: inout GraphicsContext,
        canvasSize: CGSize,
        time: Double,
        isForeground: Bool
    ) {
        let center = CGPoint(x: canvasSize.width / 2, y: canvasSize.height / 2)
        let rx = size * 0.72
        let ry = size * 0.25
        let tilt = -0.34
        let isDashed = step == .slightlyUnpleasant || step == .neutral
        let ringColor: Color = {
            if isDarkMode {
                return step.rawValue >= 5
                    ? NebliiColor.hex("#F6DFB6").opacity(step == .veryPleasant ? 0.56 : 0.42)
                    : NebliiColor.cosmicLatte.opacity(0.28)
            }
            return NebliiColor.hex("#5E5242").opacity(isDashed ? 0.36 : 0.26)
        }()

        var arc = Path()
        let startAngle = isForeground ? 0.0 : Double.pi
        let endAngle = isForeground ? Double.pi : Double.pi * 2.0
        let segments = 42
        for idx in 0...segments {
            let theta = startAngle + (endAngle - startAngle) * (Double(idx) / Double(segments))
            let pt = tiltedOrbitPoint(center: center, rx: rx, ry: ry, angle: theta, tilt: tilt)
            if idx == 0 { arc.move(to: pt) } else { arc.addLine(to: pt) }
        }

        let style = isDashed
            ? StrokeStyle(lineWidth: 1.3, lineCap: .round, dash: [4, 5])
            : StrokeStyle(lineWidth: step == .veryPleasant ? 1.5 : 1.1, lineCap: .round)
        context.stroke(arc, with: .color(ringColor), style: style)

        let dustCount = step.rawValue >= 6 ? 18 : (step == .veryUnpleasant ? 12 : 10)
        for idx in 0..<dustCount {
            let speed = step.rawValue <= 2 ? 0.16 : 0.28
            let theta = (Double(idx) / Double(dustCount)) * (.pi * 2) + time * speed
            let isFront = sin(theta) >= 0
            if isFront != isForeground { continue }

            let radialJitter = 1.0 + 0.06 * sin(Double(idx) * 2.3 + time * 0.7)
            let pt = tiltedOrbitPoint(
                center: center,
                rx: rx * radialJitter,
                ry: ry * radialJitter,
                angle: theta,
                tilt: tilt
            )
            let dotSize: CGFloat = idx.isMultiple(of: 3) ? 3.2 : 2.0
            let isTerracotta = idx.isMultiple(of: 4) && step.rawValue >= 5
            let dotColor: Color = isTerracotta
                ? NebliiColor.hex("#E68B5C").opacity(isDarkMode ? 0.85 : 0.65)
                : ringColor.opacity(isFront ? 1.5 : 0.9)
            let rect = CGRect(x: pt.x - dotSize / 2, y: pt.y - dotSize / 2, width: dotSize, height: dotSize)
            context.fill(Path(ellipseIn: rect), with: .color(dotColor))
        }
    }

    private var meteoriteSpecs: [MeteoriteSpec] {
        switch step {
            case .veryUnpleasant:
                return [
                    MeteoriteSpec(
                        startX: 0.08, startY: 0.06, dx: 0.22, dy: 0.20,
                        headSize: 10.5, tailLength: 62, speed: 0.42, phaseOffset: 0.0
                    ),
                    MeteoriteSpec(
                        startX: 0.18, startY: 0.02, dx: 0.16, dy: 0.18,
                        headSize: 6.0, tailLength: 38, speed: 0.52, phaseOffset: 0.34
                    ),
                    MeteoriteSpec(
                        startX: 0.06, startY: 0.24, dx: 0.18, dy: 0.14,
                        headSize: 5.5, tailLength: 34, speed: 0.46, phaseOffset: 0.68
                    ),
                    MeteoriteSpec(
                        startX: 0.78, startY: 0.04, dx: -0.14, dy: 0.16,
                        headSize: 6.8, tailLength: 42, speed: 0.48, phaseOffset: 0.22
                    )
                ]
            case .unpleasant:
                return [
                    MeteoriteSpec(
                        startX: 0.10, startY: 0.08, dx: 0.18, dy: 0.16,
                        headSize: 6.2, tailLength: 40, speed: 0.36, phaseOffset: 0.12
                    ),
                    MeteoriteSpec(
                        startX: 0.16, startY: 0.04, dx: 0.14, dy: 0.13,
                        headSize: 4.4, tailLength: 28, speed: 0.40, phaseOffset: 0.56
                    ),
                    MeteoriteSpec(
                        startX: 0.08, startY: 0.24, dx: 0.14, dy: 0.11,
                        headSize: 3.8, tailLength: 24, speed: 0.34, phaseOffset: 0.78
                    )
                ]
            case .slightlyUnpleasant:
                return [
                    MeteoriteSpec(
                        startX: 0.16, startY: 0.12, dx: 0.11, dy: 0.13,
                        headSize: 3.6, tailLength: 28, speed: 0.28, phaseOffset: 0.25
                    )
                ]
        default:
            return []
        }
    }

    func drawMeteorites(
        in context: inout GraphicsContext,
        canvasSize: CGSize,
        time: Double
    ) {
        let specs = meteoriteSpecs
        let emberBright = isDarkMode ? NebliiColor.hex("#FFD6A3") : NebliiColor.hex("#D46738")
        let emberTail = isDarkMode ? NebliiColor.hex("#D96B3B") : NebliiColor.hex("#B54B24")

        for item in specs {
            let phase = (time * item.speed + item.phaseOffset).truncatingRemainder(dividingBy: 1.0)
            let fadeIn = min(1.0, phase * 4.0)
            let fadeOut = max(0.0, 1.0 - max(0.0, (phase - 0.72) / 0.28))
            let alpha = fadeIn * fadeOut

            let hx = canvasSize.width * (item.startX + item.dx * phase)
            let hy = canvasSize.height * (item.startY + item.dy * phase)
            let dirLen = max(0.001, hypot(item.dx, item.dy))
            let ux = item.dx / dirLen
            let uy = item.dy / dirLen
            let tailStart = CGPoint(x: hx - ux * item.tailLength, y: hy - uy * item.tailLength)
            let head = CGPoint(x: hx, y: hy)

            var streak = Path()
            streak.move(to: tailStart)
            streak.addLine(to: head)
            context.stroke(
                streak,
                with: .linearGradient(
                    Gradient(colors: [
                        emberTail.opacity(0.0),
                        emberTail.opacity(0.55 * alpha),
                        emberBright.opacity(0.95 * alpha)
                    ]),
                    startPoint: tailStart,
                    endPoint: head
                ),
                style: StrokeStyle(lineWidth: max(1.8, item.headSize * 0.42), lineCap: .round)
            )

            let rockRect = CGRect(
                x: head.x - item.headSize / 2,
                y: head.y - item.headSize / 2,
                width: item.headSize,
                height: item.headSize
            )
            context.fill(
                Path(ellipseIn: rockRect),
                with: .radialGradient(
                    Gradient(colors: [
                        NebliiColor.hex("#FFF3DE").opacity(alpha),
                        emberBright.opacity(0.95 * alpha),
                        NebliiColor.hex("#6E2D18").opacity(0.92 * alpha)
                    ]),
                    center: head,
                    startRadius: 0.5,
                    endRadius: item.headSize * 0.65
                )
            )
        }
    }

    func tiltedOrbitPoint(
        center: CGPoint,
        rx: CGFloat,
        ry: CGFloat,
        angle: Double,
        tilt: Double
    ) -> CGPoint {
        let ox = cos(angle) * rx
        let oy = sin(angle) * ry
        return CGPoint(
            x: center.x + ox * cos(tilt) - oy * sin(tilt),
            y: center.y + ox * sin(tilt) + oy * cos(tilt)
        )
    }
}
