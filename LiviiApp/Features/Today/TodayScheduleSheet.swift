import SwiftUI

/// Modal sheet for scheduling an Anytime task or rescheduling a timed task onto a day and slot.
public struct TodayScheduleSheet: View {
    @Environment(\.dismiss) private var dismiss

    public let task: LiviiTask
    public let initialDate: Date
    public let onSaveSchedule: (Date, Date?) -> Void
    public let onMoveToAnytime: () -> Void

    @State private var chosenDate: Date
    @State private var hasSpecificTime: Bool
    @State private var chosenTime: Date

    public init(
        task: LiviiTask,
        initialDate: Date,
        onSaveSchedule: @escaping (Date, Date?) -> Void,
        onMoveToAnytime: @escaping () -> Void
    ) {
        self.task = task
        self.initialDate = initialDate
        self.onSaveSchedule = onSaveSchedule
        self.onMoveToAnytime = onMoveToAnytime
        let baseDate = task.scheduledDate ?? initialDate
        let defaultTime = task.startTime
            ?? Calendar.current.date(bySettingHour: 9, minute: 0, second: 0, of: baseDate)
            ?? baseDate
        _chosenDate = State(initialValue: baseDate)
        _hasSpecificTime = State(initialValue: task.startTime != nil || task.section == .anytime)
        _chosenTime = State(initialValue: defaultTime)
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: LiviiSpacing.lg) {
                    taskHeaderCard

                    dateSelectionCard

                    quickSectionButtons

                    VStack(spacing: LiviiSpacing.sm) {
                        LiviiPrimaryButton(
                            title: "Save schedule",
                            trailingSystemImage: "checkmark"
                        ) {
                            onSaveSchedule(chosenDate, hasSpecificTime ? chosenTime : nil)
                            dismiss()
                        }

                        LiviiSecondaryButton(
                            title: "Move to Anytime",
                            leadingSystemImage: "clock"
                        ) {
                            onMoveToAnytime()
                            dismiss()
                        }
                    }
                }
                .padding(LiviiSpacing.md)
            }
            .background(LiviiColor.canvas.ignoresSafeArea())
            .navigationTitle("Schedule Task")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                    .frame(minWidth: 44, minHeight: 44)
                }
            }
        }
    }

    private var taskHeaderCard: some View {
        HStack(spacing: LiviiSpacing.sm) {
            LiviiIconBadge(icon: task.emoji, color: task.badgeColor, size: 44)

            VStack(alignment: .leading, spacing: LiviiSpacing.xxs) {
                Text(task.title)
                    .font(LiviiTypography.cardTitle)
                    .foregroundStyle(LiviiColor.primaryInk)
                    .lineLimit(2)

                Text("Duration: \(task.formattedDuration)")
                    .font(LiviiTypography.cardSubtitle)
                    .foregroundStyle(LiviiColor.secondaryInk)
            }

            Spacer()
        }
        .padding(LiviiSpacing.md)
        .liviiCardStyle()
    }

    private var dateSelectionCard: some View {
        VStack(alignment: .leading, spacing: LiviiSpacing.md) {
            DatePicker(
                "Day",
                selection: $chosenDate,
                displayedComponents: .date
            )
            .font(LiviiTypography.cardTitle)
            .foregroundStyle(LiviiColor.primaryInk)

            Divider()
                .overlay(LiviiColor.divider)

            Toggle("Assign time block", isOn: $hasSpecificTime)
                .font(LiviiTypography.cardTitle)
                .foregroundStyle(LiviiColor.primaryInk)
                .tint(LiviiColor.periwinkleAccent)

            if hasSpecificTime {
                DatePicker(
                    "Start time",
                    selection: $chosenTime,
                    displayedComponents: .hourAndMinute
                )
                .font(LiviiTypography.cardSubtitle)
                .foregroundStyle(LiviiColor.primaryInk)
            }
        }
        .padding(LiviiSpacing.md)
        .liviiCardStyle()
    }

    private var quickSectionButtons: some View {
        VStack(alignment: .leading, spacing: LiviiSpacing.xs) {
            Text("QUICK TIME PRESETS")
                .font(LiviiTypography.sectionPill)
                .tracking(0.8)
                .foregroundStyle(LiviiColor.secondaryInk)

            HStack(spacing: LiviiSpacing.xs) {
                presetButton(title: "Morning", hour: 8, systemImage: "sunrise")
                presetButton(title: "Day", hour: 12, systemImage: "sun.max")
                presetButton(title: "Evening", hour: 18, systemImage: "moon.stars")
            }
        }
    }

    private func presetButton(title: String, hour: Int, systemImage: String) -> some View {
        Button {
            hasSpecificTime = true
            chosenTime = Calendar.current.date(
                bySettingHour: hour,
                minute: 0,
                second: 0,
                of: chosenDate
            ) ?? chosenDate
        } label: {
            Label(title, systemImage: systemImage)
                .font(LiviiTypography.caption)
                .foregroundStyle(LiviiColor.primaryInk)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(LiviiColor.lavenderSurface, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Set time to \(title)")
    }
}
