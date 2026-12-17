import SwiftUI

/// Collectible trophies grid section displaying misty locked, unlock-ready, and luminous unlocked orbs.
struct ProgressTrophiesSection: View {
    let trophies: [TrophyRecord]
    let tasks: [YolloaTask]
    let sessions: [FocusSessionRecord]
    let reflections: [MoodReflection]
    let viewModel: ProgressViewModel
    let onSelectTrophy: (TrophyRecord) -> Void

    private let trophyColumns = [
        GridItem(.flexible(), spacing: YolloaSpacing.sm),
        GridItem(.flexible(), spacing: YolloaSpacing.sm),
        GridItem(.flexible(), spacing: YolloaSpacing.sm)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: YolloaSpacing.sm) {
            HStack {
                Text("Collectible Trophies")
                    .font(YolloaTypography.editorialHeadline)
                    .foregroundStyle(YolloaColor.primaryInk)

                Spacer()

                Text("\(viewModel.summary.unlockedTrophyCount) / \(viewModel.summary.totalTrophyCount)")
                    .font(YolloaTypography.sectionPill)
                    .foregroundStyle(YolloaColor.periwinkleAccent)
                    .padding(.horizontal, YolloaSpacing.sm)
                    .padding(.vertical, YolloaSpacing.xxs)
                    .background(YolloaColor.lavenderSurface, in: Capsule())
            }

            if trophies.isEmpty {
                Text("Complete tasks or log mood reflections to start illuminating your trophy orbs.")
                    .font(YolloaTypography.cardSubtitle)
                    .foregroundStyle(YolloaColor.secondaryInk)
                    .padding(YolloaSpacing.md)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .yolloaCardStyle()
            } else {
                LazyVGrid(columns: trophyColumns, spacing: YolloaSpacing.md) {
                    ForEach(trophies) { trophy in
                        trophyTile(for: trophy)
                    }
                }
                .padding(YolloaSpacing.md)
                .yolloaCardStyle()
            }
        }
    }

    private func trophyTile(for trophy: TrophyRecord) -> some View {
        let ready = viewModel.isTrophyUnlockReady(
            trophy,
            tasks: tasks,
            sessions: sessions,
            reflections: reflections
        )
        let progress = viewModel.effectiveProgressCount(
            for: trophy,
            tasks: tasks,
            sessions: sessions,
            reflections: reflections
        )
        let requirement = max(1, trophy.kind.unlockRequirement)
        let fraction = trophy.isUnlocked ? 1.0 : Double(progress) / Double(requirement)
        let title = trophy.kind == .ignition ? "Ignition" : trophy.kind.title

        return Button {
            onSelectTrophy(trophy)
        } label: {
            VStack(spacing: YolloaSpacing.xs) {
                ProgressTrophyOrbView(
                    kind: trophy.kind,
                    isUnlocked: trophy.isUnlocked,
                    isUnlockReady: ready,
                    progressFraction: fraction,
                    size: 76
                )

                Text(title)
                    .font(YolloaTypography.caption)
                    .fontWeight(.semibold)
                    .foregroundStyle(YolloaColor.primaryInk)
                    .lineLimit(1)

                Text(statusLabel(trophy: trophy, isReady: ready, progress: progress, requirement: requirement))
                    .font(YolloaTypography.caption)
                    .foregroundStyle(
                        ready ? YolloaColor.periwinkleAccent : YolloaColor.secondaryInk
                    )
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, minHeight: 44)
            .padding(.vertical, YolloaSpacing.xs)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title) trophy")
        .accessibilityValue(
            trophy.isUnlocked
                ? "Unlocked"
                : (ready ? "Ready to unlock" : "\(min(progress, requirement)) of \(requirement)")
        )
        .accessibilityHint("Opens trophy details")
    }

    private func statusLabel(
        trophy: TrophyRecord,
        isReady: Bool,
        progress: Int,
        requirement: Int
    ) -> String {
        if trophy.isUnlocked {
            return "Unlocked"
        }
        if isReady {
            return "Ready!"
        }
        return "\(min(progress, requirement))/\(requirement)"
    }
}

/// Preview strip of neuroinclusive Learn Hub micro-guides inside the Progress tab.
struct ProgressLearnPreviewSection: View {
    let onOpenLesson: ((UUID) -> Void)?

    init(onOpenLesson: ((UUID) -> Void)? = nil) {
        self.onOpenLesson = onOpenLesson
    }

    var body: some View {
        VStack(alignment: .leading, spacing: YolloaSpacing.sm) {
            HStack {
                Text("Learn Hub")
                    .font(YolloaTypography.editorialHeadline)
                    .foregroundStyle(YolloaColor.primaryInk)

                Spacer()

                NavigationLink {
                    LearnHubView(onSelectLesson: onOpenLesson)
                } label: {
                    Text("See all")
                        .font(YolloaTypography.caption)
                        .fontWeight(.bold)
                        .foregroundStyle(YolloaColor.periwinkleAccent)
                        .frame(minWidth: 44, minHeight: 44)
                }
                .accessibilityLabel("See all Learn Hub guides")
            }

            ForEach(Array(LearnCatalog.allLessons.prefix(3))) { lesson in
                if let onOpenLesson {
                    Button {
                        onOpenLesson(lesson.id)
                    } label: {
                        lessonPreviewCard(lesson)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(lesson.title), \(lesson.readMinutes) minute read")
                } else {
                    NavigationLink {
                        LearnArticleDetailView(lesson: lesson)
                    } label: {
                        lessonPreviewCard(lesson)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(lesson.title), \(lesson.readMinutes) minute read")
                }
            }
        }
    }

    private func lessonPreviewCard(_ lesson: LearnLesson) -> some View {
        HStack(spacing: YolloaSpacing.md) {
            YolloaIconBadge(icon: lesson.emoji, color: lesson.badgeColor, size: 44)

            VStack(alignment: .leading, spacing: 2) {
                Text(lesson.title)
                    .font(YolloaTypography.cardTitle)
                    .foregroundStyle(YolloaColor.primaryInk)
                    .lineLimit(1)

                Text("\(lesson.category.displayTitle) • \(lesson.readMinutes) min read")
                    .font(YolloaTypography.caption)
                    .foregroundStyle(YolloaColor.secondaryInk)
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.system(.caption, weight: .bold))
                .foregroundStyle(YolloaColor.tertiaryInk)
                .accessibilityHidden(true)
        }
        .padding(YolloaSpacing.md)
        .yolloaCardStyle()
    }
}
