import SwiftUI

/// Compact OLED Daily Brief summary sheet opened from the Calendar options menu.
public struct TodayDailyBriefSheet: View {
    @Environment(\.dismiss) private var dismiss

    public let dayTitle: String
    public let monthYearTitle: String
    public let tasks: [OrbitoaTask]
    public let onStartFocus: (OrbitoaTask) -> Void

    public init(
        dayTitle: String,
        monthYearTitle: String,
        tasks: [OrbitoaTask],
        onStartFocus: @escaping (OrbitoaTask) -> Void
    ) {
        self.dayTitle = dayTitle
        self.monthYearTitle = monthYearTitle
        self.tasks = tasks
        self.onStartFocus = onStartFocus
    }

    private var completedCount: Int { tasks.filter(\.isCompleted).count }
    private var remainingTasks: [OrbitoaTask] { tasks.filter { !$0.isCompleted } }
    private var totalPlannedMinutes: Int { tasks.reduce(0) { $0 + max(1, $1.durationMinutes) } }

    public var body: some View {
        VStack(spacing: 0) {
            headerBar
                .padding(.horizontal, OrbitoaSpacing.md)
                .padding(.top, OrbitoaSpacing.md)
                .padding(.bottom, OrbitoaSpacing.sm)

            ScrollView {
                VStack(alignment: .leading, spacing: OrbitoaSpacing.md) {
                    summaryCard
                    if remainingTasks.isEmpty {
                        emptyCard
                    } else {
                        upcomingListCard
                    }
                }
                .padding(.horizontal, OrbitoaSpacing.md)
                .padding(.bottom, OrbitoaSpacing.xl)
            }
        }
        .background(OrbitoaColor.canvas.ignoresSafeArea())
        .preferredColorScheme(.dark)
    }

    private var headerBar: some View {
        HStack {
            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(OrbitoaColor.primaryInk)
                    .frame(width: 40, height: 40)
                    .orbitoaGlassCircle(isInteractive: true)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close Daily Brief")

            Spacer()

            Text("Your Daily Brief")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(OrbitoaColor.primaryInk)

            Spacer()

            Color.clear.frame(width: 40, height: 40)
        }
    }

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.sm) {
            HStack(spacing: OrbitoaSpacing.xs) {
                Image(systemName: "sunrise.fill")
                    .foregroundStyle(OrbitoaColor.warmCream)
                Text("\(dayTitle) • \(monthYearTitle)")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(OrbitoaColor.secondaryInk)
            }

            HStack(spacing: OrbitoaSpacing.md) {
                metricPill(title: "Planned", value: "\(tasks.count)")
                metricPill(title: "Completed", value: "\(completedCount)")
                metricPill(title: "Focus time", value: formattedMinutes(totalPlannedMinutes))
            }
        }
        .padding(OrbitoaSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(OrbitoaColor.oledSurface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var upcomingListCard: some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.sm) {
            Text("Up next")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(OrbitoaColor.primaryInk)

            ForEach(remainingTasks.prefix(5)) { task in
                HStack(spacing: OrbitoaSpacing.sm) {
                    OrbitoaIconBadge(icon: task.emoji, color: task.badgeColor, size: 36)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(task.title)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(OrbitoaColor.primaryInk)
                            .lineLimit(1)
                        Text("\(task.section.menuTitle) • \(task.formattedDuration)")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(OrbitoaColor.secondaryInk)
                    }

                    Spacer()

                    Button {
                        dismiss()
                        onStartFocus(task)
                    } label: {
                        Image(systemName: "play.fill")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(OrbitoaColor.invertedInk)
                            .frame(width: 32, height: 32)
                            .background(OrbitoaColor.warmCream, in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Start focus for \(task.title)")
                }
            }
        }
        .padding(OrbitoaSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(OrbitoaColor.oledSurface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var emptyCard: some View {
        VStack(spacing: OrbitoaSpacing.xs) {
            Text("All clear for \(dayTitle)")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(OrbitoaColor.primaryInk)
            Text("You have no remaining scheduled tasks today.")
                .font(.system(size: 14))
                .foregroundStyle(OrbitoaColor.secondaryInk)
        }
        .padding(OrbitoaSpacing.lg)
        .frame(maxWidth: .infinity)
        .background(OrbitoaColor.oledSurface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func metricPill(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(.system(size: 20, weight: .bold).monospacedDigit())
                .foregroundStyle(OrbitoaColor.primaryInk)
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(OrbitoaColor.secondaryInk)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func formattedMinutes(_ minutes: Int) -> String {
        let hours = minutes / 60
        let remainder = minutes % 60
        if hours == 0 { return "\(remainder)m" }
        if remainder == 0 { return "\(hours)h" }
        return "\(hours)h \(remainder)m"
    }
}
