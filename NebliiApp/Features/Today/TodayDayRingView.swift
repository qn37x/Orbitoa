import SwiftUI

/// Pure geometric segment representing one timed task on a 24-hour circular dial.
public struct TodayDayRingSegment: Identifiable, Equatable {
    public let id: UUID
    public let task: NebliiTask
    public let startMinutes: Int
    public let endMinutes: Int
    public let startFraction: Double
    public let endFraction: Double

    public var midFraction: Double {
        (startFraction + endFraction) / 2.0
    }

    public var durationMinutes: Int {
        max(1, endMinutes - startMinutes)
    }

    public static func == (lhs: TodayDayRingSegment, rhs: TodayDayRingSegment) -> Bool {
        lhs.id == rhs.id
            && lhs.startMinutes == rhs.startMinutes
            && lhs.endMinutes == rhs.endMinutes
    }
}

/// Pure 24-hour ring geometry helpers for `TodayDayRingView` and deterministic unit tests.
public enum TodayDayRingGeometry {
    public static let minutesPerDay = 1440
    public static let minimumVisualMinutes = 20

    /// Converts scheduled tasks with a `startTime` into clamped 24-hour arc segments.
    public static func segments(
        from tasks: [NebliiTask],
        calendar: Calendar = .current
    ) -> [TodayDayRingSegment] {
        tasks.compactMap { task -> TodayDayRingSegment? in
            guard let startTime = task.startTime else { return nil }
            let components = calendar.dateComponents([.hour, .minute], from: startTime)
            let startMin = max(0, min(minutesPerDay - 1, (components.hour ?? 0) * 60 + (components.minute ?? 0)))
            let visualDuration = max(minimumVisualMinutes, max(1, task.durationMinutes))
            let endMin = min(minutesPerDay, startMin + visualDuration)
            guard endMin > startMin else { return nil }
            return TodayDayRingSegment(
                id: task.id,
                task: task,
                startMinutes: startMin,
                endMinutes: endMin,
                startFraction: Double(startMin) / Double(minutesPerDay),
                endFraction: Double(endMin) / Double(minutesPerDay)
            )
        }
        .sorted { lhs, rhs in
            if lhs.startMinutes != rhs.startMinutes { return lhs.startMinutes < rhs.startMinutes }
            return lhs.task.sortOrder < rhs.task.sortOrder
        }
    }

    /// Fraction of the 24-hour day (`0.0..<1.0`) for `date` (`00:00` = `0.0`, `12:00` = `0.5`).
    public static func fractionOfDay(for date: Date, calendar: Calendar = .current) -> Double {
        let comps = calendar.dateComponents([.hour, .minute], from: date)
        let mins = max(0, min(minutesPerDay - 1, (comps.hour ?? 0) * 60 + (comps.minute ?? 0)))
        return Double(mins) / Double(minutesPerDay)
    }

    /// Angle in radians where `0.0` (`00:00`) points straight up (`-pi / 2`) and advances clockwise.
    public static func angleRadians(forFraction fraction: Double) -> Double {
        (fraction * 2.0 * .pi) - (.pi / 2.0)
    }

    /// Formats a start/end minute range (`08:00 - 12:00` or `8:00 AM - 12:00 PM`).
    public static func formattedRange(
        startMinutes: Int,
        durationMinutes: Int,
        use24Hour: Bool
    ) -> String {
        let clampedStart = ((startMinutes % minutesPerDay) + minutesPerDay) % minutesPerDay
        let clampedEnd = (clampedStart + max(1, durationMinutes)) % minutesPerDay
        return "\(formattedClock(minutes: clampedStart, use24Hour: use24Hour)) – "
            + formattedClock(minutes: clampedEnd, use24Hour: use24Hour)
    }

    /// Formats a minute-of-day value as `HH:mm` or `h:mm a`.
    public static func formattedClock(minutes: Int, use24Hour: Bool) -> String {
        let safe = ((minutes % minutesPerDay) + minutesPerDay) % minutesPerDay
        let hour = safe / 60
        let minute = safe % 60
        if use24Hour {
            return String(format: "%02d:%02d", hour, minute)
        }
        let suffix = hour >= 12 ? "PM" : "AM"
        let displayHour = hour % 12 == 0 ? 12 : hour % 12
        return String(format: "%d:%02d %@", displayHour, minute, suffix)
    }
}

/// Visual 24-hour Day Ring planner view styled for Neblii's pure-black OLED + Cosmic Latte aesthetic.
public struct TodayDayRingView: View {
    let selectedDate: Date
    let tasks: [NebliiTask]
    let use24Hour: Bool
    let onToggleComplete: (NebliiTask) -> Void
    let onSelectTask: (NebliiTask) -> Void
    let onStartFocus: (NebliiTask) -> Void
    let onQuickAdd: (TimeOfDaySection) -> Void

    @State private var selectedTaskID: UUID?

    private var calendar: Calendar { .current }
    private var segments: [TodayDayRingSegment] {
        TodayDayRingGeometry.segments(from: tasks, calendar: calendar)
    }
    private var untimedTasks: [NebliiTask] {
        tasks.filter { $0.startTime == nil }
    }
    private var isSelectedDayToday: Bool {
        calendar.isDateInToday(selectedDate)
    }
    private var weekdayLabel: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEEE"
        return formatter.string(from: selectedDate).uppercased()
    }

    public var body: some View {
        ScrollView {
            VStack(spacing: NebliiSpacing.lg) {
                TimelineView(.periodic(from: .now, by: 60)) { context in
                    ringSection(now: context.date)
                }

                if let selectedSegment = segments.first(where: { $0.id == selectedTaskID }) {
                    selectedTaskSpotlight(for: selectedSegment)
                }

                if !segments.isEmpty {
                    scheduledListSection
                }

                anytimeSection
            }
            .padding(.horizontal, NebliiSpacing.md)
            .padding(.top, NebliiSpacing.xs)
            .padding(.bottom, NebliiSpacing.xxl)
        }
        .scrollIndicators(.hidden)
    }

    private func ringSection(now: Date) -> some View {
        let nowFraction = TodayDayRingGeometry.fractionOfDay(for: now, calendar: calendar)
        let nowMinutes = Int((nowFraction * Double(TodayDayRingGeometry.minutesPerDay)).rounded())

        return VStack(spacing: NebliiSpacing.sm) {
            TodayDayRingDial(
                weekdayLabel: weekdayLabel,
                segments: segments,
                selectedTaskID: selectedTaskID,
                nowFraction: isSelectedDayToday ? nowFraction : nil,
                use24Hour: use24Hour,
                onSelectTask: { task in
                    NebliiHaptics.selection()
                    withAnimation(.snappy(duration: 0.2)) {
                        selectedTaskID = selectedTaskID == task.id ? nil : task.id
                    }
                },
                onToggleComplete: onToggleComplete,
                onQuickAdd: { onQuickAdd(.morning) }
            )
            .frame(maxWidth: 352)
            .aspectRatio(1, contentMode: .fit)

            if isSelectedDayToday {
                HStack(spacing: 6) {
                    Circle()
                        .fill(NebliiColor.cosmicLatte)
                        .frame(width: 7, height: 7)
                    Text(TodayDayRingGeometry.formattedClock(minutes: nowMinutes, use24Hour: use24Hour))
                        .font(.system(size: 15, weight: .bold).monospacedDigit())
                        .foregroundStyle(NebliiColor.primaryInk)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background(NebliiColor.oledSurface, in: Capsule())
                .overlay(Capsule().strokeBorder(NebliiColor.divider, lineWidth: 1))
            }
        }
    }

    private func selectedTaskSpotlight(for segment: TodayDayRingSegment) -> some View {
        let task = segment.task
        let range = TodayDayRingGeometry.formattedRange(
            startMinutes: segment.startMinutes,
            durationMinutes: task.durationMinutes,
            use24Hour: use24Hour
        )
        return HStack(spacing: NebliiSpacing.sm) {
            NebliiIconBadge(icon: task.emoji, color: task.badgeColor, size: 40)

            VStack(alignment: .leading, spacing: 2) {
                Text(task.title)
                    .font(NebliiTypography.cardTitle)
                    .foregroundStyle(NebliiColor.primaryInk)
                    .lineLimit(1)
                Text(range)
                    .font(NebliiTypography.caption.monospacedDigit())
                    .foregroundStyle(NebliiColor.secondaryInk)
            }

            Spacer(minLength: NebliiSpacing.xs)

            Button { onStartFocus(task) } label: {
                Image(systemName: "play.fill")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(NebliiColor.cosmicLatteInk)
                    .frame(width: 34, height: 34)
                    .background(NebliiColor.cosmicLatte, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Start focus for \(task.title)")

            Button { onSelectTask(task) } label: {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(NebliiColor.primaryInk)
                    .frame(width: 34, height: 34)
                    .background(NebliiColor.oledElevated, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Edit \(task.title)")
        }
        .padding(NebliiSpacing.md)
        .background(NebliiColor.oledSurface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(task.badgeColor.fillColor.opacity(0.65), lineWidth: 1.2)
        )
    }

    private var scheduledListSection: some View {
        VStack(alignment: .leading, spacing: NebliiSpacing.xs) {
            HStack {
                Text("SCHEDULED (\(segments.count))")
                    .font(NebliiTypography.sectionPill)
                    .tracking(0.8)
                    .foregroundStyle(NebliiColor.secondaryInk)
                Spacer()
                Button { onQuickAdd(.day) } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(NebliiColor.cosmicLatteInk)
                        .frame(width: 28, height: 28)
                        .background(NebliiColor.cosmicLatte, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Add scheduled task")
            }

            ForEach(segments) { segment in
                scheduledRow(for: segment)
            }
        }
    }

    private func scheduledRow(for segment: TodayDayRingSegment) -> some View {
        let task = segment.task
        let isSelected = selectedTaskID == task.id
        let range = TodayDayRingGeometry.formattedRange(
            startMinutes: segment.startMinutes,
            durationMinutes: task.durationMinutes,
            use24Hour: use24Hour
        )
        return HStack(spacing: NebliiSpacing.sm) {
            Button { onToggleComplete(task) } label: {
                Image(systemName: task.isCompleted ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(task.isCompleted ? NebliiColor.success : task.badgeColor.fillColor)
                    .frame(width: 32, height: 32)
            }
            .buttonStyle(.plain)

            Button {
                NebliiHaptics.selection()
                onSelectTask(task)
            } label: {
                HStack(spacing: NebliiSpacing.sm) {
                    Text(task.emoji).font(.system(size: 18))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(task.title)
                            .font(NebliiTypography.cardTitle)
                            .foregroundStyle(task.isCompleted ? NebliiColor.tertiaryInk : NebliiColor.primaryInk)
                            .strikethrough(task.isCompleted)
                            .lineLimit(1)
                        Text(range)
                            .font(NebliiTypography.caption.monospacedDigit())
                            .foregroundStyle(NebliiColor.secondaryInk)
                    }
                    Spacer()
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, NebliiSpacing.md)
        .padding(.vertical, 10)
        .background(NebliiColor.oledSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(
                    isSelected ? task.badgeColor.fillColor.opacity(0.7) : NebliiColor.divider,
                    lineWidth: isSelected ? 1.4 : 0.8
                )
        )
    }

    private var anytimeSection: some View {
        VStack(alignment: .leading, spacing: NebliiSpacing.xs) {
            HStack {
                Text("ANYTIME (\(untimedTasks.count))")
                    .font(NebliiTypography.sectionPill)
                    .tracking(0.8)
                    .foregroundStyle(NebliiColor.secondaryInk)
                Spacer()
                Button { onQuickAdd(.anytime) } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(NebliiColor.cosmicLatteInk)
                        .frame(width: 28, height: 28)
                        .background(NebliiColor.cosmicLatte, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Add anytime task")
            }

            if untimedTasks.isEmpty {
                Button { onQuickAdd(.anytime) } label: {
                    HStack {
                        Text("Anytime today works")
                            .font(NebliiTypography.cardSubtitle)
                            .foregroundStyle(NebliiColor.secondaryInk)
                        Spacer()
                        Image(systemName: "plus")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(NebliiColor.tertiaryInk)
                    }
                    .padding(.horizontal, NebliiSpacing.md)
                    .frame(minHeight: 48)
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(NebliiColor.divider, style: StrokeStyle(lineWidth: 1.2, dash: [6, 5]))
                    )
                }
                .buttonStyle(.plain)
            } else {
                ForEach(untimedTasks) { task in
                    HStack(spacing: NebliiSpacing.sm) {
                        Button { onToggleComplete(task) } label: {
                            Image(systemName: task.isCompleted ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 20, weight: .semibold))
                                .foregroundStyle(task.isCompleted ? NebliiColor.success : NebliiColor.tertiaryInk)
                                .frame(width: 32, height: 32)
                        }
                        .buttonStyle(.plain)
                        Button { onSelectTask(task) } label: {
                            HStack(spacing: NebliiSpacing.xs) {
                                Text(task.emoji)
                                Text(task.title)
                                    .font(NebliiTypography.cardTitle)
                                    .foregroundStyle(task.isCompleted ? NebliiColor.tertiaryInk : NebliiColor.primaryInk)
                                    .strikethrough(task.isCompleted)
                                    .lineLimit(1)
                                Spacer()
                                Text("\(task.durationMinutes)m")
                                    .font(NebliiTypography.caption)
                                    .foregroundStyle(NebliiColor.secondaryInk)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, NebliiSpacing.md)
                    .padding(.vertical, 10)
                    .background(NebliiColor.oledSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
            }
        }
    }
}
