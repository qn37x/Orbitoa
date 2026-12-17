import SwiftUI

/// Modal sheet for scheduling an Anytime task or rescheduling a timed task onto a day and slot.
public struct TodayScheduleSheet: View {
    @Environment(\.dismiss) private var dismiss

    public let task: OrbitoaTask
    public let initialDate: Date
    public let onSaveSchedule: (Date, Date?) -> Void
    public let onMoveToAnytime: () -> Void

    @State private var chosenDate: Date
    @State private var hasSpecificTime: Bool
    @State private var chosenTime: Date

    public init(
        task: OrbitoaTask,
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
                VStack(alignment: .leading, spacing: OrbitoaSpacing.lg) {
                    taskHeaderCard

                    dateSelectionCard

                    quickSectionButtons

                    VStack(spacing: OrbitoaSpacing.sm) {
                        OrbitoaPrimaryButton(
                            title: "Save schedule",
                            trailingSystemImage: "checkmark"
                        ) {
                            onSaveSchedule(chosenDate, hasSpecificTime ? chosenTime : nil)
                            dismiss()
                        }

                        OrbitoaSecondaryButton(
                            title: "Move to Anytime",
                            leadingSystemImage: "clock"
                        ) {
                            onMoveToAnytime()
                            dismiss()
                        }
                    }
                }
                .padding(OrbitoaSpacing.md)
            }
            .background(OrbitoaColor.canvas.ignoresSafeArea())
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
        HStack(spacing: OrbitoaSpacing.sm) {
            OrbitoaIconBadge(icon: task.emoji, color: task.badgeColor, size: 44)

            VStack(alignment: .leading, spacing: OrbitoaSpacing.xxs) {
                Text(task.title)
                    .font(OrbitoaTypography.cardTitle)
                    .foregroundStyle(OrbitoaColor.primaryInk)
                    .lineLimit(2)

                Text("Duration: \(task.formattedDuration)")
                    .font(OrbitoaTypography.cardSubtitle)
                    .foregroundStyle(OrbitoaColor.secondaryInk)
            }

            Spacer()
        }
        .padding(OrbitoaSpacing.md)
        .orbitoaCardStyle()
    }

    private var dateSelectionCard: some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.md) {
            DatePicker(
                "Day",
                selection: $chosenDate,
                displayedComponents: .date
            )
            .font(OrbitoaTypography.cardTitle)
            .foregroundStyle(OrbitoaColor.primaryInk)

            Divider()
                .overlay(OrbitoaColor.divider)

            Toggle("Assign time block", isOn: $hasSpecificTime)
                .font(OrbitoaTypography.cardTitle)
                .foregroundStyle(OrbitoaColor.primaryInk)
                .tint(OrbitoaColor.periwinkleAccent)

            if hasSpecificTime {
                DatePicker(
                    "Start time",
                    selection: $chosenTime,
                    displayedComponents: .hourAndMinute
                )
                .font(OrbitoaTypography.cardSubtitle)
                .foregroundStyle(OrbitoaColor.primaryInk)
            }
        }
        .padding(OrbitoaSpacing.md)
        .orbitoaCardStyle()
    }

    private var quickSectionButtons: some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.xs) {
            Text("QUICK TIME PRESETS")
                .font(OrbitoaTypography.sectionPill)
                .tracking(0.8)
                .foregroundStyle(OrbitoaColor.secondaryInk)

            HStack(spacing: OrbitoaSpacing.xs) {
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
                .font(OrbitoaTypography.caption)
                .foregroundStyle(OrbitoaColor.primaryInk)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(OrbitoaColor.lavenderSurface, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Set time to \(title)")
    }
}
