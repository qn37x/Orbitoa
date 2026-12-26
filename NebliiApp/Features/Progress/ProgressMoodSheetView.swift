import SwiftUI

/// Seven-step valence scale for the full-bleed Celestial Mood Check-In flow.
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

    public var phaseSubtitle: String {
        switch self {
        case .veryUnpleasant:
            return "Deep Eclipse"
        case .unpleasant:
            return "Waning Shadow"
        case .slightlyUnpleasant:
            return "Low Orbit"
        case .neutral:
            return "Balanced Orbit"
        case .slightlyPleasant:
            return "Rising Glow"
        case .pleasant:
            return "Radiant Orbit"
        case .veryPleasant:
            return "Full Solar Flare"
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

/// Full-bleed 7-step Celestial Mood Check-In modal sheet adapting smoothly to Dark and Light Mode.
public struct ProgressMoodSheetView: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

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

    private var isDarkMode: Bool {
        colorScheme == .dark
    }

    public var body: some View {
        ZStack {
            LinearGradient(
                colors: NebliiColor.moodCanvasColors(for: currentStep.rawValue, colorScheme: colorScheme),
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.28), value: currentStep)

            VStack(spacing: 0) {
                topBar
                    .padding(.horizontal, NebliiSpacing.md)
                    .padding(.top, NebliiSpacing.md)

                Spacer(minLength: NebliiSpacing.md)

                Text("How did you feel overall today?")
                    .font(NebliiTypography.sheetHeadline)
                    .foregroundStyle(NebliiColor.primaryInk)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, NebliiSpacing.lg)

                Spacer(minLength: NebliiSpacing.md)

                CelestialMoodOrbView(step: currentStep, size: 176)
                    .animation(reduceMotion ? nil : .spring(duration: 0.34), value: currentStep)

                Spacer(minLength: NebliiSpacing.sm)

                VStack(spacing: 4) {
                    Text(currentStep.title)
                        .font(NebliiTypography.moodValueLabel)
                        .foregroundStyle(NebliiColor.primaryInk)
                        .contentTransition(.numericText())

                    Text(currentStep.phaseSubtitle)
                        .font(NebliiTypography.caption)
                        .foregroundStyle(NebliiColor.secondaryInk)
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel("Selected mood: \(currentStep.title), \(currentStep.phaseSubtitle)")

                sliderSection
                    .padding(.horizontal, NebliiSpacing.xl)
                    .padding(.top, NebliiSpacing.lg)

                Spacer(minLength: NebliiSpacing.lg)

                doneButton
                    .padding(.horizontal, NebliiSpacing.md)
                    .padding(.bottom, NebliiSpacing.lg)
            }
        }
        .onChange(of: currentStep) { _, _ in
            NebliiHaptics.selection()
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
                    .foregroundStyle(NebliiColor.primaryInk)
                    .frame(width: 40, height: 40)
                    .background(reduceTransparency ? NebliiColor.oledElevated : .clear, in: Circle())
                    .glassEffect(reduceTransparency ? .identity : .regular.interactive(), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Dismiss mood check-in")
        }
    }

    private var sliderSection: some View {
        let accentColor = isDarkMode ? NebliiColor.cosmicLatte : NebliiColor.primaryInk

        return VStack(spacing: NebliiSpacing.sm) {
            Slider(value: $sliderValue, in: 1...7, step: 1)
                .tint(accentColor)
                .accessibilityLabel("Mood scale")
                .accessibilityValue("\(currentStep.title), step \(currentStep.rawValue) of 7")

            ZStack {
                Rectangle()
                    .fill(NebliiColor.primaryInk.opacity(isDarkMode ? 0.16 : 0.14))
                    .frame(height: 1.5)
                    .padding(.horizontal, 10)

                HStack {
                    ForEach(MoodCheckInStep.allCases) { step in
                        let isActive = step == currentStep
                        let isPassed = step.rawValue <= currentStep.rawValue
                        ZStack {
                            if isActive {
                                Circle()
                                    .stroke(accentColor.opacity(0.45), lineWidth: 2)
                                    .frame(width: 15, height: 15)
                            }
                            Circle()
                                .fill(isPassed ? accentColor : NebliiColor.primaryInk.opacity(0.24))
                                .frame(width: isActive ? 9 : 6, height: isActive ? 9 : 6)
                        }
                        .frame(width: 16, height: 16)
                        if step.rawValue < 7 {
                            Spacer()
                        }
                    }
                }
                .padding(.horizontal, 2)
            }

            HStack {
                Text("Very Unpleasant")
                    .font(NebliiTypography.microLabel)
                    .foregroundStyle(NebliiColor.secondaryInk)
                Spacer()
                Text("Very Pleasant")
                    .font(NebliiTypography.microLabel)
                    .foregroundStyle(NebliiColor.secondaryInk)
            }
        }
    }

    private var doneButton: some View {
        let fill = isDarkMode ? NebliiColor.cosmicLatte : NebliiColor.hex("#2C2824")
        let labelInk = isDarkMode ? NebliiColor.cosmicLatteInk : NebliiColor.cosmicLatte

        return Button {
            onSave(currentStep.mappedMoodKind, currentStep.mappedEnergyLevel, currentStep.title)
            dismiss()
        } label: {
            Text("Done")
                .font(NebliiTypography.ctaLabel)
                .foregroundStyle(labelInk)
                .frame(maxWidth: .infinity, minHeight: 54)
                .background(fill, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Save mood check-in")
    }
}
