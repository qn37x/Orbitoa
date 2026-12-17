import SwiftData
import SwiftUI

/// Sheet for picking quick focus presets (`15m`, `25m`, `45m`) or an active planned task.
public struct FocusPresetSheet: View {
    @Environment(\.dismiss) private var dismiss

    public let activeTasks: [OrbitoaTask]
    public let selectedTaskID: UUID?
    public let selectedMinutes: Int
    public let onSelectPreset: (Int) -> Void
    public let onSelectTask: (OrbitoaTask) -> Void

    public init(
        activeTasks: [OrbitoaTask],
        selectedTaskID: UUID?,
        selectedMinutes: Int,
        onSelectPreset: @escaping (Int) -> Void,
        onSelectTask: @escaping (OrbitoaTask) -> Void
    ) {
        self.activeTasks = activeTasks
        self.selectedTaskID = selectedTaskID
        self.selectedMinutes = selectedMinutes
        self.onSelectPreset = onSelectPreset
        self.onSelectTask = onSelectTask
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: OrbitoaSpacing.lg) {
                    quickPresetsSection
                    activeTasksSection
                }
                .padding(OrbitoaSpacing.md)
            }
            .background(OrbitoaColor.canvas)
            .navigationTitle("Focus Session")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                    .font(OrbitoaTypography.ctaLabel)
                }
            }
        }
    }

    private var quickPresetsSection: some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.sm) {
            Text("QUICK PRESETS")
                .font(OrbitoaTypography.sectionPill)
                .tracking(0.8)
                .foregroundStyle(OrbitoaColor.secondaryInk)

            HStack(spacing: OrbitoaSpacing.sm) {
                ForEach(FocusTimerEngine.quickPresetMinutes, id: \.self) { minutes in
                    presetChip(minutes: minutes)
                }
            }
        }
    }

    private func presetChip(minutes: Int) -> some View {
        let isSelected = selectedTaskID == nil && selectedMinutes == minutes
        return Button {
            onSelectPreset(minutes)
            dismiss()
        } label: {
            Text("\(minutes)m")
                .font(OrbitoaTypography.ctaLabel)
                .foregroundStyle(isSelected ? OrbitoaColor.invertedInk : OrbitoaColor.primaryInk)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(
                    Capsule()
                        .fill(isSelected ? OrbitoaColor.periwinkleAccent : OrbitoaColor.lavenderSurface)
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(minutes) minute quick focus")
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }

    private var activeTasksSection: some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.sm) {
            Text("ACTIVE TASKS")
                .font(OrbitoaTypography.sectionPill)
                .tracking(0.8)
                .foregroundStyle(OrbitoaColor.secondaryInk)

            if activeTasks.isEmpty {
                Text("All planned tasks are complete. Choose a quick preset above to begin.")
                    .font(OrbitoaTypography.cardSubtitle)
                    .foregroundStyle(OrbitoaColor.secondaryInk)
                    .padding(OrbitoaSpacing.md)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .orbitoaCardStyle()
            } else {
                ForEach(activeTasks) { task in
                    taskRow(for: task)
                }
            }
        }
    }

    private func taskRow(for task: OrbitoaTask) -> some View {
        let isSelected = selectedTaskID == task.id
        return Button {
            onSelectTask(task)
            dismiss()
        } label: {
            HStack(spacing: OrbitoaSpacing.md) {
                OrbitoaIconBadge(icon: task.emoji, color: task.badgeColor, size: 44)

                VStack(alignment: .leading, spacing: OrbitoaSpacing.xxs) {
                    Text(task.title)
                        .font(OrbitoaTypography.cardTitle)
                        .foregroundStyle(OrbitoaColor.primaryInk)

                    Text(task.formattedDuration)
                        .font(OrbitoaTypography.caption)
                        .foregroundStyle(OrbitoaColor.secondaryInk)
                }

                Spacer(minLength: OrbitoaSpacing.xs)

                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 20))
                        .foregroundStyle(OrbitoaColor.periwinkleAccent)
                        .accessibilityHidden(true)
                }
            }
            .padding(OrbitoaSpacing.sm)
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: OrbitoaRadius.card, style: .continuous)
                    .fill(isSelected ? OrbitoaColor.lavenderSurface : OrbitoaColor.elevatedSurface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: OrbitoaRadius.card, style: .continuous)
                    .strokeBorder(
                        isSelected ? OrbitoaColor.periwinkleAccent : OrbitoaColor.divider,
                        lineWidth: isSelected ? 1.5 : 1
                    )
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(task.title), \(task.formattedDuration)")
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
        .accessibilityHint("Loads this task into the focus timer")
    }
}
