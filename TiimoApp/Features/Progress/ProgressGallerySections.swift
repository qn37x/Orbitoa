import SwiftUI

/// Collectible trophies grid section displaying misty locked, unlock-ready, and luminous unlocked orbs.
struct ProgressTrophiesSection: View {
    let trophies: [TrophyRecord]
    let tasks: [TiimoTask]
    let sessions: [FocusSessionRecord]
    let reflections: [MoodReflection]
    let viewModel: ProgressViewModel
    let onSelectTrophy: (TrophyRecord) -> Void

    private let trophyColumns = [
        GridItem(.flexible(), spacing: TiimoSpacing.sm),
        GridItem(.flexible(), spacing: TiimoSpacing.sm),
        GridItem(.flexible(), spacing: TiimoSpacing.sm)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: TiimoSpacing.sm) {
            HStack {
                Text("Collectible Trophies")
                    .font(TiimoTypography.editorialHeadline)
                    .foregroundStyle(TiimoColor.primaryInk)

                Spacer()

                Text("\(viewModel.summary.unlockedTrophyCount) / \(viewModel.summary.totalTrophyCount)")
                    .font(TiimoTypography.sectionPill)
                    .foregroundStyle(TiimoColor.periwinkleAccent)
                    .padding(.horizontal, TiimoSpacing.sm)
                    .padding(.vertical, TiimoSpacing.xxs)
                    .background(TiimoColor.lavenderSurface, in: Capsule())
            }

            if trophies.isEmpty {
                Text("Complete tasks or log mood reflections to start illuminating your trophy orbs.")
                    .font(TiimoTypography.cardSubtitle)
                    .foregroundStyle(TiimoColor.secondaryInk)
                    .padding(TiimoSpacing.md)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .tiimoCardStyle()
            } else {
                LazyVGrid(columns: trophyColumns, spacing: TiimoSpacing.md) {
                    ForEach(trophies) { trophy in
                        trophyTile(for: trophy)
                    }
                }
                .padding(TiimoSpacing.md)
                .tiimoCardStyle()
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
            VStack(spacing: TiimoSpacing.xs) {
                ProgressTrophyOrbView(
                    kind: trophy.kind,
                    isUnlocked: trophy.isUnlocked,
                    isUnlockReady: ready,
                    progressFraction: fraction,
                    size: 76
                )

                Text(title)
                    .font(TiimoTypography.caption)
                    .fontWeight(.semibold)
                    .foregroundStyle(TiimoColor.primaryInk)
                    .lineLimit(1)

                Text(statusLabel(trophy: trophy, isReady: ready, progress: progress, requirement: requirement))
                    .font(TiimoTypography.caption)
                    .foregroundStyle(
                        ready ? TiimoColor.periwinkleAccent : TiimoColor.secondaryInk
                    )
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, minHeight: 44)
            .padding(.vertical, TiimoSpacing.xs)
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
        VStack(alignment: .leading, spacing: TiimoSpacing.sm) {
            HStack {
                Text("Learn Hub")
                    .font(TiimoTypography.editorialHeadline)
                    .foregroundStyle(TiimoColor.primaryInk)

                Spacer()

                NavigationLink {
                    LearnHubView(onSelectLesson: onOpenLesson)
                } label: {
                    Text("See all")
                        .font(TiimoTypography.caption)
                        .fontWeight(.bold)
                        .foregroundStyle(TiimoColor.periwinkleAccent)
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
        HStack(spacing: TiimoSpacing.md) {
            TiimoIconBadge(icon: lesson.emoji, color: lesson.badgeColor, size: 44)

            VStack(alignment: .leading, spacing: 2) {
                Text(lesson.title)
                    .font(TiimoTypography.cardTitle)
                    .foregroundStyle(TiimoColor.primaryInk)
                    .lineLimit(1)

                Text("\(lesson.category.displayTitle) • \(lesson.readMinutes) min read")
                    .font(TiimoTypography.caption)
                    .foregroundStyle(TiimoColor.secondaryInk)
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.system(.caption, weight: .bold))
                .foregroundStyle(TiimoColor.tertiaryInk)
                .accessibilityHidden(true)
        }
        .padding(TiimoSpacing.md)
        .tiimoCardStyle()
    }
}
