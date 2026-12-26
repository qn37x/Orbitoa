import CoreLocation
import SwiftUI

/// Lightweight CoreLocation authorization helper for the Daily Brief weather row.
@Observable
@MainActor
private final class DailyBriefWeatherAuthHelper: NSObject, CLLocationManagerDelegate {
    var status: CLAuthorizationStatus
    private let manager: CLLocationManager

    override init() {
        let locationManager = CLLocationManager()
        self.manager = locationManager
        self.status = locationManager.authorizationStatus
        super.init()
        locationManager.delegate = self
    }

    func requestPermission() {
        manager.requestWhenInUseAuthorization()
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let updated = manager.authorizationStatus
        Task { @MainActor [weak self] in
            self?.status = updated
        }
    }
}

/// OLED Daily Brief summary sheet opened from the Today options menu.
public struct TodayDailyBriefSheet: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.dismiss) private var dismiss
    @State private var weatherAuth = DailyBriefWeatherAuthHelper()

    public let dayTitle: String
    public let monthYearTitle: String
    public let tasks: [NebliiTask]
    public let onStartFocus: (NebliiTask) -> Void
    public let onLogMood: () -> Void

    public init(
        dayTitle: String,
        monthYearTitle: String,
        tasks: [NebliiTask],
        onStartFocus: @escaping (NebliiTask) -> Void,
        onLogMood: @escaping () -> Void = {}
    ) {
        self.dayTitle = dayTitle
        self.monthYearTitle = monthYearTitle
        self.tasks = tasks
        self.onStartFocus = onStartFocus
        self.onLogMood = onLogMood
    }

    private var completedCount: Int { tasks.filter(\.isCompleted).count }
    private var remainingTasks: [NebliiTask] { tasks.filter { !$0.isCompleted } }
    private var totalPlannedMinutes: Int { tasks.reduce(0) { $0 + max(1, $1.durationMinutes) } }

    public var body: some View {
        VStack(spacing: 0) {
            headerBar
                .padding(.horizontal, NebliiSpacing.md)
                .padding(.top, NebliiSpacing.md)
                .padding(.bottom, NebliiSpacing.xs)

            ScrollView {
                VStack(alignment: .leading, spacing: NebliiSpacing.md) {
                    headlineBlock
                    metricsAndMoodRow
                    weatherCard
                    if remainingTasks.isEmpty {
                        emptyCard
                    } else {
                        upcomingListCard
                    }
                }
                .padding(.horizontal, NebliiSpacing.md)
                .padding(.bottom, NebliiSpacing.lg)
            }

            bottomCTA
                .padding(.horizontal, NebliiSpacing.md)
                .padding(.top, NebliiSpacing.xs)
                .padding(.bottom, NebliiSpacing.md)
        }
        .background(NebliiColor.canvas.ignoresSafeArea())
    }

    private var headerBar: some View {
        HStack {
            Text("\(dayTitle.uppercased()) • \(monthYearTitle)")
                .font(NebliiTypography.microLabel)
                .tracking(0.8)
                .foregroundStyle(NebliiColor.secondaryInk)

            Spacer()

            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(NebliiColor.primaryInk)
                    .frame(width: 36, height: 36)
                    .background(reduceTransparency ? NebliiColor.oledElevated : .clear, in: Circle())
                    .glassEffect(reduceTransparency ? .identity : .regular.interactive(), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close Daily Brief")
        }
    }

    private var headlineBlock: some View {
        VStack(alignment: .leading, spacing: NebliiSpacing.xxs) {
            Text("Your day at a glance")
                .font(NebliiTypography.sheetHeadline)
                .foregroundStyle(NebliiColor.primaryInk)

            Text(summarySubtitle)
                .font(NebliiTypography.bodyRegular)
                .foregroundStyle(NebliiColor.secondaryInk)
        }
    }

    private var metricsAndMoodRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: NebliiSpacing.xs) {
                statChip(
                    icon: "checklist",
                    label: "\(remainingTasks.count) left",
                    fill: NebliiColor.badgeSky
                )
                statChip(
                    icon: "checkmark.circle.fill",
                    label: "\(completedCount) done",
                    fill: NebliiColor.badgeSage
                )
                statChip(
                    icon: "clock.fill",
                    label: formattedMinutes(totalPlannedMinutes),
                    fill: NebliiColor.badgeCream
                )

                Button {
                    dismiss()
                    onLogMood()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "heart.circle.fill")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(NebliiColor.warmCream)
                        Text("Log mood")
                            .font(NebliiTypography.chipLabel)
                            .foregroundStyle(NebliiColor.primaryInk)
                    }
                    .padding(.horizontal, 14)
                    .frame(height: 38)
                    .background(NebliiColor.oledElevated, in: Capsule())
                    .overlay(Capsule().strokeBorder(NebliiColor.hairlineBorder, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Log mood")
            }
        }
    }

    private var weatherCard: some View {
        Button {
            if weatherAuth.status == .notDetermined {
                weatherAuth.requestPermission()
            }
        } label: {
            HStack(spacing: NebliiSpacing.sm) {
                Image(systemName: weatherIconName)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(NebliiColor.cosmicLatteInk)
                    .frame(width: 40, height: 40)
                    .background(NebliiColor.badgeButter, in: Circle())

                VStack(alignment: .leading, spacing: 2) {
                    Text(weatherTitle)
                        .font(NebliiTypography.cardTitle)
                        .foregroundStyle(NebliiColor.primaryInk)
                    Text(weatherSubtitle)
                        .font(NebliiTypography.cardSubtitle)
                        .foregroundStyle(NebliiColor.secondaryInk)
                }

                Spacer()

                if weatherAuth.status == .notDetermined {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(NebliiColor.warmCream)
                }
            }
            .padding(NebliiSpacing.md)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                NebliiColor.oledSurface,
                in: RoundedRectangle(cornerRadius: NebliiRadius.card, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: NebliiRadius.card, style: .continuous)
                    .strokeBorder(NebliiColor.hairlineBorder, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(weatherTitle)
    }

    private var upcomingListCard: some View {
        VStack(alignment: .leading, spacing: NebliiSpacing.sm) {
            Text("Up next")
                .font(NebliiTypography.sectionHeading)
                .foregroundStyle(NebliiColor.primaryInk)

            ForEach(remainingTasks.prefix(5)) { task in
                HStack(spacing: NebliiSpacing.sm) {
                    NebliiIconBadge(icon: task.emoji, color: task.badgeColor, size: 38)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(task.title)
                            .font(NebliiTypography.cardTitle)
                            .foregroundStyle(NebliiColor.primaryInk)
                            .lineLimit(1)
                        Text("\(task.section.menuTitle) • \(task.formattedDuration)")
                            .font(NebliiTypography.cardSubtitle)
                            .foregroundStyle(NebliiColor.secondaryInk)
                    }

                    Spacer()

                    Button {
                        dismiss()
                        onStartFocus(task)
                    } label: {
                        Image(systemName: "play.fill")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(NebliiColor.cosmicLatteInk)
                            .frame(width: 34, height: 34)
                            .background(NebliiColor.cosmicLatte, in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Start focus for \(task.title)")
                }
            }
        }
        .padding(NebliiSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            NebliiColor.oledSurface,
            in: RoundedRectangle(cornerRadius: NebliiRadius.card, style: .continuous)
        )
    }

    private var emptyCard: some View {
        VStack(spacing: NebliiSpacing.xs) {
            Text("All clear for \(dayTitle)")
                .font(NebliiTypography.cardTitle)
                .foregroundStyle(NebliiColor.primaryInk)
            Text("You have no remaining scheduled tasks today.")
                .font(NebliiTypography.bodyRegular)
                .foregroundStyle(NebliiColor.secondaryInk)
        }
        .padding(NebliiSpacing.lg)
        .frame(maxWidth: .infinity)
        .background(
            NebliiColor.oledSurface,
            in: RoundedRectangle(cornerRadius: NebliiRadius.card, style: .continuous)
        )
    }

    private var bottomCTA: some View {
        Button {
            dismiss()
        } label: {
            Text("Let's do the day")
                .font(NebliiTypography.ctaLabel)
                .foregroundStyle(NebliiColor.cosmicLatteInk)
                .frame(maxWidth: .infinity, minHeight: 54)
                .background(NebliiColor.cosmicLatte, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Let's do the day")
    }

    private func statChip(icon: String, label: String, fill: Color) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .bold))
            Text(label)
                .font(NebliiTypography.chipLabel)
        }
        .foregroundStyle(NebliiColor.cosmicLatteInk)
        .padding(.horizontal, 14)
        .frame(height: 38)
        .background(fill, in: Capsule())
    }

    private var summarySubtitle: String {
        if remainingTasks.isEmpty {
            return "Everything on your schedule is wrapped up."
        }
        let noun = remainingTasks.count == 1 ? "task" : "tasks"
        return "\(remainingTasks.count) \(noun) planned across \(formattedMinutes(totalPlannedMinutes))."
    }

    private var weatherIconName: String {
        switch weatherAuth.status {
        case .authorizedWhenInUse, .authorizedAlways:
            return "sun.max.fill"
        case .denied, .restricted:
            return "location.slash.fill"
        default:
            return "cloud.sun.fill"
        }
    }

    private var weatherTitle: String {
        switch weatherAuth.status {
        case .authorizedWhenInUse, .authorizedAlways:
            return "Local weather ready"
        case .denied, .restricted:
            return "Weather location disabled"
        default:
            return "Tap to give weather permission"
        }
    }

    private var weatherSubtitle: String {
        switch weatherAuth.status {
        case .authorizedWhenInUse, .authorizedAlways:
            return "Location access granted for daily weather updates"
        case .denied, .restricted:
            return "Enable Location in Settings to preview today's weather"
        default:
            return "See local conditions right inside your daily brief"
        }
    }

    private func formattedMinutes(_ minutes: Int) -> String {
        let hours = minutes / 60
        let remainder = minutes % 60
        if hours == 0 { return "\(remainder)m" }
        if remainder == 0 { return "\(hours)h" }
        return "\(hours)h \(remainder)m"
    }
}
