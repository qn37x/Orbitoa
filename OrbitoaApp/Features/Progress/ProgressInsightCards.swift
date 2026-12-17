import SwiftUI

/// Hero card showcasing gentle streak momentum without streak shame.
struct ProgressStreakHeroCard: View {
    let currentStreakDays: Int
    let longestStreakDays: Int
    let onOpenPaywall: () -> Void

    var body: some View {
        HStack(spacing: OrbitoaSpacing.md) {
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [OrbitoaColor.hex("#FF9E7D"), OrbitoaColor.hex("#FFE6D4")],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                Text("🔥")
                    .font(.system(size: 26))
            }
            .frame(width: 56, height: 56)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: OrbitoaSpacing.xxs) {
                Text("\(currentStreakDays)-day gentle streak")
                    .font(OrbitoaTypography.editorialHeadline)
                    .foregroundStyle(OrbitoaColor.primaryInk)

                Text("Best run: \(max(currentStreakDays, longestStreakDays)) days • Show up at your pace")
                    .font(OrbitoaTypography.caption)
                    .foregroundStyle(OrbitoaColor.secondaryInk)
            }

            Spacer(minLength: OrbitoaSpacing.xs)

            Button(action: onOpenPaywall) {
                Text("Pro")
                    .font(OrbitoaTypography.sectionPill)
                    .foregroundStyle(OrbitoaColor.periwinkleAccent)
                    .padding(.horizontal, OrbitoaSpacing.sm)
                    .frame(minWidth: 44, minHeight: 44)
                    .background(OrbitoaColor.lavenderSurface, in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Orbitoa Pro")
            .accessibilityHint("Opens Orbitoa Pro options")
        }
        .padding(OrbitoaSpacing.md)
        .orbitoaCardStyle()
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

        VStack(alignment: .leading, spacing: OrbitoaSpacing.md) {
            HStack {
                VStack(alignment: .leading, spacing: OrbitoaSpacing.xxs) {
                    Text("Weekly completions")
                        .font(OrbitoaTypography.cardTitle)
                        .foregroundStyle(OrbitoaColor.primaryInk)
                    Text("\(completedCount) of \(totalCount) tasks (\(percent)%)")
                        .font(OrbitoaTypography.caption)
                        .foregroundStyle(OrbitoaColor.secondaryInk)
                }
                Spacer()
            }

            HStack(alignment: .bottom, spacing: OrbitoaSpacing.xs) {
                ForEach(stats) { stat in
                    dayColumn(stat)
                }
            }
            .frame(minHeight: 112)
        }
        .padding(OrbitoaSpacing.md)
        .orbitoaCardStyle()
    }

    private func dayColumn(_ stat: ProgressDayStat) -> some View {
        let ratio = CGFloat(stat.completedCount) / CGFloat(peakCount)
        let barHeight = max(10, ratio * 68)

        return VStack(spacing: OrbitoaSpacing.xxs) {
            Text("\(stat.completedCount)")
                .font(OrbitoaTypography.caption)
                .foregroundStyle(
                    stat.completedCount > 0 ? OrbitoaColor.primaryInk : OrbitoaColor.tertiaryInk
                )

            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(
                    stat.completedCount > 0
                        ? OrbitoaColor.periwinkleAccent
                        : OrbitoaColor.lavenderSurface
                )
                .frame(height: barHeight)

            Text(stat.label)
                .font(OrbitoaTypography.caption)
                .foregroundStyle(OrbitoaColor.secondaryInk)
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
    let badgeColor: OrbitoaBadgeColor
    let title: String
    let valueText: String
    let detailText: String

    var body: some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.sm) {
            OrbitoaIconBadge(icon: icon, color: badgeColor, size: 40)

            Text(valueText)
                .font(OrbitoaTypography.editorialHeadline)
                .foregroundStyle(OrbitoaColor.primaryInk)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(OrbitoaTypography.caption)
                    .fontWeight(.semibold)
                    .foregroundStyle(OrbitoaColor.primaryInk)

                Text(detailText)
                    .font(OrbitoaTypography.caption)
                    .foregroundStyle(OrbitoaColor.secondaryInk)
                    .lineLimit(1)
            }
        }
        .padding(OrbitoaSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .orbitoaCardStyle()
        .accessibilityElement(children: .combine)
    }
}

/// Compact row displaying a single persisted `MoodReflection`.
struct ProgressMoodRowCard: View {
    let reflection: MoodReflection

    var body: some View {
        HStack(spacing: OrbitoaSpacing.sm) {
            OrbitoaIconBadge(
                icon: reflection.mood.emoji,
                color: reflection.mood.badgeColor,
                size: 40
            )

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: OrbitoaSpacing.xs) {
                    Text(reflection.mood.displayName)
                        .font(OrbitoaTypography.cardTitle)
                        .foregroundStyle(OrbitoaColor.primaryInk)

                    Text("• Energy \(reflection.energyLevel)/5")
                        .font(OrbitoaTypography.caption)
                        .foregroundStyle(OrbitoaColor.secondaryInk)
                }

                if !reflection.note.isEmpty {
                    Text(reflection.note)
                        .font(OrbitoaTypography.cardSubtitle)
                        .foregroundStyle(OrbitoaColor.secondaryInk)
                        .lineLimit(2)
                } else {
                    Text(reflection.createdAt.formatted(date: .abbreviated, time: .shortened))
                        .font(OrbitoaTypography.caption)
                        .foregroundStyle(OrbitoaColor.tertiaryInk)
                }
            }

            Spacer(minLength: OrbitoaSpacing.xs)
        }
        .padding(OrbitoaSpacing.sm)
        .orbitoaCardStyle()
        .accessibilityElement(children: .combine)
    }
}
