import SwiftUI

/// Hero card showcasing gentle streak momentum without streak shame.
struct ProgressStreakHeroCard: View {
    let currentStreakDays: Int
    let longestStreakDays: Int

    var body: some View {
        HStack(spacing: LiviiSpacing.md) {
            ZStack {
                RoundedRectangle(cornerRadius: LiviiRadius.md, style: .continuous)
                    .fill(LiviiColor.cosmicLatte)
                    .overlay(
                        RoundedRectangle(cornerRadius: LiviiRadius.md, style: .continuous)
                            .strokeBorder(LiviiColor.hairlineBorder, lineWidth: 1)
                    )
                Image(systemName: "flame.fill")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(LiviiColor.cosmicLatteInk)
            }
            .frame(width: 56, height: 56)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: LiviiSpacing.xxs) {
                Text("\(currentStreakDays)-day gentle streak")
                    .font(LiviiTypography.editorialHeadline)
                    .foregroundStyle(LiviiColor.primaryInk)

                Text("Best run: \(max(currentStreakDays, longestStreakDays)) days • Show up at your pace")
                    .font(LiviiTypography.caption)
                    .foregroundStyle(LiviiColor.secondaryInk)
            }

            Spacer(minLength: LiviiSpacing.xs)
        }
        .padding(LiviiSpacing.md)
        .liviiCardStyle()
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

        VStack(alignment: .leading, spacing: LiviiSpacing.md) {
            HStack {
                VStack(alignment: .leading, spacing: LiviiSpacing.xxs) {
                    Text("Weekly completions")
                        .font(LiviiTypography.cardTitle)
                        .foregroundStyle(LiviiColor.primaryInk)
                    Text("\(completedCount) of \(totalCount) tasks (\(percent)%)")
                        .font(LiviiTypography.caption)
                        .foregroundStyle(LiviiColor.secondaryInk)
                }
                Spacer()
            }

            HStack(alignment: .bottom, spacing: LiviiSpacing.xs) {
                ForEach(stats) { stat in
                    dayColumn(stat)
                }
            }
            .frame(minHeight: 112)
        }
        .padding(LiviiSpacing.md)
        .liviiCardStyle()
    }

    private func dayColumn(_ stat: ProgressDayStat) -> some View {
        let ratio = CGFloat(stat.completedCount) / CGFloat(peakCount)
        let barHeight = max(10, ratio * 68)

        return VStack(spacing: LiviiSpacing.xxs) {
            Text("\(stat.completedCount)")
                .font(LiviiTypography.mono(size: 12, weight: .medium, relativeTo: .caption))
                .foregroundStyle(
                    stat.completedCount > 0 ? LiviiColor.primaryInk : LiviiColor.tertiaryInk
                )

            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(
                    stat.completedCount > 0
                        ? LiviiColor.periwinkleAccent
                        : LiviiColor.lavenderSurface
                )
                .frame(height: barHeight)

            Text(stat.label)
                .font(LiviiTypography.caption)
                .foregroundStyle(LiviiColor.secondaryInk)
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
    let badgeColor: LiviiBadgeColor
    let title: String
    let valueText: String
    let detailText: String

    var body: some View {
        VStack(alignment: .leading, spacing: LiviiSpacing.sm) {
            LiviiIconBadge(icon: icon, color: badgeColor, size: 40)

            Text(valueText)
                .font(LiviiTypography.editorialHeadline)
                .foregroundStyle(LiviiColor.primaryInk)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(LiviiTypography.caption)
                    .fontWeight(.semibold)
                    .foregroundStyle(LiviiColor.primaryInk)

                Text(detailText)
                    .font(LiviiTypography.caption)
                    .foregroundStyle(LiviiColor.secondaryInk)
                    .lineLimit(1)
            }
        }
        .padding(LiviiSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .liviiCardStyle()
        .accessibilityElement(children: .combine)
    }
}

/// Compact row displaying a single persisted `MoodReflection`.
struct ProgressMoodRowCard: View {
    let reflection: MoodReflection

    var body: some View {
        HStack(spacing: LiviiSpacing.sm) {
            CelestialMoodMiniBadge(
                mood: reflection.mood,
                size: 40
            )

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: LiviiSpacing.xs) {
                    Text(reflection.mood.displayName)
                        .font(LiviiTypography.cardTitle)
                        .foregroundStyle(LiviiColor.primaryInk)

                    Text("• Energy \(reflection.energyLevel)/5")
                        .font(LiviiTypography.caption)
                        .foregroundStyle(LiviiColor.secondaryInk)
                }

                if !reflection.note.isEmpty {
                    Text(reflection.note)
                        .font(LiviiTypography.cardSubtitle)
                        .foregroundStyle(LiviiColor.secondaryInk)
                        .lineLimit(2)
                } else {
                    Text(reflection.createdAt.formatted(date: .abbreviated, time: .shortened))
                        .font(LiviiTypography.caption)
                        .foregroundStyle(LiviiColor.tertiaryInk)
                }
            }

            Spacer(minLength: LiviiSpacing.xs)
        }
        .padding(LiviiSpacing.sm)
        .liviiCardStyle()
        .accessibilityElement(children: .combine)
    }
}

/// Compact Grok-Bot-styled Cosmic Latte squircle badge with minimalist pie-cut eyes for Progress mood rows.
public struct CelestialMoodMiniBadge: View {
    public let mood: MoodKind
    public let size: CGFloat

    public init(mood: MoodKind, size: CGFloat = 40) {
        self.mood = mood
        self.size = size
    }

    public var body: some View {
        let step = MoodCheckInStep.from(moodKind: mood)
        let shape = RoundedRectangle(cornerRadius: size * 0.30, style: .continuous)
        let fillColor = LiviiColor.moodOrbColor(for: step.rawValue)
        let eyeColor = step.rawValue <= 2 ? LiviiColor.cosmicLatte : LiviiColor.cosmicLatteInk
        let eyeWidth = max(3.5, size * 0.13)
        let eyeHeight = step.rawValue <= 2 ? max(3.5, size * 0.16) : max(5.5, size * 0.25)

        ZStack {
            shape
                .fill(fillColor)
                .overlay(shape.strokeBorder(LiviiColor.hairlineBorder, lineWidth: 1))

            HStack(spacing: size * 0.09) {
                MoodPieCutPillEyeView(
                    width: eyeWidth,
                    height: eyeHeight,
                    color: eyeColor,
                    notchAngleDegrees: -26,
                    notchSpanDegrees: 52
                )
                MoodPieCutPillEyeView(
                    width: eyeWidth * 0.95,
                    height: eyeHeight,
                    color: eyeColor,
                    notchAngleDegrees: -26,
                    notchSpanDegrees: 52
                )
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
