import SwiftUI

/// Modal check-in sheet for logging a `MoodReflection` with mood, energy (1-5), and note.
public struct ProgressMoodSheetView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var selectedMood: MoodKind
    @State private var energyValue: Double
    @State private var note: String

    public let onSave: (MoodKind, Int, String) -> Void
    public let onCancel: () -> Void

    private let gridColumns = [
        GridItem(.flexible(), spacing: TiimoSpacing.sm),
        GridItem(.flexible(), spacing: TiimoSpacing.sm),
        GridItem(.flexible(), spacing: TiimoSpacing.sm)
    ]

    public init(
        initialMood: MoodKind = .calm,
        onSave: @escaping (MoodKind, Int, String) -> Void,
        onCancel: @escaping () -> Void = {}
    ) {
        _selectedMood = State(initialValue: initialMood)
        _energyValue = State(initialValue: Double(initialMood.energyScore))
        _note = State(initialValue: "")
        self.onSave = onSave
        self.onCancel = onCancel
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: TiimoSpacing.lg) {
                    headerSection
                    moodGridSection
                    energySection
                    noteSection
                    saveButtonSection
                }
                .padding(TiimoSpacing.md)
            }
            .background(TiimoColor.canvas.ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        onCancel()
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(.subheadline, weight: .semibold))
                            .foregroundStyle(TiimoColor.primaryInk)
                            .frame(width: 44, height: 44)
                            .background(TiimoColor.elevatedSurface, in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Close mood check-in")
                }
            }
        }
    }

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: TiimoSpacing.xxs) {
            Text("MOOD CHECK-IN")
                .font(TiimoTypography.sectionPill)
                .tracking(0.8)
                .foregroundStyle(TiimoColor.periwinkleAccent)

            Text("How are you feeling?")
                .font(TiimoTypography.displayTitle)
                .foregroundStyle(TiimoColor.primaryInk)

            Text("Every feeling is welcome here. Logging check-ins gently grows Mindful Week.")
                .font(TiimoTypography.cardSubtitle)
                .foregroundStyle(TiimoColor.secondaryInk)
        }
    }

    private var moodGridSection: some View {
        LazyVGrid(columns: gridColumns, spacing: TiimoSpacing.sm) {
            ForEach(MoodKind.allCases) { mood in
                moodCard(for: mood)
            }
        }
    }

    private func moodCard(for mood: MoodKind) -> some View {
        let isSelected = selectedMood == mood
        let shape = RoundedRectangle(cornerRadius: TiimoRadius.card, style: .continuous)

        return Button {
            selectedMood = mood
            energyValue = Double(mood.energyScore)
        } label: {
            VStack(spacing: TiimoSpacing.xs) {
                Text(mood.emoji)
                    .font(.system(size: 30))
                    .accessibilityHidden(true)

                Text(mood.displayName)
                    .font(TiimoTypography.caption)
                    .fontWeight(isSelected ? .bold : .medium)
                    .foregroundStyle(isSelected ? mood.badgeColor.foregroundColor : TiimoColor.primaryInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .frame(maxWidth: .infinity, minHeight: 88)
            .padding(.horizontal, TiimoSpacing.xs)
            .background(
                isSelected ? mood.badgeColor.fillColor : TiimoColor.elevatedSurface,
                in: shape
            )
            .overlay(
                shape.strokeBorder(
                    isSelected ? TiimoColor.periwinkleAccent : TiimoColor.divider,
                    lineWidth: isSelected ? 2 : 1
                )
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(mood.displayName) mood")
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
        .accessibilityHint("Selects \(mood.displayName) and suggests energy level \(mood.energyScore)")
    }

    private var energySection: some View {
        let level = Int(energyValue.rounded())
        return VStack(alignment: .leading, spacing: TiimoSpacing.sm) {
            HStack {
                Text("Energy level")
                    .font(TiimoTypography.cardTitle)
                    .foregroundStyle(TiimoColor.primaryInk)

                Spacer()

                Text("\(level) / 5")
                    .font(TiimoTypography.sectionPill)
                    .foregroundStyle(TiimoColor.periwinkleAccent)
                    .padding(.horizontal, TiimoSpacing.sm)
                    .padding(.vertical, TiimoSpacing.xxs)
                    .background(TiimoColor.lavenderSurface, in: Capsule())
            }

            Slider(value: $energyValue, in: 1...5, step: 1)
                .tint(TiimoColor.periwinkleAccent)
                .accessibilityLabel("Energy level")
                .accessibilityValue("\(level) out of 5")

            HStack {
                Text("Low battery")
                    .font(TiimoTypography.caption)
                    .foregroundStyle(TiimoColor.secondaryInk)
                Spacer()
                Text("Fully charged")
                    .font(TiimoTypography.caption)
                    .foregroundStyle(TiimoColor.secondaryInk)
            }
        }
        .padding(TiimoSpacing.md)
        .tiimoCardStyle()
    }

    private var noteSection: some View {
        VStack(alignment: .leading, spacing: TiimoSpacing.xs) {
            Text("Gentle note (optional)")
                .font(TiimoTypography.cardTitle)
                .foregroundStyle(TiimoColor.primaryInk)

            TextField("What helped or felt heavy today?", text: $note, axis: .vertical)
                .font(TiimoTypography.cardSubtitle)
                .foregroundStyle(TiimoColor.primaryInk)
                .lineLimit(3...5)
                .padding(TiimoSpacing.sm)
                .background(
                    TiimoColor.canvas,
                    in: RoundedRectangle(cornerRadius: TiimoRadius.sm, style: .continuous)
                )
                .accessibilityLabel("Reflection note")
        }
        .padding(TiimoSpacing.md)
        .tiimoCardStyle()
    }

    private var saveButtonSection: some View {
        let clampedEnergy = min(max(Int(energyValue.rounded()), 1), 5)
        return TiimoPrimaryButton(
            title: "Save reflection",
            trailingSystemImage: "checkmark"
        ) {
            onSave(selectedMood, clampedEnergy, note)
            dismiss()
        }
    }
}
