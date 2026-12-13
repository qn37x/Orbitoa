import SwiftUI

/// Modal sheet for scheduling an Anytime task or rescheduling a timed task onto a day and slot.
public struct TodayScheduleSheet: View {
    @Environment(\.dismiss) private var dismiss

    public let task: YolloaTask
    public let initialDate: Date
    public let onSaveSchedule: (Date, Date?) -> Void
    public let onMoveToAnytime: () -> Void

    @State private var chosenDate: Date
    @State private var hasSpecificTime: Bool
    @State private var chosenTime: Date

    public init(
        task: YolloaTask,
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
                VStack(alignment: .leading, spacing: YolloaSpacing.lg) {
                    taskHeaderCard

                    dateSelectionCard

                    quickSectionButtons

                    VStack(spacing: YolloaSpacing.sm) {
                        YolloaPrimaryButton(
                            title: "Save schedule",
                            trailingSystemImage: "checkmark"
                        ) {
                            onSaveSchedule(chosenDate, hasSpecificTime ? chosenTime : nil)
                            dismiss()
                        }

                        YolloaSecondaryButton(
                            title: "Move to Anytime",
                            leadingSystemImage: "clock"
                        ) {
                            onMoveToAnytime()
                            dismiss()
                        }
                    }
                }
                .padding(YolloaSpacing.md)
            }
            .background(YolloaColor.canvas.ignoresSafeArea())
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
        HStack(spacing: YolloaSpacing.sm) {
            YolloaIconBadge(icon: task.emoji, color: task.badgeColor, size: 44)

            VStack(alignment: .leading, spacing: YolloaSpacing.xxs) {
                Text(task.title)
                    .font(YolloaTypography.cardTitle)
                    .foregroundStyle(YolloaColor.primaryInk)
                    .lineLimit(2)

                Text("Duration: \(task.formattedDuration)")
                    .font(YolloaTypography.cardSubtitle)
                    .foregroundStyle(YolloaColor.secondaryInk)
            }

            Spacer()
        }
        .padding(YolloaSpacing.md)
        .yolloaCardStyle()
    }

    private var dateSelectionCard: some View {
        VStack(alignment: .leading, spacing: YolloaSpacing.md) {
            DatePicker(
                "Day",
                selection: $chosenDate,
                displayedComponents: .date
            )
            .font(YolloaTypography.cardTitle)
            .foregroundStyle(YolloaColor.primaryInk)

            Divider()
                .overlay(YolloaColor.divider)

            Toggle("Assign time block", isOn: $hasSpecificTime)
                .font(YolloaTypography.cardTitle)
                .foregroundStyle(YolloaColor.primaryInk)
                .tint(YolloaColor.periwinkleAccent)

            if hasSpecificTime {
                DatePicker(
                    "Start time",
                    selection: $chosenTime,
                    displayedComponents: .hourAndMinute
                )
                .font(YolloaTypography.cardSubtitle)
                .foregroundStyle(YolloaColor.primaryInk)
            }
        }
        .padding(YolloaSpacing.md)
        .yolloaCardStyle()
    }

    private var quickSectionButtons: some View {
        VStack(alignment: .leading, spacing: YolloaSpacing.xs) {
            Text("QUICK TIME PRESETS")
                .font(YolloaTypography.sectionPill)
                .tracking(0.8)
                .foregroundStyle(YolloaColor.secondaryInk)

            HStack(spacing: YolloaSpacing.xs) {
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
                .font(YolloaTypography.caption)
                .foregroundStyle(YolloaColor.primaryInk)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(YolloaColor.lavenderSurface, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Set time to \(title)")
    }
}
