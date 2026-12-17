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
        GridItem(.flexible(), spacing: OrbitoaSpacing.sm),
        GridItem(.flexible(), spacing: OrbitoaSpacing.sm),
        GridItem(.flexible(), spacing: OrbitoaSpacing.sm)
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
                VStack(alignment: .leading, spacing: OrbitoaSpacing.lg) {
                    headerSection
                    moodGridSection
                    energySection
                    noteSection
                    saveButtonSection
                }
                .padding(OrbitoaSpacing.md)
            }
            .background(OrbitoaColor.canvas.ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        onCancel()
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(.subheadline, weight: .semibold))
                            .foregroundStyle(OrbitoaColor.primaryInk)
                            .frame(width: 44, height: 44)
                            .background(OrbitoaColor.elevatedSurface, in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Close mood check-in")
                }
            }
        }
    }

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.xxs) {
            Text("MOOD CHECK-IN")
                .font(OrbitoaTypography.sectionPill)
                .tracking(0.8)
                .foregroundStyle(OrbitoaColor.periwinkleAccent)

            Text("How are you feeling?")
                .font(OrbitoaTypography.displayTitle)
                .foregroundStyle(OrbitoaColor.primaryInk)

            Text("Every feeling is welcome here. Logging check-ins gently grows Mindful Week.")
                .font(OrbitoaTypography.cardSubtitle)
                .foregroundStyle(OrbitoaColor.secondaryInk)
        }
    }

    private var moodGridSection: some View {
        LazyVGrid(columns: gridColumns, spacing: OrbitoaSpacing.sm) {
            ForEach(MoodKind.allCases) { mood in
                moodCard(for: mood)
            }
        }
    }

    private func moodCard(for mood: MoodKind) -> some View {
        let isSelected = selectedMood == mood
        let shape = RoundedRectangle(cornerRadius: OrbitoaRadius.card, style: .continuous)

        return Button {
            selectedMood = mood
            energyValue = Double(mood.energyScore)
        } label: {
            VStack(spacing: OrbitoaSpacing.xs) {
                Text(mood.emoji)
                    .font(.system(size: 30))
                    .accessibilityHidden(true)

                Text(mood.displayName)
                    .font(OrbitoaTypography.caption)
                    .fontWeight(isSelected ? .bold : .medium)
                    .foregroundStyle(isSelected ? mood.badgeColor.foregroundColor : OrbitoaColor.primaryInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .frame(maxWidth: .infinity, minHeight: 88)
            .padding(.horizontal, OrbitoaSpacing.xs)
            .background(
                isSelected ? mood.badgeColor.fillColor : OrbitoaColor.elevatedSurface,
                in: shape
            )
            .overlay(
                shape.strokeBorder(
                    isSelected ? OrbitoaColor.periwinkleAccent : OrbitoaColor.divider,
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
        return VStack(alignment: .leading, spacing: OrbitoaSpacing.sm) {
            HStack {
                Text("Energy level")
                    .font(OrbitoaTypography.cardTitle)
                    .foregroundStyle(OrbitoaColor.primaryInk)

                Spacer()

                Text("\(level) / 5")
                    .font(OrbitoaTypography.sectionPill)
                    .foregroundStyle(OrbitoaColor.periwinkleAccent)
                    .padding(.horizontal, OrbitoaSpacing.sm)
                    .padding(.vertical, OrbitoaSpacing.xxs)
                    .background(OrbitoaColor.lavenderSurface, in: Capsule())
            }

            Slider(value: $energyValue, in: 1...5, step: 1)
                .tint(OrbitoaColor.periwinkleAccent)
                .accessibilityLabel("Energy level")
                .accessibilityValue("\(level) out of 5")

            HStack {
                Text("Low battery")
                    .font(OrbitoaTypography.caption)
                    .foregroundStyle(OrbitoaColor.secondaryInk)
                Spacer()
                Text("Fully charged")
                    .font(OrbitoaTypography.caption)
                    .foregroundStyle(OrbitoaColor.secondaryInk)
            }
        }
        .padding(OrbitoaSpacing.md)
        .orbitoaCardStyle()
    }

    private var noteSection: some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.xs) {
            Text("Gentle note (optional)")
                .font(OrbitoaTypography.cardTitle)
                .foregroundStyle(OrbitoaColor.primaryInk)

            TextField("What helped or felt heavy today?", text: $note, axis: .vertical)
                .font(OrbitoaTypography.cardSubtitle)
                .foregroundStyle(OrbitoaColor.primaryInk)
                .lineLimit(3...5)
                .padding(OrbitoaSpacing.sm)
                .background(
                    OrbitoaColor.canvas,
                    in: RoundedRectangle(cornerRadius: OrbitoaRadius.sm, style: .continuous)
                )
                .accessibilityLabel("Reflection note")
        }
        .padding(OrbitoaSpacing.md)
        .orbitoaCardStyle()
    }

    private var saveButtonSection: some View {
        let clampedEnergy = min(max(Int(energyValue.rounded()), 1), 5)
        return OrbitoaPrimaryButton(
            title: "Save reflection",
            trailingSystemImage: "checkmark"
        ) {
            onSave(selectedMood, clampedEnergy, note)
            dismiss()
        }
    }
}
