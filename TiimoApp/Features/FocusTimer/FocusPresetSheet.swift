import SwiftData
import SwiftUI

/// Sheet for picking quick focus presets (`15m`, `25m`, `45m`) or an active planned task.
public struct FocusPresetSheet: View {
    @Environment(\.dismiss) private var dismiss

    public let activeTasks: [TiimoTask]
    public let selectedTaskID: UUID?
    public let selectedMinutes: Int
    public let onSelectPreset: (Int) -> Void
    public let onSelectTask: (TiimoTask) -> Void

    public init(
        activeTasks: [TiimoTask],
        selectedTaskID: UUID?,
        selectedMinutes: Int,
        onSelectPreset: @escaping (Int) -> Void,
        onSelectTask: @escaping (TiimoTask) -> Void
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
                VStack(alignment: .leading, spacing: TiimoSpacing.lg) {
                    quickPresetsSection
                    activeTasksSection
                }
                .padding(TiimoSpacing.md)
            }
            .background(TiimoColor.canvas)
            .navigationTitle("Focus Session")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                    .font(TiimoTypography.ctaLabel)
                }
            }
        }
    }

    private var quickPresetsSection: some View {
        VStack(alignment: .leading, spacing: TiimoSpacing.sm) {
            Text("QUICK PRESETS")
                .font(TiimoTypography.sectionPill)
                .tracking(0.8)
                .foregroundStyle(TiimoColor.secondaryInk)

            HStack(spacing: TiimoSpacing.sm) {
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
                .font(TiimoTypography.ctaLabel)
                .foregroundStyle(isSelected ? TiimoColor.invertedInk : TiimoColor.primaryInk)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(
                    Capsule()
                        .fill(isSelected ? TiimoColor.periwinkleAccent : TiimoColor.lavenderSurface)
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(minutes) minute quick focus")
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }

    private var activeTasksSection: some View {
        VStack(alignment: .leading, spacing: TiimoSpacing.sm) {
            Text("ACTIVE TASKS")
                .font(TiimoTypography.sectionPill)
                .tracking(0.8)
                .foregroundStyle(TiimoColor.secondaryInk)

            if activeTasks.isEmpty {
                Text("All planned tasks are complete. Choose a quick preset above to begin.")
                    .font(TiimoTypography.cardSubtitle)
                    .foregroundStyle(TiimoColor.secondaryInk)
                    .padding(TiimoSpacing.md)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .tiimoCardStyle()
            } else {
                ForEach(activeTasks) { task in
                    taskRow(for: task)
                }
            }
        }
    }

    private func taskRow(for task: TiimoTask) -> some View {
        let isSelected = selectedTaskID == task.id
        return Button {
            onSelectTask(task)
            dismiss()
        } label: {
            HStack(spacing: TiimoSpacing.md) {
                TiimoIconBadge(icon: task.emoji, color: task.badgeColor, size: 44)

                VStack(alignment: .leading, spacing: TiimoSpacing.xxs) {
                    Text(task.title)
                        .font(TiimoTypography.cardTitle)
                        .foregroundStyle(TiimoColor.primaryInk)

                    Text(task.formattedDuration)
                        .font(TiimoTypography.caption)
                        .foregroundStyle(TiimoColor.secondaryInk)
                }

                Spacer(minLength: TiimoSpacing.xs)

                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 20))
                        .foregroundStyle(TiimoColor.periwinkleAccent)
                        .accessibilityHidden(true)
                }
            }
            .padding(TiimoSpacing.sm)
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: TiimoRadius.card, style: .continuous)
                    .fill(isSelected ? TiimoColor.lavenderSurface : TiimoColor.elevatedSurface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: TiimoRadius.card, style: .continuous)
                    .strokeBorder(
                        isSelected ? TiimoColor.periwinkleAccent : TiimoColor.divider,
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
