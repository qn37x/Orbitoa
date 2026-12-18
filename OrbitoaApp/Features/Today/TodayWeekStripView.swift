import SwiftUI

/// Interactive 7-day horizontal week strip with previous/next week navigation and sans-serif OLED styling.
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
        HStack(spacing: OrbitoaSpacing.xxs) {
            weekChevronButton(
                systemImage: "chevron.left",
                label: "Previous week",
                action: onPreviousWeek
            )

            HStack(spacing: OrbitoaSpacing.xxs) {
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
        .padding(.vertical, OrbitoaSpacing.xxs)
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
                    .font(OrbitoaTypography.caption)
                    .foregroundStyle(day.isSelected ? OrbitoaColor.warmCream : OrbitoaColor.secondaryInk)

                Text("\(day.dayNumber)")
                    .font(.system(.title3, design: .default, weight: day.isSelected ? .bold : .medium))
                    .foregroundStyle(day.isSelected ? OrbitoaColor.primaryInk : OrbitoaColor.secondaryInk)
                    .monospacedDigit()

                Capsule()
                    .fill(day.isToday || day.isSelected ? OrbitoaColor.warmCream : Color.clear)
                    .frame(width: day.isSelected ? 18 : 6, height: 2.5)
                    .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, minHeight: 56)
            .padding(.vertical, 4)
            .background(
                RoundedRectangle(cornerRadius: OrbitoaRadius.md, style: .continuous)
                    .fill(day.isSelected ? OrbitoaColor.oledElevated : Color.clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: OrbitoaRadius.md, style: .continuous)
                    .strokeBorder(
                        day.isSelected ? OrbitoaColor.divider : Color.clear,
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
                .foregroundStyle(OrbitoaColor.secondaryInk)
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
