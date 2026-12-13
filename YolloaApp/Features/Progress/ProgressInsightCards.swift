import SwiftUI

/// Hero card showcasing gentle streak momentum without streak shame.
struct ProgressStreakHeroCard: View {
    let currentStreakDays: Int
    let longestStreakDays: Int
    let onOpenPaywall: () -> Void

    var body: some View {
        HStack(spacing: YolloaSpacing.md) {
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [YolloaColor.hex("#FF9E7D"), YolloaColor.hex("#FFE6D4")],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                Text("🔥")
                    .font(.system(size: 26))
            }
            .frame(width: 56, height: 56)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: YolloaSpacing.xxs) {
                Text("\(currentStreakDays)-day gentle streak")
                    .font(YolloaTypography.editorialHeadline)
                    .foregroundStyle(YolloaColor.primaryInk)

                Text("Best run: \(max(currentStreakDays, longestStreakDays)) days • Show up at your pace")
                    .font(YolloaTypography.caption)
                    .foregroundStyle(YolloaColor.secondaryInk)
            }

            Spacer(minLength: YolloaSpacing.xs)

            Button(action: onOpenPaywall) {
                Text("Pro")
                    .font(YolloaTypography.sectionPill)
                    .foregroundStyle(YolloaColor.periwinkleAccent)
                    .padding(.horizontal, YolloaSpacing.sm)
                    .frame(minWidth: 44, minHeight: 44)
                    .background(YolloaColor.lavenderSurface, in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Yolloa Pro")
            .accessibilityHint("Opens Yolloa Pro options")
        }
        .padding(YolloaSpacing.md)
        .yolloaCardStyle()
    }
}

/// 7-day completion bar chart built from `ProgressDayStat` buckets.
struct ProgressWeeklyBarsCard: View {
    let stats: [ProgressDayStat]
    let completedCount: Int
    let totalCount: Int
    let completionRate: Double

    private var peakCount: Int {
        max(1, stats.map(\.completedCount).max() ?? 1)
    }

    var body: some View {
        let percent = Int((completionRate * 100).rounded())

        VStack(alignment: .leading, spacing: YolloaSpacing.md) {
            HStack {
                VStack(alignment: .leading, spacing: YolloaSpacing.xxs) {
                    Text("Weekly completions")
                        .font(YolloaTypography.cardTitle)
                        .foregroundStyle(YolloaColor.primaryInk)
                    Text("\(completedCount) of \(totalCount) tasks (\(percent)%)")
                        .font(YolloaTypography.caption)
                        .foregroundStyle(YolloaColor.secondaryInk)
                }
                Spacer()
            }

            HStack(alignment: .bottom, spacing: YolloaSpacing.xs) {
                ForEach(stats) { stat in
                    dayColumn(stat)
                }
            }
            .frame(minHeight: 112)
        }
        .padding(YolloaSpacing.md)
        .yolloaCardStyle()
    }

    private func dayColumn(_ stat: ProgressDayStat) -> some View {
        let ratio = CGFloat(stat.completedCount) / CGFloat(peakCount)
        let barHeight = max(10, ratio * 68)

        return VStack(spacing: YolloaSpacing.xxs) {
            Text("\(stat.completedCount)")
                .font(YolloaTypography.caption)
                .foregroundStyle(
                    stat.completedCount > 0 ? YolloaColor.primaryInk : YolloaColor.tertiaryInk
                )

            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(
                    stat.completedCount > 0
                        ? YolloaColor.periwinkleAccent
                        : YolloaColor.lavenderSurface
                )
                .frame(height: barHeight)

            Text(stat.label)
                .font(YolloaTypography.caption)
                .foregroundStyle(YolloaColor.secondaryInk)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(stat.label), \(stat.completedCount) completed tasks")
    }
}

/// Compact summary tile used for focus minutes and mood energy metrics.
struct ProgressSummaryTileCard: View {
    let icon: String
    let badgeColor: YolloaBadgeColor
    let title: String
    let valueText: String
    let detailText: String

    var body: some View {
        VStack(alignment: .leading, spacing: YolloaSpacing.sm) {
            YolloaIconBadge(icon: icon, color: badgeColor, size: 40)

            Text(valueText)
                .font(YolloaTypography.editorialHeadline)
                .foregroundStyle(YolloaColor.primaryInk)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(YolloaTypography.caption)
                    .fontWeight(.semibold)
                    .foregroundStyle(YolloaColor.primaryInk)

                Text(detailText)
                    .font(YolloaTypography.caption)
                    .foregroundStyle(YolloaColor.secondaryInk)
                    .lineLimit(1)
            }
        }
        .padding(YolloaSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .yolloaCardStyle()
        .accessibilityElement(children: .combine)
    }
}

/// Compact row displaying a single persisted `MoodReflection`.
struct ProgressMoodRowCard: View {
    let reflection: MoodReflection

    var body: some View {
        HStack(spacing: YolloaSpacing.sm) {
            YolloaIconBadge(
                icon: reflection.mood.emoji,
                color: reflection.mood.badgeColor,
                size: 40
            )

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: YolloaSpacing.xs) {
                    Text(reflection.mood.displayName)
                        .font(YolloaTypography.cardTitle)
                        .foregroundStyle(YolloaColor.primaryInk)

                    Text("• Energy \(reflection.energyLevel)/5")
                        .font(YolloaTypography.caption)
                        .foregroundStyle(YolloaColor.secondaryInk)
                }

                if !reflection.note.isEmpty {
                    Text(reflection.note)
                        .font(YolloaTypography.cardSubtitle)
                        .foregroundStyle(YolloaColor.secondaryInk)
                        .lineLimit(2)
                } else {
                    Text(reflection.createdAt.formatted(date: .abbreviated, time: .shortened))
                        .font(YolloaTypography.caption)
                        .foregroundStyle(YolloaColor.tertiaryInk)
                }
            }

            Spacer(minLength: YolloaSpacing.xs)
        }
        .padding(YolloaSpacing.sm)
        .yolloaCardStyle()
        .accessibilityElement(children: .combine)
    }
}
