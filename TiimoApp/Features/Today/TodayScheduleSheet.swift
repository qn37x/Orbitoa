import SwiftUI

/// Modal sheet for scheduling an Anytime task or rescheduling a timed task onto a day and slot.
public struct TodayScheduleSheet: View {
    @Environment(\.dismiss) private var dismiss

    public let task: TiimoTask
    public let initialDate: Date
    public let onSaveSchedule: (Date, Date?) -> Void
    public let onMoveToAnytime: () -> Void

    @State private var chosenDate: Date
    @State private var hasSpecificTime: Bool
    @State private var chosenTime: Date

    public init(
        task: TiimoTask,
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
                VStack(alignment: .leading, spacing: TiimoSpacing.lg) {
                    taskHeaderCard

                    dateSelectionCard

                    quickSectionButtons

                    VStack(spacing: TiimoSpacing.sm) {
                        TiimoPrimaryButton(
                            title: "Save schedule",
                            trailingSystemImage: "checkmark"
                        ) {
                            onSaveSchedule(chosenDate, hasSpecificTime ? chosenTime : nil)
                            dismiss()
                        }

                        TiimoSecondaryButton(
                            title: "Move to Anytime",
                            leadingSystemImage: "clock"
                        ) {
                            onMoveToAnytime()
                            dismiss()
                        }
                    }
                }
                .padding(TiimoSpacing.md)
            }
            .background(TiimoColor.canvas.ignoresSafeArea())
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
        HStack(spacing: TiimoSpacing.sm) {
            TiimoIconBadge(icon: task.emoji, color: task.badgeColor, size: 44)

            VStack(alignment: .leading, spacing: TiimoSpacing.xxs) {
                Text(task.title)
                    .font(TiimoTypography.cardTitle)
                    .foregroundStyle(TiimoColor.primaryInk)
                    .lineLimit(2)

                Text("Duration: \(task.formattedDuration)")
                    .font(TiimoTypography.cardSubtitle)
                    .foregroundStyle(TiimoColor.secondaryInk)
            }

            Spacer()
        }
        .padding(TiimoSpacing.md)
        .tiimoCardStyle()
    }

    private var dateSelectionCard: some View {
        VStack(alignment: .leading, spacing: TiimoSpacing.md) {
            DatePicker(
                "Day",
                selection: $chosenDate,
                displayedComponents: .date
            )
            .font(TiimoTypography.cardTitle)
            .foregroundStyle(TiimoColor.primaryInk)

            Divider()
                .overlay(TiimoColor.divider)

            Toggle("Assign time block", isOn: $hasSpecificTime)
                .font(TiimoTypography.cardTitle)
                .foregroundStyle(TiimoColor.primaryInk)
                .tint(TiimoColor.periwinkleAccent)

            if hasSpecificTime {
                DatePicker(
                    "Start time",
                    selection: $chosenTime,
                    displayedComponents: .hourAndMinute
                )
                .font(TiimoTypography.cardSubtitle)
                .foregroundStyle(TiimoColor.primaryInk)
            }
        }
        .padding(TiimoSpacing.md)
        .tiimoCardStyle()
    }

    private var quickSectionButtons: some View {
        VStack(alignment: .leading, spacing: TiimoSpacing.xs) {
            Text("QUICK TIME PRESETS")
                .font(TiimoTypography.sectionPill)
                .tracking(0.8)
                .foregroundStyle(TiimoColor.secondaryInk)

            HStack(spacing: TiimoSpacing.xs) {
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
                .font(TiimoTypography.caption)
                .foregroundStyle(TiimoColor.primaryInk)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(TiimoColor.lavenderSurface, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Set time to \(title)")
    }
}
