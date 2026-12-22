import SwiftUI

/// Seven-step valence scale for the full-bleed Mood Check-In flow (Screens 08–15).
public enum MoodCheckInStep: Int, CaseIterable, Identifiable, Sendable {
    case veryUnpleasant = 1
    case unpleasant = 2
    case slightlyUnpleasant = 3
    case neutral = 4
    case slightlyPleasant = 5
    case pleasant = 6
    case veryPleasant = 7

    public var id: Int { rawValue }

    public var title: String {
        switch self {
        case .veryUnpleasant:
            return "Very Unpleasant"
        case .unpleasant:
            return "Unpleasant"
        case .slightlyUnpleasant:
            return "Slightly Unpleasant"
        case .neutral:
            return "Neutral"
        case .slightlyPleasant:
            return "Slightly Pleasant"
        case .pleasant:
            return "Pleasant"
        case .veryPleasant:
            return "Very Pleasant"
        }
    }

    public var mappedMoodKind: MoodKind {
        switch self {
        case .veryUnpleasant:
            return .overwhelmed
        case .unpleasant, .slightlyUnpleasant:
            return .tired
        case .neutral:
            return .calm
        case .slightlyPleasant:
            return .focused
        case .pleasant:
            return .grateful
        case .veryPleasant:
            return .energized
        }
    }

    public var mappedEnergyLevel: Int {
        switch self {
        case .veryUnpleasant:
            return 1
        case .unpleasant, .slightlyUnpleasant:
            return 2
        case .neutral:
            return 3
        case .slightlyPleasant, .pleasant:
            return 4
        case .veryPleasant:
            return 5
        }
    }

    public static func from(moodKind: MoodKind) -> MoodCheckInStep {
        switch moodKind {
        case .overwhelmed:
            return .veryUnpleasant
        case .tired:
            return .unpleasant
        case .calm:
            return .neutral
        case .focused:
            return .slightlyPleasant
        case .grateful:
            return .pleasant
        case .energized:
            return .veryPleasant
        }
    }
}

/// Full-bleed 7-step Mood Check-In modal sheet with expressive orb and smooth OLED canvas transitions.
public struct ProgressMoodSheetView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var sliderValue: Double

    public let onSave: (MoodKind, Int, String) -> Void
    public let onCancel: () -> Void

    public init(
        initialMood: MoodKind = .calm,
        onSave: @escaping (MoodKind, Int, String) -> Void,
        onCancel: @escaping () -> Void = {}
    ) {
        let initialStep = MoodCheckInStep.from(moodKind: initialMood)
        _sliderValue = State(initialValue: Double(initialStep.rawValue))
        self.onSave = onSave
        self.onCancel = onCancel
    }

    private var currentStep: MoodCheckInStep {
        let rounded = min(max(Int(sliderValue.rounded()), 1), 7)
        return MoodCheckInStep(rawValue: rounded) ?? .neutral
    }

    public var body: some View {
        ZStack {
            LinearGradient(
                colors: OrbitoaColor.moodCanvasColors(for: currentStep.rawValue),
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.28), value: currentStep)

            VStack(spacing: 0) {
                topBar
                    .padding(.horizontal, OrbitoaSpacing.md)
                    .padding(.top, OrbitoaSpacing.md)

                Spacer(minLength: OrbitoaSpacing.md)

                Text("How did you feel overall Today?")
                    .font(OrbitoaTypography.sheetHeadline)
                    .foregroundStyle(OrbitoaColor.primaryInk)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, OrbitoaSpacing.lg)

                Spacer(minLength: OrbitoaSpacing.lg)

                MoodStepOrbView(step: currentStep)
                    .animation(reduceMotion ? nil : .spring(duration: 0.32), value: currentStep)

                Spacer(minLength: OrbitoaSpacing.md)

                Text(currentStep.title)
                    .font(OrbitoaTypography.moodValueLabel)
                    .foregroundStyle(OrbitoaColor.primaryInk)
                    .contentTransition(.numericText())
                    .accessibilityLabel("Selected mood: \(currentStep.title)")

                sliderSection
                    .padding(.horizontal, OrbitoaSpacing.xl)
                    .padding(.top, OrbitoaSpacing.lg)

                Spacer(minLength: OrbitoaSpacing.lg)

                doneButton
                    .padding(.horizontal, OrbitoaSpacing.md)
                    .padding(.bottom, OrbitoaSpacing.lg)
            }
        }
        .preferredColorScheme(.dark)
        .onChange(of: currentStep) { _, _ in
            OrbitoaHaptics.selection()
        }
    }

    private var topBar: some View {
        HStack {
            Spacer()
            Button {
                onCancel()
                dismiss()
            } label: {
                Image(systemName: "chevron.down")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(OrbitoaColor.primaryInk)
                    .frame(width: 40, height: 40)
                    .orbitoaGlassCircle(isInteractive: true)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Dismiss mood check-in")
        }
    }

    private var sliderSection: some View {
        VStack(spacing: OrbitoaSpacing.sm) {
            Slider(value: $sliderValue, in: 1...7, step: 1)
                .tint(OrbitoaColor.cosmicLatte)
                .accessibilityLabel("Mood scale")
                .accessibilityValue("\(currentStep.title), step \(currentStep.rawValue) of 7")

            HStack {
                ForEach(MoodCheckInStep.allCases) { step in
                    Circle()
                        .fill(
                            step == currentStep
                                ? OrbitoaColor.cosmicLatte
                                : OrbitoaColor.primaryInk.opacity(0.25)
                        )
                        .frame(width: step == currentStep ? 8 : 5, height: step == currentStep ? 8 : 5)
                    if step.rawValue < 7 {
                        Spacer()
                    }
                }
            }
            .padding(.horizontal, 6)

            HStack {
                Text("Very Unpleasant")
                    .font(OrbitoaTypography.microLabel)
                    .foregroundStyle(OrbitoaColor.secondaryInk)
                Spacer()
                Text("Very Pleasant")
                    .font(OrbitoaTypography.microLabel)
                    .foregroundStyle(OrbitoaColor.secondaryInk)
            }
        }
    }

    private var doneButton: some View {
        Button {
            onSave(currentStep.mappedMoodKind, currentStep.mappedEnergyLevel, currentStep.title)
            dismiss()
        } label: {
            Text("Done")
                .font(OrbitoaTypography.ctaLabel)
                .foregroundStyle(OrbitoaColor.cosmicLatteInk)
                .frame(maxWidth: .infinity, minHeight: 54)
                .background(OrbitoaColor.cosmicLatte, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Save mood check-in")
    }
}

private struct MoodStepOrbView: View {
    let step: MoodCheckInStep

    private let size: CGFloat = 156

    var body: some View {
        let fill = OrbitoaColor.moodOrbColor(for: step.rawValue)
        ZStack {
            Circle()
                .fill(fill.opacity(0.22))
                .frame(width: size * 1.24, height: size * 1.24)
                .blur(radius: 18)

            Circle()
                .fill(fill)
                .frame(width: size, height: size)
                .shadow(color: fill.opacity(0.32), radius: 22, x: 0, y: 10)

            VStack(spacing: 14) {
                HStack(spacing: 30) {
                    eyeView
                    eyeView
                }
                mouthView
            }
            .offset(y: 4)
        }
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private var eyeView: some View {
        switch step {
        case .veryUnpleasant:
            Capsule()
                .fill(OrbitoaColor.cosmicLatteInk)
                .frame(width: 16, height: 6)
                .rotationEffect(.degrees(12))
        case .veryPleasant:
            MoodArcShape(curvature: -1.0)
                .stroke(OrbitoaColor.cosmicLatteInk, style: StrokeStyle(lineWidth: 4.5, lineCap: .round))
                .frame(width: 18, height: 10)
        default:
            Circle()
                .fill(OrbitoaColor.cosmicLatteInk)
                .frame(width: 13, height: 13)
        }
    }

    private var mouthView: some View {
        let curvature: CGFloat
        switch step {
        case .veryUnpleasant:
            curvature = -1.0
        case .unpleasant:
            curvature = -0.65
        case .slightlyUnpleasant:
            curvature = -0.3
        case .neutral:
            curvature = 0.0
        case .slightlyPleasant:
            curvature = 0.35
        case .pleasant:
            curvature = 0.7
        case .veryPleasant:
            curvature = 1.0
        }

        return MoodArcShape(curvature: curvature)
            .stroke(OrbitoaColor.cosmicLatteInk, style: StrokeStyle(lineWidth: 5, lineCap: .round))
            .frame(width: 44, height: 18)
    }
}

private struct MoodArcShape: Shape {
    var curvature: CGFloat

    var animatableData: CGFloat {
        get { curvature }
        set { curvature = newValue }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let midY = rect.midY
        path.move(to: CGPoint(x: rect.minX, y: midY))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX, y: midY),
            control: CGPoint(x: rect.midX, y: midY + curvature * rect.height)
        )
        return path
    }
}
