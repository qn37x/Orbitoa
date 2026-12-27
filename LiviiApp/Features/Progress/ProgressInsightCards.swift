import SwiftUI

/// Hero card showcasing gentle streak momentum without streak shame.
struct ProgressStreakHeroCard: View {
    let currentStreakDays: Int
    let longestStreakDays: Int

    var body: some View {
        HStack(spacing: LiviiSpacing.md) {
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [LiviiColor.hex("#FF9E7D"), LiviiColor.hex("#FFE6D4")],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                Text("🔥")
                    .font(.system(size: 26))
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
                .font(LiviiTypography.caption)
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

/// Compact non-animated celestial badge used in Progress mood reflection rows.
public struct CelestialMoodMiniBadge: View {
    public let mood: MoodKind
    public let size: CGFloat

    public init(mood: MoodKind, size: CGFloat = 40) {
        self.mood = mood
        self.size = size
    }

    public var body: some View {
        let step = MoodCheckInStep.from(moodKind: mood)
        ZStack {
            Circle()
                .fill(LiviiColor.hex("#141210"))
                .overlay(
                    Circle()
                        .strokeBorder(LiviiColor.divider, lineWidth: 1)
                )

            miniPlanet(for: step)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func miniPlanet(for step: MoodCheckInStep) -> some View {
        let coreSize = size * 0.56
        ZStack {
            if step == .veryUnpleasant {
                Circle()
                    .fill(LiviiColor.hex("#110D0B"))
                    .overlay(
                        Circle()
                            .strokeBorder(LiviiColor.hex("#E89460"), lineWidth: 1.6)
                    )
                    .frame(width: coreSize, height: coreSize)

                Path { path in
                    path.move(to: CGPoint(x: size * 0.14, y: size * 0.18))
                    path.addLine(to: CGPoint(x: size * 0.30, y: size * 0.32))
                }
                .stroke(LiviiColor.hex("#F4A46A"), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
            } else {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                LiviiColor.moodOrbColor(for: step.rawValue),
                                LiviiColor.moodOrbColor(for: step.rawValue).opacity(0.65)
                            ],
                            center: .topLeading,
                            startRadius: 1,
                            endRadius: coreSize * 0.75
                        )
                    )
                    .frame(width: coreSize, height: coreSize)
            }

            Circle()
                .fill(LiviiColor.hex("#D46B42"))
                .frame(width: size * 0.14, height: size * 0.14)
                .offset(x: size * 0.25, y: -size * 0.22)
        }
    }
}
