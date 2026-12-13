import SwiftData
import SwiftUI

/// Sheet for picking quick focus presets (`15m`, `25m`, `45m`) or an active planned task.
public struct FocusPresetSheet: View {
    @Environment(\.dismiss) private var dismiss

    public let activeTasks: [YolloaTask]
    public let selectedTaskID: UUID?
    public let selectedMinutes: Int
    public let onSelectPreset: (Int) -> Void
    public let onSelectTask: (YolloaTask) -> Void

    public init(
        activeTasks: [YolloaTask],
        selectedTaskID: UUID?,
        selectedMinutes: Int,
        onSelectPreset: @escaping (Int) -> Void,
        onSelectTask: @escaping (YolloaTask) -> Void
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
                VStack(alignment: .leading, spacing: YolloaSpacing.lg) {
                    quickPresetsSection
                    activeTasksSection
                }
                .padding(YolloaSpacing.md)
            }
            .background(YolloaColor.canvas)
            .navigationTitle("Focus Session")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                    .font(YolloaTypography.ctaLabel)
                }
            }
        }
    }

    private var quickPresetsSection: some View {
        VStack(alignment: .leading, spacing: YolloaSpacing.sm) {
            Text("QUICK PRESETS")
                .font(YolloaTypography.sectionPill)
                .tracking(0.8)
                .foregroundStyle(YolloaColor.secondaryInk)

            HStack(spacing: YolloaSpacing.sm) {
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
                .font(YolloaTypography.ctaLabel)
                .foregroundStyle(isSelected ? YolloaColor.invertedInk : YolloaColor.primaryInk)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(
                    Capsule()
                        .fill(isSelected ? YolloaColor.periwinkleAccent : YolloaColor.lavenderSurface)
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(minutes) minute quick focus")
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }

    private var activeTasksSection: some View {
        VStack(alignment: .leading, spacing: YolloaSpacing.sm) {
            Text("ACTIVE TASKS")
                .font(YolloaTypography.sectionPill)
                .tracking(0.8)
                .foregroundStyle(YolloaColor.secondaryInk)

            if activeTasks.isEmpty {
                Text("All planned tasks are complete. Choose a quick preset above to begin.")
                    .font(YolloaTypography.cardSubtitle)
                    .foregroundStyle(YolloaColor.secondaryInk)
                    .padding(YolloaSpacing.md)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .yolloaCardStyle()
            } else {
                ForEach(activeTasks) { task in
                    taskRow(for: task)
                }
            }
        }
    }

    private func taskRow(for task: YolloaTask) -> some View {
        let isSelected = selectedTaskID == task.id
        return Button {
            onSelectTask(task)
            dismiss()
        } label: {
            HStack(spacing: YolloaSpacing.md) {
                YolloaIconBadge(icon: task.emoji, color: task.badgeColor, size: 44)

                VStack(alignment: .leading, spacing: YolloaSpacing.xxs) {
                    Text(task.title)
                        .font(YolloaTypography.cardTitle)
                        .foregroundStyle(YolloaColor.primaryInk)

                    Text(task.formattedDuration)
                        .font(YolloaTypography.caption)
                        .foregroundStyle(YolloaColor.secondaryInk)
                }

                Spacer(minLength: YolloaSpacing.xs)

                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 20))
                        .foregroundStyle(YolloaColor.periwinkleAccent)
                        .accessibilityHidden(true)
                }
            }
            .padding(YolloaSpacing.sm)
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: YolloaRadius.card, style: .continuous)
                    .fill(isSelected ? YolloaColor.lavenderSurface : YolloaColor.elevatedSurface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: YolloaRadius.card, style: .continuous)
                    .strokeBorder(
                        isSelected ? YolloaColor.periwinkleAccent : YolloaColor.divider,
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
