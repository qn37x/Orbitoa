import SwiftUI

/// Interactive 7-day horizontal week strip with previous/next week navigation.
public struct TodayWeekStripView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public let days: [TodayWeekDay]
    public let onSelectDay: (Date) -> Void
    public let onPreviousWeek: () -> Void
    public let onNextWeek: () -> Void

    public init(
        days: [TodayWeekDay],
        onSelectDay: @escaping (Date) -> Void,
        onPreviousWeek: @escaping () -> Void,
        onNextWeek: @escaping () -> Void
    ) {
        self.days = days
        self.onSelectDay = onSelectDay
        self.onPreviousWeek = onPreviousWeek
        self.onNextWeek = onNextWeek
    }

    public var body: some View {
        HStack(spacing: YolloaSpacing.xxs) {
            weekChevronButton(
                systemImage: "chevron.left",
                label: "Previous week",
                action: onPreviousWeek
            )

            HStack(spacing: YolloaSpacing.xxs) {
                ForEach(days) { day in
                    dayCell(for: day)
                }
            }

            weekChevronButton(
                systemImage: "chevron.right",
                label: "Next week",
                action: onNextWeek
            )
        }
        .padding(.vertical, YolloaSpacing.xxs)
    }

    private func dayCell(for day: TodayWeekDay) -> some View {
        Button {
            if reduceMotion {
                onSelectDay(day.date)
            } else {
                withAnimation(.snappy(duration: 0.22)) {
                    onSelectDay(day.date)
                }
            }
        } label: {
            VStack(spacing: 4) {
                Text(day.weekdayLetter)
                    .font(YolloaTypography.caption)
                    .foregroundStyle(day.isSelected ? YolloaColor.periwinkleAccent : YolloaColor.secondaryInk)

                Text("\(day.dayNumber)")
                    .font(.system(.title3, design: .serif, weight: day.isSelected ? .bold : .medium))
                    .foregroundStyle(day.isSelected ? YolloaColor.primaryInk : YolloaColor.secondaryInk)

                Circle()
                    .fill(day.isToday ? YolloaColor.periwinkleAccent : Color.clear)
                    .frame(width: 5, height: 5)
                    .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, minHeight: 56)
            .padding(.vertical, 4)
            .background(
                RoundedRectangle(cornerRadius: YolloaRadius.md, style: .continuous)
                    .fill(day.isSelected ? YolloaColor.lavenderSurface : Color.clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: YolloaRadius.md, style: .continuous)
                    .strokeBorder(
                        day.isSelected ? YolloaColor.periwinkleAccent.opacity(0.45) : Color.clear,
                        lineWidth: 1
                    )
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityLabel(for: day))
        .accessibilityAddTraits(day.isSelected ? [.isSelected] : [])
        .accessibilityHint("Shows tasks planned for day \(day.dayNumber)")
    }

    private func weekChevronButton(
        systemImage: String,
        label: String,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            if reduceMotion {
                action()
            } else {
                withAnimation(.snappy(duration: 0.22)) {
                    action()
                }
            }
        } label: {
            Image(systemName: systemImage)
                .font(.system(.caption, weight: .bold))
                .foregroundStyle(YolloaColor.secondaryInk)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private func accessibilityLabel(for day: TodayWeekDay) -> String {
        let base = "\(day.weekdayLetter) \(day.dayNumber)"
        return day.isToday ? "\(base), Today" : base
    }
}
