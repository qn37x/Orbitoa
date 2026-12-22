import SwiftUI

/// Hero card showcasing gentle streak momentum without streak shame.
struct ProgressStreakHeroCard: View {
    let currentStreakDays: Int
    let longestStreakDays: Int

    var body: some View {
        HStack(spacing: NebliiSpacing.md) {
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [NebliiColor.hex("#FF9E7D"), NebliiColor.hex("#FFE6D4")],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                Text("🔥")
                    .font(.system(size: 26))
            }
            .frame(width: 56, height: 56)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: NebliiSpacing.xxs) {
                Text("\(currentStreakDays)-day gentle streak")
                    .font(NebliiTypography.editorialHeadline)
                    .foregroundStyle(NebliiColor.primaryInk)

                Text("Best run: \(max(currentStreakDays, longestStreakDays)) days • Show up at your pace")
                    .font(NebliiTypography.caption)
                    .foregroundStyle(NebliiColor.secondaryInk)
            }

            Spacer(minLength: NebliiSpacing.xs)
        }
        .padding(NebliiSpacing.md)
        .nebliiCardStyle()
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

        VStack(alignment: .leading, spacing: NebliiSpacing.md) {
            HStack {
                VStack(alignment: .leading, spacing: NebliiSpacing.xxs) {
                    Text("Weekly completions")
                        .font(NebliiTypography.cardTitle)
                        .foregroundStyle(NebliiColor.primaryInk)
                    Text("\(completedCount) of \(totalCount) tasks (\(percent)%)")
                        .font(NebliiTypography.caption)
                        .foregroundStyle(NebliiColor.secondaryInk)
                }
                Spacer()
            }

            HStack(alignment: .bottom, spacing: NebliiSpacing.xs) {
                ForEach(stats) { stat in
                    dayColumn(stat)
                }
            }
            .frame(minHeight: 112)
        }
        .padding(NebliiSpacing.md)
        .nebliiCardStyle()
    }

    private func dayColumn(_ stat: ProgressDayStat) -> some View {
        let ratio = CGFloat(stat.completedCount) / CGFloat(peakCount)
        let barHeight = max(10, ratio * 68)

        return VStack(spacing: NebliiSpacing.xxs) {
            Text("\(stat.completedCount)")
                .font(NebliiTypography.caption)
                .foregroundStyle(
                    stat.completedCount > 0 ? NebliiColor.primaryInk : NebliiColor.tertiaryInk
                )

            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(
                    stat.completedCount > 0
                        ? NebliiColor.periwinkleAccent
                        : NebliiColor.lavenderSurface
                )
                .frame(height: barHeight)

            Text(stat.label)
                .font(NebliiTypography.caption)
                .foregroundStyle(NebliiColor.secondaryInk)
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
    let badgeColor: NebliiBadgeColor
    let title: String
    let valueText: String
    let detailText: String

    var body: some View {
        VStack(alignment: .leading, spacing: NebliiSpacing.sm) {
            NebliiIconBadge(icon: icon, color: badgeColor, size: 40)

            Text(valueText)
                .font(NebliiTypography.editorialHeadline)
                .foregroundStyle(NebliiColor.primaryInk)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(NebliiTypography.caption)
                    .fontWeight(.semibold)
                    .foregroundStyle(NebliiColor.primaryInk)

                Text(detailText)
                    .font(NebliiTypography.caption)
                    .foregroundStyle(NebliiColor.secondaryInk)
                    .lineLimit(1)
            }
        }
        .padding(NebliiSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .nebliiCardStyle()
        .accessibilityElement(children: .combine)
    }
}

/// Compact row displaying a single persisted `MoodReflection`.
struct ProgressMoodRowCard: View {
    let reflection: MoodReflection

    var body: some View {
        HStack(spacing: NebliiSpacing.sm) {
            CelestialMoodMiniBadge(
                mood: reflection.mood,
                size: 40
            )

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: NebliiSpacing.xs) {
                    Text(reflection.mood.displayName)
                        .font(NebliiTypography.cardTitle)
                        .foregroundStyle(NebliiColor.primaryInk)

                    Text("• Energy \(reflection.energyLevel)/5")
                        .font(NebliiTypography.caption)
                        .foregroundStyle(NebliiColor.secondaryInk)
                }

                if !reflection.note.isEmpty {
                    Text(reflection.note)
                        .font(NebliiTypography.cardSubtitle)
                        .foregroundStyle(NebliiColor.secondaryInk)
                        .lineLimit(2)
                } else {
                    Text(reflection.createdAt.formatted(date: .abbreviated, time: .shortened))
                        .font(NebliiTypography.caption)
                        .foregroundStyle(NebliiColor.tertiaryInk)
                }
            }

            Spacer(minLength: NebliiSpacing.xs)
        }
        .padding(NebliiSpacing.sm)
        .nebliiCardStyle()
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
                .fill(NebliiColor.hex("#141210"))
                .overlay(
                    Circle()
                        .strokeBorder(NebliiColor.divider, lineWidth: 1)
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
                    .fill(NebliiColor.hex("#110D0B"))
                    .overlay(
                        Circle()
                            .strokeBorder(NebliiColor.hex("#E89460"), lineWidth: 1.6)
                    )
                    .frame(width: coreSize, height: coreSize)

                Path { path in
                    path.move(to: CGPoint(x: size * 0.14, y: size * 0.18))
                    path.addLine(to: CGPoint(x: size * 0.30, y: size * 0.32))
                }
                .stroke(NebliiColor.hex("#F4A46A"), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
            } else {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                NebliiColor.moodOrbColor(for: step.rawValue),
                                NebliiColor.moodOrbColor(for: step.rawValue).opacity(0.65)
                            ],
                            center: .topLeading,
                            startRadius: 1,
                            endRadius: coreSize * 0.75
                        )
                    )
                    .frame(width: coreSize, height: coreSize)
            }

            Circle()
                .fill(NebliiColor.hex("#D46B42"))
                .frame(width: size * 0.14, height: size * 0.14)
                .offset(x: size * 0.25, y: -size * 0.22)
        }
    }
}
