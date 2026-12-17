import SwiftUI

/// Collectible trophies grid section displaying misty locked, unlock-ready, and luminous unlocked orbs.
struct ProgressTrophiesSection: View {
    let trophies: [TrophyRecord]
    let tasks: [OrbitoaTask]
    let sessions: [FocusSessionRecord]
    let reflections: [MoodReflection]
    let viewModel: ProgressViewModel
    let onSelectTrophy: (TrophyRecord) -> Void

    private let trophyColumns = [
        GridItem(.flexible(), spacing: OrbitoaSpacing.sm),
        GridItem(.flexible(), spacing: OrbitoaSpacing.sm),
        GridItem(.flexible(), spacing: OrbitoaSpacing.sm)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.sm) {
            HStack {
                Text("Collectible Trophies")
                    .font(OrbitoaTypography.editorialHeadline)
                    .foregroundStyle(OrbitoaColor.primaryInk)

                Spacer()

                Text("\(viewModel.summary.unlockedTrophyCount) / \(viewModel.summary.totalTrophyCount)")
                    .font(OrbitoaTypography.sectionPill)
                    .foregroundStyle(OrbitoaColor.periwinkleAccent)
                    .padding(.horizontal, OrbitoaSpacing.sm)
                    .padding(.vertical, OrbitoaSpacing.xxs)
                    .background(OrbitoaColor.lavenderSurface, in: Capsule())
            }

            if trophies.isEmpty {
                Text("Complete tasks or log mood reflections to start illuminating your trophy orbs.")
                    .font(OrbitoaTypography.cardSubtitle)
                    .foregroundStyle(OrbitoaColor.secondaryInk)
                    .padding(OrbitoaSpacing.md)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .orbitoaCardStyle()
            } else {
                LazyVGrid(columns: trophyColumns, spacing: OrbitoaSpacing.md) {
                    ForEach(trophies) { trophy in
                        trophyTile(for: trophy)
                    }
                }
                .padding(OrbitoaSpacing.md)
                .orbitoaCardStyle()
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
            VStack(spacing: OrbitoaSpacing.xs) {
                ProgressTrophyOrbView(
                    kind: trophy.kind,
                    isUnlocked: trophy.isUnlocked,
                    isUnlockReady: ready,
                    progressFraction: fraction,
                    size: 76
                )

                Text(title)
                    .font(OrbitoaTypography.caption)
                    .fontWeight(.semibold)
                    .foregroundStyle(OrbitoaColor.primaryInk)
                    .lineLimit(1)

                Text(statusLabel(trophy: trophy, isReady: ready, progress: progress, requirement: requirement))
                    .font(OrbitoaTypography.caption)
                    .foregroundStyle(
                        ready ? OrbitoaColor.periwinkleAccent : OrbitoaColor.secondaryInk
                    )
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, minHeight: 44)
            .padding(.vertical, OrbitoaSpacing.xs)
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
        VStack(alignment: .leading, spacing: OrbitoaSpacing.sm) {
            HStack {
                Text("Learn Hub")
                    .font(OrbitoaTypography.editorialHeadline)
                    .foregroundStyle(OrbitoaColor.primaryInk)

                Spacer()

                NavigationLink {
                    LearnHubView(onSelectLesson: onOpenLesson)
                } label: {
                    Text("See all")
                        .font(OrbitoaTypography.caption)
                        .fontWeight(.bold)
                        .foregroundStyle(OrbitoaColor.periwinkleAccent)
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
        HStack(spacing: OrbitoaSpacing.md) {
            OrbitoaIconBadge(icon: lesson.emoji, color: lesson.badgeColor, size: 44)

            VStack(alignment: .leading, spacing: 2) {
                Text(lesson.title)
                    .font(OrbitoaTypography.cardTitle)
                    .foregroundStyle(OrbitoaColor.primaryInk)
                    .lineLimit(1)

                Text("\(lesson.category.displayTitle) • \(lesson.readMinutes) min read")
                    .font(OrbitoaTypography.caption)
                    .foregroundStyle(OrbitoaColor.secondaryInk)
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.system(.caption, weight: .bold))
                .foregroundStyle(OrbitoaColor.tertiaryInk)
                .accessibilityHidden(true)
        }
        .padding(OrbitoaSpacing.md)
        .orbitoaCardStyle()
    }
}
