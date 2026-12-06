import SwiftData
import SwiftUI

/// Custom routine builder and editor supporting cadence, visual identity, and ordered steps.
public struct RoutineEditorView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var fallbackViewModel = RoutinesViewModel()
    @State private var draft: RoutineEditorDraft

    private let existingRoutine: RoutineTemplate?
    private let injectedViewModel: RoutinesViewModel?
    private let onSaved: ((RoutineTemplate) -> Void)?

    public init(
        existingRoutine: RoutineTemplate? = nil,
        viewModel: RoutinesViewModel? = nil,
        onSaved: ((RoutineTemplate) -> Void)? = nil
    ) {
        self.existingRoutine = existingRoutine
        self.injectedViewModel = viewModel
        self.onSaved = onSaved
        let initialDraft = existingRoutine.map { RoutineEditorDraft(routine: $0) } ?? RoutineEditorDraft()
        _draft = State(initialValue: initialDraft)
    }

    private var activeViewModel: RoutinesViewModel {
        injectedViewModel ?? fallbackViewModel
    }

    private var validation: RoutineDraftValidationResult {
        RoutinesCatalogEngine.validateRoutineDraft(draft)
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: TiimoSpacing.lg) {
                    identityCard
                    appearanceCard
                    scheduleCard
                    stepsSection
                    validationBanner
                    saveButton
                }
                .padding(TiimoSpacing.md)
            }
            .background(TiimoColor.canvas.ignoresSafeArea())
            .navigationTitle(existingRoutine == nil ? "New Routine" : "Customize Routine")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        activeViewModel.errorMessage = nil
                        dismiss()
                    }
                }
            }
        }
    }

    private var identityCard: some View {
        VStack(alignment: .leading, spacing: TiimoSpacing.sm) {
            sectionHeader("DETAILS")

            TextField("Routine name", text: $draft.title)
                .font(TiimoTypography.cardTitle)
                .foregroundStyle(TiimoColor.primaryInk)
                .padding(TiimoSpacing.sm)
                .frame(minHeight: 44)
                .background(
                    TiimoColor.canvas,
                    in: RoundedRectangle(cornerRadius: TiimoRadius.sm, style: .continuous)
                )
                .accessibilityLabel("Routine name")

            TextField("Gentle summary (optional)", text: $draft.summary, axis: .vertical)
                .font(TiimoTypography.cardSubtitle)
                .foregroundStyle(TiimoColor.primaryInk)
                .lineLimit(2...4)
                .padding(TiimoSpacing.sm)
                .frame(minHeight: 44)
                .background(
                    TiimoColor.canvas,
                    in: RoundedRectangle(cornerRadius: TiimoRadius.sm, style: .continuous)
                )
                .accessibilityLabel("Routine summary")
        }
        .padding(TiimoSpacing.md)
        .tiimoCardStyle()
    }

    private var appearanceCard: some View {
        VStack(alignment: .leading, spacing: TiimoSpacing.sm) {
            sectionHeader("ICON & COLOR")

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: TiimoSpacing.xs) {
                    ForEach(RoutinesCatalogEngine.curatedEmojis, id: \.self) { emoji in
                        emojiButton(emoji)
                    }
                }
                .padding(.vertical, 2)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: TiimoSpacing.xs) {
                    ForEach(TiimoBadgeColor.allCases) { color in
                        colorSwatchButton(color)
                    }
                }
                .padding(.vertical, 2)
            }
        }
        .padding(TiimoSpacing.md)
        .tiimoCardStyle()
    }

    private var scheduleCard: some View {
        VStack(alignment: .leading, spacing: TiimoSpacing.sm) {
            sectionHeader("SCHEDULE")

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: TiimoSpacing.xs) {
                    ForEach(orderedSections) { section in
                        sectionPill(section)
                    }
                }
            }

            weekdayToggleStrip

            HStack {
                Text(RoutinesCatalogEngine.formatWeekdays(draft.weekdays))
                    .font(TiimoTypography.caption)
                    .foregroundStyle(TiimoColor.secondaryInk)
                Spacer()
                Toggle("Active", isOn: $draft.isActive)
                    .labelsHidden()
                    .tint(TiimoColor.periwinkleAccent)
                    .accessibilityLabel("Active routine")
            }
            .frame(minHeight: 44)
        }
        .padding(TiimoSpacing.md)
        .tiimoCardStyle()
    }

    private var validationBanner: some View {
        Group {
            if let message = activeViewModel.errorMessage ?? validation.errorMessage {
                Text(message)
                    .font(TiimoTypography.caption)
                    .foregroundStyle(TiimoColor.destructive)
                    .padding(.horizontal, TiimoSpacing.xs)
            }
        }
    }

    private var saveButton: some View {
        TiimoPrimaryButton(
            title: existingRoutine == nil ? "Create Routine" : "Save Changes",
            trailingSystemImage: "checkmark",
            isEnabled: validation.isValid
        ) {
            if let saved = activeViewModel.saveRoutine(
                draft: draft,
                updating: existingRoutine,
                in: modelContext
            ) {
                onSaved?(saved)
                dismiss()
            }
        }
    }

    private var orderedSections: [TimeOfDaySection] {
        [.morning, .day, .evening, .anytime]
    }
}

private extension RoutineEditorView {
    var weekdayToggleStrip: some View {
        HStack(spacing: TiimoSpacing.xxs) {
            ForEach(1...7, id: \.self) { weekday in
                let isSelected = draft.weekdays.contains(weekday)
                let shortName = RoutinesCatalogEngine.weekdayShortName(for: weekday) ?? ""
                Button {
                    toggleWeekday(weekday)
                } label: {
                    Text(RoutinesCatalogEngine.weekdayLetter(for: weekday))
                        .font(TiimoTypography.caption)
                        .fontWeight(.bold)
                        .foregroundStyle(isSelected ? TiimoColor.invertedInk : TiimoColor.primaryInk)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(
                            isSelected ? TiimoColor.periwinkleAccent : TiimoColor.lavenderSurface,
                            in: Circle()
                        )
                }
                .buttonStyle(.plain)
                .accessibilityLabel(shortName)
                .accessibilityValue(isSelected ? "Selected" : "Not selected")
            }
        }
    }

    var stepsSection: some View {
        VStack(alignment: .leading, spacing: TiimoSpacing.sm) {
            HStack {
                sectionHeader("STEPS · \(RoutinesCatalogEngine.formatDuration(draft.totalDurationMinutes)) TOTAL")
                Spacer()
                Button {
                    addStep()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "plus")
                            .font(.caption.weight(.bold))
                            .accessibilityHidden(true)
                        Text("Add Step")
                            .font(TiimoTypography.caption)
                            .fontWeight(.bold)
                    }
                    .foregroundStyle(TiimoColor.primaryInk)
                    .padding(.horizontal, TiimoSpacing.sm)
                    .frame(minHeight: 44)
                    .background(TiimoColor.lavenderSurface, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Add step")
            }

            ForEach($draft.steps) { $step in
                let index = draft.steps.firstIndex(where: { $0.id == step.id }) ?? 0
                RoutineStepEditorRowView(
                    step: $step,
                    stepNumber: index + 1,
                    badgeColor: draft.badgeColor,
                    canMoveUp: index > 0,
                    canMoveDown: index < draft.steps.count - 1,
                    canDelete: draft.steps.count > 1,
                    onMoveUp: { moveStep(from: index, offset: -1) },
                    onMoveDown: { moveStep(from: index, offset: 1) },
                    onDelete: { deleteStep(at: index) }
                )
            }
        }
    }
    func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(TiimoTypography.sectionPill)
            .tracking(0.8)
            .foregroundStyle(TiimoColor.secondaryInk)
    }

    func emojiButton(_ emoji: String) -> some View {
        let isSelected = draft.emoji == emoji
        return Button {
            draft.emoji = emoji
        } label: {
            Text(emoji)
                .font(.title3)
                .frame(width: 44, height: 44)
                .background(
                    isSelected ? draft.badgeColor.fillColor : TiimoColor.canvas,
                    in: RoundedRectangle(cornerRadius: TiimoRadius.sm, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: TiimoRadius.sm, style: .continuous)
                        .strokeBorder(
                            isSelected ? TiimoColor.periwinkleAccent : TiimoColor.divider,
                            lineWidth: isSelected ? 2 : 1
                        )
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Icon \(emoji)")
        .accessibilityValue(isSelected ? "Selected" : "Not selected")
    }

    func colorSwatchButton(_ color: TiimoBadgeColor) -> some View {
        let isSelected = draft.badgeColor == color
        return Button {
            draft.badgeColor = color
        } label: {
            Circle()
                .fill(color.fillColor)
                .frame(width: 36, height: 36)
                .overlay(
                    Circle()
                        .strokeBorder(
                            isSelected ? TiimoColor.primaryInk : TiimoColor.divider,
                            lineWidth: isSelected ? 2.5 : 1
                        )
                )
                .frame(width: 44, height: 44)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(color.displayName) badge color")
        .accessibilityValue(isSelected ? "Selected" : "Not selected")
    }

    func sectionPill(_ section: TimeOfDaySection) -> some View {
        let isSelected = draft.section == section
        return Button {
            draft.section = section
        } label: {
            HStack(spacing: 6) {
                Image(systemName: section.systemImage)
                    .font(.caption.weight(.semibold))
                    .accessibilityHidden(true)
                Text(section.displayTitle.capitalized)
                    .font(TiimoTypography.caption)
                    .fontWeight(isSelected ? .bold : .medium)
            }
            .foregroundStyle(isSelected ? TiimoColor.invertedInk : TiimoColor.primaryInk)
            .padding(.horizontal, TiimoSpacing.md)
            .frame(minHeight: 44)
            .background(
                isSelected ? TiimoColor.periwinkleAccent : TiimoColor.lavenderSurface,
                in: Capsule()
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(section.displayTitle.capitalized) section")
        .accessibilityValue(isSelected ? "Selected" : "Not selected")
    }

    func toggleWeekday(_ weekday: Int) {
        if let existingIndex = draft.weekdays.firstIndex(of: weekday) {
            draft.weekdays.remove(at: existingIndex)
        } else {
            draft.weekdays.append(weekday)
            draft.weekdays = RoutinesCatalogEngine.sanitizeWeekdays(draft.weekdays)
        }
    }

    func addStep() {
        let newStep = RoutineStepDraft(title: "", emoji: "🔹", durationMinutes: 5)
        if reduceMotion {
            draft.steps.append(newStep)
        } else {
            withAnimation(.snappy(duration: 0.2)) {
                draft.steps.append(newStep)
            }
        }
    }

    func moveStep(from index: Int, offset: Int) {
        let destination = index + offset
        guard draft.steps.indices.contains(index), draft.steps.indices.contains(destination) else {
            return
        }
        if reduceMotion {
            draft.steps.swapAt(index, destination)
        } else {
            withAnimation(.snappy(duration: 0.2)) {
                draft.steps.swapAt(index, destination)
            }
        }
    }

    func deleteStep(at index: Int) {
        guard draft.steps.count > 1, draft.steps.indices.contains(index) else {
            return
        }
        if reduceMotion {
            draft.steps.remove(at: index)
        } else {
            withAnimation(.snappy(duration: 0.2)) {
                draft.steps.remove(at: index)
            }
        }
    }
}