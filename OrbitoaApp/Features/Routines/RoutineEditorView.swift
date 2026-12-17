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
                VStack(alignment: .leading, spacing: OrbitoaSpacing.lg) {
                    identityCard
                    appearanceCard
                    scheduleCard
                    stepsSection
                    validationBanner
                    saveButton
                }
                .padding(OrbitoaSpacing.md)
            }
            .background(OrbitoaColor.canvas.ignoresSafeArea())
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
        VStack(alignment: .leading, spacing: OrbitoaSpacing.sm) {
            sectionHeader("DETAILS")

            TextField("Routine name", text: $draft.title)
                .font(OrbitoaTypography.cardTitle)
                .foregroundStyle(OrbitoaColor.primaryInk)
                .padding(OrbitoaSpacing.sm)
                .frame(minHeight: 44)
                .background(
                    OrbitoaColor.canvas,
                    in: RoundedRectangle(cornerRadius: OrbitoaRadius.sm, style: .continuous)
                )
                .accessibilityLabel("Routine name")

            TextField("Gentle summary (optional)", text: $draft.summary, axis: .vertical)
                .font(OrbitoaTypography.cardSubtitle)
                .foregroundStyle(OrbitoaColor.primaryInk)
                .lineLimit(2...4)
                .padding(OrbitoaSpacing.sm)
                .frame(minHeight: 44)
                .background(
                    OrbitoaColor.canvas,
                    in: RoundedRectangle(cornerRadius: OrbitoaRadius.sm, style: .continuous)
                )
                .accessibilityLabel("Routine summary")
        }
        .padding(OrbitoaSpacing.md)
        .orbitoaCardStyle()
    }

    private var appearanceCard: some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.sm) {
            sectionHeader("ICON & COLOR")

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: OrbitoaSpacing.xs) {
                    ForEach(RoutinesCatalogEngine.curatedEmojis, id: \.self) { emoji in
                        emojiButton(emoji)
                    }
                }
                .padding(.vertical, 2)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: OrbitoaSpacing.xs) {
                    ForEach(OrbitoaBadgeColor.allCases) { color in
                        colorSwatchButton(color)
                    }
                }
                .padding(.vertical, 2)
            }
        }
        .padding(OrbitoaSpacing.md)
        .orbitoaCardStyle()
    }

    private var scheduleCard: some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.sm) {
            sectionHeader("SCHEDULE")

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: OrbitoaSpacing.xs) {
                    ForEach(orderedSections) { section in
                        sectionPill(section)
                    }
                }
            }

            weekdayToggleStrip

            HStack {
                Text(RoutinesCatalogEngine.formatWeekdays(draft.weekdays))
                    .font(OrbitoaTypography.caption)
                    .foregroundStyle(OrbitoaColor.secondaryInk)
                Spacer()
                Toggle("Active", isOn: $draft.isActive)
                    .labelsHidden()
                    .tint(OrbitoaColor.periwinkleAccent)
                    .accessibilityLabel("Active routine")
            }
            .frame(minHeight: 44)
        }
        .padding(OrbitoaSpacing.md)
        .orbitoaCardStyle()
    }

    private var validationBanner: some View {
        Group {
            if let message = activeViewModel.errorMessage ?? validation.errorMessage {
                Text(message)
                    .font(OrbitoaTypography.caption)
                    .foregroundStyle(OrbitoaColor.destructive)
                    .padding(.horizontal, OrbitoaSpacing.xs)
            }
        }
    }

    private var saveButton: some View {
        OrbitoaPrimaryButton(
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
        HStack(spacing: OrbitoaSpacing.xxs) {
            ForEach(1...7, id: \.self) { weekday in
                let isSelected = draft.weekdays.contains(weekday)
                let shortName = RoutinesCatalogEngine.weekdayShortName(for: weekday) ?? ""
                Button {
                    toggleWeekday(weekday)
                } label: {
                    Text(RoutinesCatalogEngine.weekdayLetter(for: weekday))
                        .font(OrbitoaTypography.caption)
                        .fontWeight(.bold)
                        .foregroundStyle(isSelected ? OrbitoaColor.invertedInk : OrbitoaColor.primaryInk)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(
                            isSelected ? OrbitoaColor.periwinkleAccent : OrbitoaColor.lavenderSurface,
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
        VStack(alignment: .leading, spacing: OrbitoaSpacing.sm) {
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
                            .font(OrbitoaTypography.caption)
                            .fontWeight(.bold)
                    }
                    .foregroundStyle(OrbitoaColor.primaryInk)
                    .padding(.horizontal, OrbitoaSpacing.sm)
                    .frame(minHeight: 44)
                    .background(OrbitoaColor.lavenderSurface, in: Capsule())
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
            .font(OrbitoaTypography.sectionPill)
            .tracking(0.8)
            .foregroundStyle(OrbitoaColor.secondaryInk)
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
                    isSelected ? draft.badgeColor.fillColor : OrbitoaColor.canvas,
                    in: RoundedRectangle(cornerRadius: OrbitoaRadius.sm, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: OrbitoaRadius.sm, style: .continuous)
                        .strokeBorder(
                            isSelected ? OrbitoaColor.periwinkleAccent : OrbitoaColor.divider,
                            lineWidth: isSelected ? 2 : 1
                        )
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Icon \(emoji)")
        .accessibilityValue(isSelected ? "Selected" : "Not selected")
    }

    func colorSwatchButton(_ color: OrbitoaBadgeColor) -> some View {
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
                            isSelected ? OrbitoaColor.primaryInk : OrbitoaColor.divider,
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
                    .font(OrbitoaTypography.caption)
                    .fontWeight(isSelected ? .bold : .medium)
            }
            .foregroundStyle(isSelected ? OrbitoaColor.invertedInk : OrbitoaColor.primaryInk)
            .padding(.horizontal, OrbitoaSpacing.md)
            .frame(minHeight: 44)
            .background(
                isSelected ? OrbitoaColor.periwinkleAccent : OrbitoaColor.lavenderSurface,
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
