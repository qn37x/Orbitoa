import SwiftUI

/// Calendar-mode scheduling card (`Time of day`, `Date`, `Duration`, `Repeat`, `Alarm`) with native iOS 26 popovers & menus.
public struct TaskComposerCalendarCard: View {
    @Bindable var viewModel: TaskComposerViewModel
    let onSwitchToTodo: () -> Void

    @State private var isShowingDatePopover = false
    @State private var isShowingDurationPopover = false

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d, yyyy"
        return formatter
    }()

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter
    }()

    public var body: some View {
        VStack(spacing: 0) {
            timeOfDayRow
            if viewModel.includeStartTime {
                cardDivider
                startTimePickerRow
            }
            cardDivider
            dateRow
            cardDivider
            durationRow
            cardDivider
            repeatRow
            cardDivider
            alarmRow
        }
        .background(OrbitoaColor.oledSurface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var cardDivider: some View {
        Divider().overlay(OrbitoaColor.divider).padding(.horizontal, OrbitoaSpacing.md)
    }

    private var timeOfDayRow: some View {
        HStack {
            Text("Time of day")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(OrbitoaColor.primaryInk)
            Spacer()
            Menu {
                Section("Time of day") {
                    ForEach(TimeOfDaySection.allCases) { section in
                        Button {
                            viewModel.section = section
                            viewModel.includeStartTime = false
                            viewModel.isAllDay = false
                            if viewModel.scheduledDate == nil {
                                viewModel.scheduledDate = Calendar.current.startOfDay(for: Date())
                            }
                        } label: {
                            if !viewModel.includeStartTime && !viewModel.isAllDay && viewModel.section == section {
                                Label(section.menuTitle, systemImage: "checkmark")
                            } else {
                                Label(section.menuTitle, systemImage: section.systemImage)
                            }
                        }
                    }
                }

                Section("Event") {
                    Button {
                        viewModel.includeStartTime = true
                        viewModel.isAllDay = false
                        if viewModel.scheduledDate == nil {
                            viewModel.scheduledDate = Calendar.current.startOfDay(for: Date())
                        }
                    } label: {
                        if viewModel.includeStartTime {
                            Label("At time", systemImage: "checkmark")
                        } else {
                            Label("At time", systemImage: "calendar.badge.clock")
                        }
                    }

                    Button {
                        viewModel.isAllDay = true
                        viewModel.includeStartTime = false
                        viewModel.section = .anytime
                        if viewModel.scheduledDate == nil {
                            viewModel.scheduledDate = Calendar.current.startOfDay(for: Date())
                        }
                    } label: {
                        if viewModel.isAllDay {
                            Label("All day", systemImage: "checkmark")
                        } else {
                            Label("All day", systemImage: "clock")
                        }
                    }
                }

                Divider()

                Button {
                    onSwitchToTodo()
                } label: {
                    Label("To-do", systemImage: "tray")
                }
            } label: {
                pillLabel(systemImage: timeOfDayIcon, text: timeOfDayTitle)
            }
        }
        .padding(.horizontal, OrbitoaSpacing.md)
        .padding(.vertical, 14)
    }

    private var startTimePickerRow: some View {
        HStack {
            Text("Start time")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(OrbitoaColor.secondaryInk)
            Spacer()
            DatePicker(
                "Start time",
                selection: $viewModel.startTime,
                displayedComponents: [.hourAndMinute]
            )
            .labelsHidden()
            .tint(OrbitoaColor.warmCream)
        }
        .padding(.horizontal, OrbitoaSpacing.md)
        .padding(.vertical, 10)
    }

    private var dateRow: some View {
        HStack {
            Text("Date")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(OrbitoaColor.primaryInk)
            Spacer()
            Button {
                isShowingDatePopover.toggle()
            } label: {
                pillLabel(
                    systemImage: "calendar",
                    text: Self.dateFormatter.string(from: viewModel.scheduledDateValue)
                )
            }
            .buttonStyle(.plain)
            .popover(isPresented: $isShowingDatePopover, attachmentAnchor: .rect(.bounds), arrowEdge: .bottom) {
                DatePicker(
                    "Date",
                    selection: Binding(
                        get: { viewModel.scheduledDateValue },
                        set: { newDate in
                            viewModel.scheduledDateValue = newDate
                            isShowingDatePopover = false
                        }
                    ),
                    displayedComponents: [.date]
                )
                .datePickerStyle(.graphical)
                .labelsHidden()
                .tint(OrbitoaColor.warmCream)
                .padding(OrbitoaSpacing.sm)
                .frame(width: 320)
                .preferredColorScheme(.dark)
                .presentationCompactAdaptation(.popover)
            }
        }
        .padding(.horizontal, OrbitoaSpacing.md)
        .padding(.vertical, 14)
    }

    private var durationRow: some View {
        HStack {
            Text("Duration")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(OrbitoaColor.primaryInk)
            Spacer()
            Button {
                isShowingDurationPopover.toggle()
            } label: {
                pillLabel(
                    systemImage: "clock",
                    text: TaskComposerViewModel.presetLabel(for: viewModel.durationMinutes)
                )
            }
            .buttonStyle(.plain)
            .popover(isPresented: $isShowingDurationPopover, attachmentAnchor: .rect(.bounds), arrowEdge: .top) {
                durationWheelPopover
                    .preferredColorScheme(.dark)
                    .presentationCompactAdaptation(.popover)
            }
        }
        .padding(.horizontal, OrbitoaSpacing.md)
        .padding(.vertical, 14)
    }

    private var durationWheelPopover: some View {
        let hoursBinding = Binding<Int>(
            get: { viewModel.durationMinutes / 60 },
            set: { newHours in
                let mins = viewModel.durationMinutes % 60
                viewModel.durationMinutes = max(5, newHours * 60 + mins)
            }
        )
        let minutesBinding = Binding<Int>(
            get: { ((viewModel.durationMinutes % 60) / 5) * 5 },
            set: { newMinutes in
                let hrs = viewModel.durationMinutes / 60
                viewModel.durationMinutes = max(5, hrs * 60 + newMinutes)
            }
        )

        return HStack(spacing: 0) {
            Picker("Hours", selection: hoursBinding) {
                ForEach(0...12, id: \.self) { hour in
                    Text(hour == 1 ? "1 hour" : "\(hour) hours")
                        .tag(hour)
                }
            }
            .pickerStyle(.wheel)
            .frame(width: 135)
            .clipped()

            Picker("Minutes", selection: minutesBinding) {
                ForEach(Array(stride(from: 0, through: 55, by: 5)), id: \.self) { minute in
                    Text("\(minute) min")
                        .tag(minute)
                }
            }
            .pickerStyle(.wheel)
            .frame(width: 135)
            .clipped()
        }
        .frame(width: 280, height: 190)
        .padding(.horizontal, OrbitoaSpacing.xs)
    }

    private var repeatRow: some View {
        HStack {
            Text("Repeat")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(OrbitoaColor.primaryInk)
            Spacer()
            Menu {
                ForEach(TaskRepeatRule.allCases) { rule in
                    Button {
                        viewModel.repeatRule = rule
                    } label: {
                        if viewModel.repeatRule == rule {
                            Label(rule.displayName, systemImage: "checkmark")
                        } else {
                            Text(rule.displayName)
                        }
                    }
                }
            } label: {
                pillLabel(systemImage: "arrow.2.squarepath", text: viewModel.repeatRule.displayName)
            }
        }
        .padding(.horizontal, OrbitoaSpacing.md)
        .padding(.vertical, 14)
    }

    private var alarmRow: some View {
        HStack(spacing: OrbitoaSpacing.sm) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Alarm")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(OrbitoaColor.primaryInk)
                Text("Keeps ringing until you respond")
                    .font(.system(size: 13))
                    .foregroundStyle(OrbitoaColor.secondaryInk)
            }
            Spacer()
            Toggle("", isOn: $viewModel.hasAlarm)
                .labelsHidden()
                .tint(OrbitoaColor.warmCream)
        }
        .padding(.horizontal, OrbitoaSpacing.md)
        .padding(.vertical, 12)
    }

    private var timeOfDayIcon: String {
        if viewModel.includeStartTime { return "calendar.badge.clock" }
        if viewModel.isAllDay { return "clock" }
        return viewModel.section.systemImage
    }

    private var timeOfDayTitle: String {
        if viewModel.includeStartTime { return Self.timeFormatter.string(from: viewModel.startTime) }
        if viewModel.isAllDay { return "All day" }
        return viewModel.section.menuTitle
    }

    private func pillLabel(systemImage: String, text: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: systemImage)
                .font(.system(size: 13, weight: .semibold))
            Text(text)
                .font(.system(size: 14, weight: .semibold).monospacedDigit())
        }
        .foregroundStyle(OrbitoaColor.primaryInk)
        .padding(.horizontal, 14)
        .frame(height: 34)
        .background(OrbitoaColor.oledElevated, in: Capsule())
    }
}

/// Travel time card with Hours + 5-min wheel popover shown beneath Sub-tasks in Calendar `Add task` mode.
public struct TaskComposerTravelTimeCard: View {
    @Binding var travelTimeMinutes: Int
    @State private var isShowingPopover = false

    public var body: some View {
        HStack {
            Text("Travel time")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(OrbitoaColor.primaryInk)
            Spacer()
            Button {
                isShowingPopover.toggle()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "figure.walk")
                        .font(.system(size: 13, weight: .semibold))
                    Text(labelFor(travelTimeMinutes))
                        .font(.system(size: 14, weight: .semibold).monospacedDigit())
                }
                .foregroundStyle(OrbitoaColor.primaryInk)
                .padding(.horizontal, 14)
                .frame(height: 34)
                .background(OrbitoaColor.oledElevated, in: Capsule())
            }
            .buttonStyle(.plain)
            .popover(isPresented: $isShowingPopover, attachmentAnchor: .rect(.bounds), arrowEdge: .top) {
                travelWheelPopover
                    .preferredColorScheme(.dark)
                    .presentationCompactAdaptation(.popover)
            }
        }
        .padding(.horizontal, OrbitoaSpacing.md)
        .padding(.vertical, 14)
        .background(OrbitoaColor.oledSurface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var travelWheelPopover: some View {
        let hoursBinding = Binding<Int>(
            get: { max(0, travelTimeMinutes) / 60 },
            set: { newHours in
                let mins = max(0, travelTimeMinutes) % 60
                travelTimeMinutes = max(0, newHours * 60 + mins)
            }
        )
        let minutesBinding = Binding<Int>(
            get: { ((max(0, travelTimeMinutes) % 60) / 5) * 5 },
            set: { newMinutes in
                let hrs = max(0, travelTimeMinutes) / 60
                travelTimeMinutes = max(0, hrs * 60 + newMinutes)
            }
        )

        return HStack(spacing: 0) {
            Picker("Hours", selection: hoursBinding) {
                ForEach(0...6, id: \.self) { hour in
                    Text(hour == 1 ? "1 hour" : "\(hour) hours")
                        .tag(hour)
                }
            }
            .pickerStyle(.wheel)
            .frame(width: 135)
            .clipped()

            Picker("Minutes", selection: minutesBinding) {
                ForEach(Array(stride(from: 0, through: 55, by: 5)), id: \.self) { minute in
                    Text("\(minute) min")
                        .tag(minute)
                }
            }
            .pickerStyle(.wheel)
            .frame(width: 135)
            .clipped()
        }
        .frame(width: 280, height: 190)
        .padding(.horizontal, OrbitoaSpacing.xs)
    }

    private func labelFor(_ minutes: Int) -> String {
        if minutes <= 0 { return "None" }
        return TaskComposerViewModel.presetLabel(for: minutes)
    }
}
