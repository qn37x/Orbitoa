import SwiftUI

/// Interactive 7-day horizontal week strip with warm-cream selected pill and swipe navigation.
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
        HStack(spacing: 4) {
            ForEach(days) { day in
                dayCell(for: day)
            }
        }
        .padding(.vertical, LiviiSpacing.xxs)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 28, coordinateSpace: .local)
                .onEnded { value in
                    guard abs(value.translation.width) > abs(value.translation.height) else { return }
                    if value.translation.width < -28 {
                        performWeekStep(onNextWeek)
                    } else if value.translation.width > 28 {
                        performWeekStep(onPreviousWeek)
                    }
                }
        )
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment:
                performWeekStep(onNextWeek)
            case .decrement:
                performWeekStep(onPreviousWeek)
            @unknown default:
                break
            }
        }
    }

    private func dayCell(for day: TodayWeekDay) -> some View {
        Button {
            LiviiHaptics.selection()
            if reduceMotion {
                onSelectDay(day.date)
            } else {
                withAnimation(.snappy(duration: 0.22)) {
                    onSelectDay(day.date)
                }
            }
        } label: {
            VStack(spacing: 5) {
                Text(day.weekdayLetter)
                    .font(LiviiTypography.mono(size: 11, weight: day.isSelected ? .semibold : .medium, relativeTo: .caption2))
                    .foregroundStyle(day.isSelected ? LiviiColor.invertedInk : LiviiColor.secondaryInk)

                Text("\(day.dayNumber)")
                    .font(
                        LiviiTypography.display(
                            size: 20,
                            weight: day.isSelected ? .bold : .medium,
                            relativeTo: .title3
                        )
                        .monospacedDigit()
                    )
                    .foregroundStyle(day.isSelected ? LiviiColor.invertedInk : LiviiColor.secondaryInk)

                indicatorBar(for: day)
            }
            .frame(maxWidth: .infinity, minHeight: 68)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: LiviiRadius.md, style: .continuous)
                    .fill(day.isSelected ? LiviiColor.cosmicLatte : Color.clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: LiviiRadius.md, style: .continuous)
                    .strokeBorder(
                        !day.isSelected && day.isToday ? LiviiColor.controlBorder : Color.clear,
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

    @ViewBuilder
    private func indicatorBar(for day: TodayWeekDay) -> some View {
        if day.isSelected {
            Capsule()
                .fill(LiviiColor.invertedInk.opacity(0.85))
                .frame(width: 24, height: 2.5)
                .accessibilityHidden(true)
        } else if day.isToday {
            Circle()
                .fill(LiviiColor.warmCream.opacity(0.85))
                .frame(width: 4, height: 4)
                .accessibilityHidden(true)
        } else {
            Color.clear
                .frame(width: 24, height: 2.5)
                .accessibilityHidden(true)
        }
    }

    private func performWeekStep(_ action: @escaping () -> Void) {
        if reduceMotion {
            action()
        } else {
            withAnimation(.snappy(duration: 0.22)) {
                action()
            }
        }
    }

    private func accessibilityLabel(for day: TodayWeekDay) -> String {
        let base = "\(day.weekdayLetter) \(day.dayNumber)"
        return day.isToday ? "\(base), Today" : base
    }
}
