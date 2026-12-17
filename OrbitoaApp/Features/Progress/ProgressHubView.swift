import SwiftData
import SwiftUI

/// Primary Progress tab dashboard uniting streaks, weekly analytics, moods, trophies, and Learn Hub.
public struct ProgressHubView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \YolloaTask.createdAt, order: .reverse) private var tasks: [YolloaTask]
    @Query(sort: \FocusSessionRecord.startedAt, order: .reverse) private var sessions: [FocusSessionRecord]
    @Query(sort: \MoodReflection.createdAt, order: .reverse) private var reflections: [MoodReflection]
    @Query private var trophies: [TrophyRecord]
    @Query private var profiles: [UserProfile]

    @State private var fallbackViewModel = ProgressViewModel()
    private let injectedViewModel: ProgressViewModel?

    private let onOpenSettings: () -> Void
    private let onOpenPaywall: () -> Void
    private let onOpenLesson: ((UUID) -> Void)?

    public init(
        viewModel: ProgressViewModel? = nil,
        onOpenSettings: @escaping () -> Void = {},
        onOpenPaywall: @escaping () -> Void = {},
        onOpenLesson: ((UUID) -> Void)? = nil
    ) {
        self.injectedViewModel = viewModel
        self.onOpenSettings = onOpenSettings
        self.onOpenPaywall = onOpenPaywall
        self.onOpenLesson = onOpenLesson
    }

    private var activeViewModel: ProgressViewModel {
        injectedViewModel ?? fallbackViewModel
    }

    private var activeProfile: UserProfile? {
        profiles.first
    }

    private var sortedTrophies: [TrophyRecord] {
        let order = Dictionary(uniqueKeysWithValues: TrophyKind.allCases.enumerated().map { ($1, $0) })
        return trophies.sorted { lhs, rhs in
            order[lhs.kind, default: 0] < order[rhs.kind, default: 0]
        }
    }

    private var refreshSignature: String {
        let taskKey = tasks.map { task in
            let completed = task.completedAt.map { String($0.timeIntervalSinceReferenceDate) } ?? "nil"
            let scheduled = task.scheduledDate.map { String($0.timeIntervalSinceReferenceDate) } ?? "nil"
            return "\(task.id.uuidString):\(task.isCompleted):\(completed):\(scheduled)"
        }.joined()
        let sessionKey = sessions.map { "\($0.id.uuidString):\($0.elapsedSeconds):\($0.didComplete)" }.joined()
        let moodKey = reflections.map { "\($0.id.uuidString):\($0.moodRaw):\($0.energyLevel)" }.joined()
        let trophyKey = trophies.map { "\($0.id.uuidString):\($0.progressCount):\($0.isUnlocked)" }.joined()
        let streak = activeProfile?.currentStreakDays ?? 0
        return "\(taskKey)|\(sessionKey)|\(moodKey)|\(trophyKey)|\(streak)"
    }

    public var body: some View {
        @Bindable var bindableViewModel = activeViewModel

        scrollContent
            .background(YolloaColor.canvas.ignoresSafeArea())
            .onAppear {
                syncAnalytics()
            }
            .onChange(of: refreshSignature) { _, _ in
                syncAnalytics()
            }
            .sheet(isPresented: $bindableViewModel.isShowingMoodSheet) {
                moodCheckInSheet
            }
            .sheet(item: $bindableViewModel.selectedTrophyForSheet) { trophy in
                trophyUnlockSheet(for: trophy)
            }
    }

    private var scrollContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: YolloaSpacing.lg) {
                headerSection

                ProgressStreakHeroCard(
                    currentStreakDays: activeViewModel.summary.currentStreakDays,
                    longestStreakDays: activeProfile?.longestStreakDays ?? activeViewModel.summary.currentStreakDays,
                    onOpenPaywall: onOpenPaywall
                )

                ProgressWeeklyBarsCard(
                    stats: activeViewModel.weeklyStats,
                    completedCount: activeViewModel.summary.completedTasksCount,
                    totalCount: activeViewModel.summary.totalTasksCount,
                    completionRate: activeViewModel.summary.completionRate
                )

                summaryMetricsRow
                moodReflectionsSection

                ProgressTrophiesSection(
                    trophies: sortedTrophies,
                    tasks: tasks,
                    sessions: sessions,
                    reflections: reflections,
                    viewModel: activeViewModel
                ) { trophy in
                    activeViewModel.selectedTrophyForSheet = trophy
                }

                ProgressLearnPreviewSection(onOpenLesson: onOpenLesson)
            }
            .padding(YolloaSpacing.md)
        }
    }

    private var moodCheckInSheet: some View {
        ProgressMoodSheetView(
            onSave: { mood, energy, note in
                activeViewModel.logMoodReflection(
                    mood: mood,
                    energyLevel: energy,
                    note: note,
                    in: modelContext
                )
                syncAnalytics()
            },
            onCancel: {
                activeViewModel.isShowingMoodSheet = false
            }
        )
    }

    private func trophyUnlockSheet(for trophy: TrophyRecord) -> some View {
        let ready = activeViewModel.isTrophyUnlockReady(
            trophy,
            tasks: tasks,
            sessions: sessions,
            reflections: reflections
        )
        let progressCount = activeViewModel.effectiveProgressCount(
            for: trophy,
            tasks: tasks,
            sessions: sessions,
            reflections: reflections
        )
        return ProgressTrophyUnlockSheet(
            trophy: trophy,
            isUnlockReady: ready,
            effectiveProgressCount: progressCount,
            onUnlock: {
                activeViewModel.unlockTrophy(trophy, in: modelContext)
                syncAnalytics()
            },
            onDismiss: {
                activeViewModel.selectedTrophyForSheet = nil
            }
        )
    }

    private var headerSection: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: YolloaSpacing.xxs) {
                Text("Progress")
                    .font(YolloaTypography.displayTitle)
                    .foregroundStyle(YolloaColor.primaryInk)

                Text("Celebrate gentle consistency & mood patterns")
                    .font(YolloaTypography.cardSubtitle)
                    .foregroundStyle(YolloaColor.secondaryInk)
            }

            Spacer(minLength: YolloaSpacing.xs)

            Button(action: onOpenSettings) {
                Image(systemName: "gearshape")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(YolloaColor.primaryInk)
                    .frame(width: 44, height: 44)
                    .background(YolloaColor.elevatedSurface, in: Circle())
                    .overlay(
                        Circle()
                            .strokeBorder(YolloaColor.divider, lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Settings")
            .accessibilityHint("Opens app settings")
        }
    }

    private var summaryMetricsRow: some View {
        let energyText = reflections.isEmpty
            ? "—"
            : String(format: "%.1f / 5", activeViewModel.summary.averageEnergyLevel)
        let moodDetail = activeViewModel.dominantMood.map { "\($0.emoji) Most common: \($0.displayName)" }
            ?? "Log a mood check-in"

        return HStack(spacing: YolloaSpacing.sm) {
            ProgressSummaryTileCard(
                icon: "⏱️",
                badgeColor: .sky,
                title: "Focus time",
                valueText: "\(activeViewModel.summary.totalFocusMinutes)m",
                detailText: "\(sessions.count) session\(sessions.count == 1 ? "" : "s")"
            )

            ProgressSummaryTileCard(
                icon: activeViewModel.dominantMood?.emoji ?? "🌿",
                badgeColor: activeViewModel.dominantMood?.badgeColor ?? .mint,
                title: "Average energy",
                valueText: energyText,
                detailText: moodDetail
            )
        }
    }

    private var moodReflectionsSection: some View {
        VStack(alignment: .leading, spacing: YolloaSpacing.sm) {
            HStack {
                Text("Mood Reflections")
                    .font(YolloaTypography.editorialHeadline)
                    .foregroundStyle(YolloaColor.primaryInk)

                Spacer()

                Button {
                    activeViewModel.isShowingMoodSheet = true
                } label: {
                    Label("Log Mood", systemImage: "plus")
                        .font(YolloaTypography.caption)
                        .fontWeight(.bold)
                        .foregroundStyle(YolloaColor.invertedInk)
                        .padding(.horizontal, YolloaSpacing.md)
                        .frame(minHeight: 44)
                        .background(YolloaColor.periwinkleAccent, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Log Mood")
                .accessibilityHint("Opens mood reflection check-in")
            }

            if reflections.isEmpty {
                VStack(alignment: .leading, spacing: YolloaSpacing.xs) {
                    Text("No reflections yet")
                        .font(YolloaTypography.cardTitle)
                        .foregroundStyle(YolloaColor.primaryInk)
                    Text("Capture how your energy feels to spot gentle patterns and grow Mindful Week.")
                        .font(YolloaTypography.cardSubtitle)
                        .foregroundStyle(YolloaColor.secondaryInk)
                }
                .padding(YolloaSpacing.md)
                .frame(maxWidth: .infinity, alignment: .leading)
                .yolloaCardStyle()
            } else {
                ForEach(Array(reflections.prefix(3))) { reflection in
                    ProgressMoodRowCard(reflection: reflection)
                }
            }
        }
    }

    private func syncAnalytics() {
        activeViewModel.refresh(
            tasks: tasks,
            sessions: sessions,
            reflections: reflections,
            trophies: trophies,
            profile: activeProfile
        )
    }
}
