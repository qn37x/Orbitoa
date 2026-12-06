import SwiftUI

/// Hero card showcasing gentle streak momentum without streak shame.
struct ProgressStreakHeroCard: View {
    let currentStreakDays: Int
    let longestStreakDays: Int
    let onOpenPaywall: () -> Void

    var body: some View {
        HStack(spacing: TiimoSpacing.md) {
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [TiimoColor.hex("#FF9E7D"), TiimoColor.hex("#FFE6D4")],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                Text("🔥")
                    .font(.system(size: 26))
            }
            .frame(width: 56, height: 56)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: TiimoSpacing.xxs) {
                Text("\(currentStreakDays)-day gentle streak")
                    .font(TiimoTypography.editorialHeadline)
                    .foregroundStyle(TiimoColor.primaryInk)

                Text("Best run: \(max(currentStreakDays, longestStreakDays)) days • Show up at your pace")
                    .font(TiimoTypography.caption)
                    .foregroundStyle(TiimoColor.secondaryInk)
            }

            Spacer(minLength: TiimoSpacing.xs)

            Button(action: onOpenPaywall) {
                Text("Pro")
                    .font(TiimoTypography.sectionPill)
                    .foregroundStyle(TiimoColor.periwinkleAccent)
                    .padding(.horizontal, TiimoSpacing.sm)
                    .frame(minWidth: 44, minHeight: 44)
                    .background(TiimoColor.lavenderSurface, in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Tiimo Pro")
            .accessibilityHint("Opens Tiimo Pro options")
        }
        .padding(TiimoSpacing.md)
        .tiimoCardStyle()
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

        VStack(alignment: .leading, spacing: TiimoSpacing.md) {
            HStack {
                VStack(alignment: .leading, spacing: TiimoSpacing.xxs) {
                    Text("Weekly completions")
                        .font(TiimoTypography.cardTitle)
                        .foregroundStyle(TiimoColor.primaryInk)
                    Text("\(completedCount) of \(totalCount) tasks (\(percent)%)")
                        .font(TiimoTypography.caption)
                        .foregroundStyle(TiimoColor.secondaryInk)
                }
                Spacer()
            }

            HStack(alignment: .bottom, spacing: TiimoSpacing.xs) {
                ForEach(stats) { stat in
                    dayColumn(stat)
                }
            }
            .frame(minHeight: 112)
        }
        .padding(TiimoSpacing.md)
        .tiimoCardStyle()
    }

    private func dayColumn(_ stat: ProgressDayStat) -> some View {
        let ratio = CGFloat(stat.completedCount) / CGFloat(peakCount)
        let barHeight = max(10, ratio * 68)

        return VStack(spacing: TiimoSpacing.xxs) {
            Text("\(stat.completedCount)")
                .font(TiimoTypography.caption)
                .foregroundStyle(
                    stat.completedCount > 0 ? TiimoColor.primaryInk : TiimoColor.tertiaryInk
                )

            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(
                    stat.completedCount > 0
                        ? TiimoColor.periwinkleAccent
                        : TiimoColor.lavenderSurface
                )
                .frame(height: barHeight)

            Text(stat.label)
                .font(TiimoTypography.caption)
                .foregroundStyle(TiimoColor.secondaryInk)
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
    let badgeColor: TiimoBadgeColor
    let title: String
    let valueText: String
    let detailText: String

    var body: some View {
        VStack(alignment: .leading, spacing: TiimoSpacing.sm) {
            TiimoIconBadge(icon: icon, color: badgeColor, size: 40)

            Text(valueText)
                .font(TiimoTypography.editorialHeadline)
                .foregroundStyle(TiimoColor.primaryInk)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(TiimoTypography.caption)
                    .fontWeight(.semibold)
                    .foregroundStyle(TiimoColor.primaryInk)

                Text(detailText)
                    .font(TiimoTypography.caption)
                    .foregroundStyle(TiimoColor.secondaryInk)
                    .lineLimit(1)
            }
        }
        .padding(TiimoSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .tiimoCardStyle()
        .accessibilityElement(children: .combine)
    }
}

/// Compact row displaying a single persisted `MoodReflection`.
struct ProgressMoodRowCard: View {
    let reflection: MoodReflection

    var body: some View {
        HStack(spacing: TiimoSpacing.sm) {
            TiimoIconBadge(
                icon: reflection.mood.emoji,
                color: reflection.mood.badgeColor,
                size: 40
            )

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: TiimoSpacing.xs) {
                    Text(reflection.mood.displayName)
                        .font(TiimoTypography.cardTitle)
                        .foregroundStyle(TiimoColor.primaryInk)

                    Text("• Energy \(reflection.energyLevel)/5")
                        .font(TiimoTypography.caption)
                        .foregroundStyle(TiimoColor.secondaryInk)
                }

                if !reflection.note.isEmpty {
                    Text(reflection.note)
                        .font(TiimoTypography.cardSubtitle)
                        .foregroundStyle(TiimoColor.secondaryInk)
                        .lineLimit(2)
                } else {
                    Text(reflection.createdAt.formatted(date: .abbreviated, time: .shortened))
                        .font(TiimoTypography.caption)
                        .foregroundStyle(TiimoColor.tertiaryInk)
                }
            }

            Spacer(minLength: TiimoSpacing.xs)
        }
        .padding(TiimoSpacing.sm)
        .tiimoCardStyle()
        .accessibilityElement(children: .combine)
    }
}
