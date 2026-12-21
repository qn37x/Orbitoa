import SwiftData
import SwiftUI

/// Sheet for picking quick focus presets (`15m`, `25m`, `45m`) or an active planned task.
public struct FocusPresetSheet: View {
    @Environment(\.dismiss) private var dismiss

    public let activeTasks: [NebliiTask]
    public let selectedTaskID: UUID?
    public let selectedMinutes: Int
    public let onSelectPreset: (Int) -> Void
    public let onSelectTask: (NebliiTask) -> Void

    public init(
        activeTasks: [NebliiTask],
        selectedTaskID: UUID?,
        selectedMinutes: Int,
        onSelectPreset: @escaping (Int) -> Void,
        onSelectTask: @escaping (NebliiTask) -> Void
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
                VStack(alignment: .leading, spacing: NebliiSpacing.lg) {
                    quickPresetsSection
                    activeTasksSection
                }
                .padding(NebliiSpacing.md)
            }
            .background(NebliiColor.canvas)
            .navigationTitle("Focus Session")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                    .font(NebliiTypography.ctaLabel)
                }
            }
        }
    }

    private var quickPresetsSection: some View {
        VStack(alignment: .leading, spacing: NebliiSpacing.sm) {
            Text("QUICK PRESETS")
                .font(NebliiTypography.sectionPill)
                .tracking(0.8)
                .foregroundStyle(NebliiColor.secondaryInk)

            HStack(spacing: NebliiSpacing.sm) {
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
                .font(NebliiTypography.ctaLabel)
                .foregroundStyle(isSelected ? NebliiColor.invertedInk : NebliiColor.primaryInk)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(
                    Capsule()
                        .fill(isSelected ? NebliiColor.periwinkleAccent : NebliiColor.lavenderSurface)
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(minutes) minute quick focus")
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }

    private var activeTasksSection: some View {
        VStack(alignment: .leading, spacing: NebliiSpacing.sm) {
            Text("ACTIVE TASKS")
                .font(NebliiTypography.sectionPill)
                .tracking(0.8)
                .foregroundStyle(NebliiColor.secondaryInk)

            if activeTasks.isEmpty {
                Text("All planned tasks are complete. Choose a quick preset above to begin.")
                    .font(NebliiTypography.cardSubtitle)
                    .foregroundStyle(NebliiColor.secondaryInk)
                    .padding(NebliiSpacing.md)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .nebliiCardStyle()
            } else {
                ForEach(activeTasks) { task in
                    taskRow(for: task)
                }
            }
        }
    }

    private func taskRow(for task: NebliiTask) -> some View {
        let isSelected = selectedTaskID == task.id
        return Button {
            onSelectTask(task)
            dismiss()
        } label: {
            HStack(spacing: NebliiSpacing.md) {
                NebliiIconBadge(icon: task.emoji, color: task.badgeColor, size: 44)

                VStack(alignment: .leading, spacing: NebliiSpacing.xxs) {
                    Text(task.title)
                        .font(NebliiTypography.cardTitle)
                        .foregroundStyle(NebliiColor.primaryInk)

                    Text(task.formattedDuration)
                        .font(NebliiTypography.caption)
                        .foregroundStyle(NebliiColor.secondaryInk)
                }

                Spacer(minLength: NebliiSpacing.xs)

                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 20))
                        .foregroundStyle(NebliiColor.periwinkleAccent)
                        .accessibilityHidden(true)
                }
            }
            .padding(NebliiSpacing.sm)
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: NebliiRadius.card, style: .continuous)
                    .fill(isSelected ? NebliiColor.lavenderSurface : NebliiColor.elevatedSurface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: NebliiRadius.card, style: .continuous)
                    .strokeBorder(
                        isSelected ? NebliiColor.periwinkleAccent : NebliiColor.divider,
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
