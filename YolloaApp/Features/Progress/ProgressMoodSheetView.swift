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
        GridItem(.flexible(), spacing: YolloaSpacing.sm),
        GridItem(.flexible(), spacing: YolloaSpacing.sm),
        GridItem(.flexible(), spacing: YolloaSpacing.sm)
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
                VStack(alignment: .leading, spacing: YolloaSpacing.lg) {
                    headerSection
                    moodGridSection
                    energySection
                    noteSection
                    saveButtonSection
                }
                .padding(YolloaSpacing.md)
            }
            .background(YolloaColor.canvas.ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        onCancel()
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(.subheadline, weight: .semibold))
                            .foregroundStyle(YolloaColor.primaryInk)
                            .frame(width: 44, height: 44)
                            .background(YolloaColor.elevatedSurface, in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Close mood check-in")
                }
            }
        }
    }

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: YolloaSpacing.xxs) {
            Text("MOOD CHECK-IN")
                .font(YolloaTypography.sectionPill)
                .tracking(0.8)
                .foregroundStyle(YolloaColor.periwinkleAccent)

            Text("How are you feeling?")
                .font(YolloaTypography.displayTitle)
                .foregroundStyle(YolloaColor.primaryInk)

            Text("Every feeling is welcome here. Logging check-ins gently grows Mindful Week.")
                .font(YolloaTypography.cardSubtitle)
                .foregroundStyle(YolloaColor.secondaryInk)
        }
    }

    private var moodGridSection: some View {
        LazyVGrid(columns: gridColumns, spacing: YolloaSpacing.sm) {
            ForEach(MoodKind.allCases) { mood in
                moodCard(for: mood)
            }
        }
    }

    private func moodCard(for mood: MoodKind) -> some View {
        let isSelected = selectedMood == mood
        let shape = RoundedRectangle(cornerRadius: YolloaRadius.card, style: .continuous)

        return Button {
            selectedMood = mood
            energyValue = Double(mood.energyScore)
        } label: {
            VStack(spacing: YolloaSpacing.xs) {
                Text(mood.emoji)
                    .font(.system(size: 30))
                    .accessibilityHidden(true)

                Text(mood.displayName)
                    .font(YolloaTypography.caption)
                    .fontWeight(isSelected ? .bold : .medium)
                    .foregroundStyle(isSelected ? mood.badgeColor.foregroundColor : YolloaColor.primaryInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .frame(maxWidth: .infinity, minHeight: 88)
            .padding(.horizontal, YolloaSpacing.xs)
            .background(
                isSelected ? mood.badgeColor.fillColor : YolloaColor.elevatedSurface,
                in: shape
            )
            .overlay(
                shape.strokeBorder(
                    isSelected ? YolloaColor.periwinkleAccent : YolloaColor.divider,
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
        return VStack(alignment: .leading, spacing: YolloaSpacing.sm) {
            HStack {
                Text("Energy level")
                    .font(YolloaTypography.cardTitle)
                    .foregroundStyle(YolloaColor.primaryInk)

                Spacer()

                Text("\(level) / 5")
                    .font(YolloaTypography.sectionPill)
                    .foregroundStyle(YolloaColor.periwinkleAccent)
                    .padding(.horizontal, YolloaSpacing.sm)
                    .padding(.vertical, YolloaSpacing.xxs)
                    .background(YolloaColor.lavenderSurface, in: Capsule())
            }

            Slider(value: $energyValue, in: 1...5, step: 1)
                .tint(YolloaColor.periwinkleAccent)
                .accessibilityLabel("Energy level")
                .accessibilityValue("\(level) out of 5")

            HStack {
                Text("Low battery")
                    .font(YolloaTypography.caption)
                    .foregroundStyle(YolloaColor.secondaryInk)
                Spacer()
                Text("Fully charged")
                    .font(YolloaTypography.caption)
                    .foregroundStyle(YolloaColor.secondaryInk)
            }
        }
        .padding(YolloaSpacing.md)
        .yolloaCardStyle()
    }

    private var noteSection: some View {
        VStack(alignment: .leading, spacing: YolloaSpacing.xs) {
            Text("Gentle note (optional)")
                .font(YolloaTypography.cardTitle)
                .foregroundStyle(YolloaColor.primaryInk)

            TextField("What helped or felt heavy today?", text: $note, axis: .vertical)
                .font(YolloaTypography.cardSubtitle)
                .foregroundStyle(YolloaColor.primaryInk)
                .lineLimit(3...5)
                .padding(YolloaSpacing.sm)
                .background(
                    YolloaColor.canvas,
                    in: RoundedRectangle(cornerRadius: YolloaRadius.sm, style: .continuous)
                )
                .accessibilityLabel("Reflection note")
        }
        .padding(YolloaSpacing.md)
        .yolloaCardStyle()
    }

    private var saveButtonSection: some View {
        let clampedEnergy = min(max(Int(energyValue.rounded()), 1), 5)
        return YolloaPrimaryButton(
            title: "Save reflection",
            trailingSystemImage: "checkmark"
        ) {
            onSave(selectedMood, clampedEnergy, note)
            dismiss()
        }
    }
}
