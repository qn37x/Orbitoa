import SwiftData
import SwiftUI

/// Primary Progress tab dashboard uniting streaks, weekly analytics, and mood reflections.
public struct ProgressHubView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \OrbitoaTask.createdAt, order: .reverse) private var tasks: [OrbitoaTask]
    @Query(sort: \FocusSessionRecord.startedAt, order: .reverse) private var sessions: [FocusSessionRecord]
    @Query(sort: \MoodReflection.createdAt, order: .reverse) private var reflections: [MoodReflection]
    @Query private var profiles: [UserProfile]

    @State private var fallbackViewModel = ProgressViewModel()
    private let injectedViewModel: ProgressViewModel?

    private let onOpenSettings: () -> Void

    public init(
        viewModel: ProgressViewModel? = nil,
        onOpenSettings: @escaping () -> Void = {}
    ) {
        self.injectedViewModel = viewModel
        self.onOpenSettings = onOpenSettings
    }

    private var activeViewModel: ProgressViewModel {
        injectedViewModel ?? fallbackViewModel
    }

    private var activeProfile: UserProfile? {
        profiles.first
    }

    private var refreshSignature: String {
        let taskKey = tasks.map { task in
            let completed = task.completedAt.map { String($0.timeIntervalSinceReferenceDate) } ?? "nil"
            let scheduled = task.scheduledDate.map { String($0.timeIntervalSinceReferenceDate) } ?? "nil"
            return "\(task.id.uuidString):\(task.isCompleted):\(completed):\(scheduled)"
        }.joined()
        let sessionKey = sessions.map { "\($0.id.uuidString):\($0.elapsedSeconds):\($0.didComplete)" }.joined()
        let moodKey = reflections.map { "\($0.id.uuidString):\($0.moodRaw):\($0.energyLevel)" }.joined()
        let streak = activeProfile?.currentStreakDays ?? 0
        return "\(taskKey)|\(sessionKey)|\(moodKey)|\(streak)"
    }

    public var body: some View {
        @Bindable var bindableViewModel = activeViewModel

        scrollContent
            .background(OrbitoaColor.canvas.ignoresSafeArea())
            .onAppear {
                syncAnalytics()
            }
            .onChange(of: refreshSignature) { _, _ in
                syncAnalytics()
            }
            .sheet(isPresented: $bindableViewModel.isShowingMoodSheet) {
                moodCheckInSheet
            }
    }

    private var scrollContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: OrbitoaSpacing.lg) {
                headerSection

                ProgressStreakHeroCard(
                    currentStreakDays: activeViewModel.summary.currentStreakDays,
                    longestStreakDays: activeProfile?.longestStreakDays ?? activeViewModel.summary.currentStreakDays
                )

                ProgressWeeklyBarsCard(
                    stats: activeViewModel.weeklyStats,
                    completedCount: activeViewModel.summary.completedTasksCount,
                    totalCount: activeViewModel.summary.totalTasksCount,
                    completionRate: activeViewModel.summary.completionRate
                )

                summaryMetricsRow
                moodReflectionsSection
            }
            .padding(OrbitoaSpacing.md)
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

    private var headerSection: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: OrbitoaSpacing.xxs) {
                Text("Progress")
                    .font(OrbitoaTypography.displayTitle)
                    .foregroundStyle(OrbitoaColor.primaryInk)

                Text("Celebrate gentle consistency & mood patterns")
                    .font(OrbitoaTypography.cardSubtitle)
                    .foregroundStyle(OrbitoaColor.secondaryInk)
            }

            Spacer(minLength: OrbitoaSpacing.xs)

            Button(action: onOpenSettings) {
                Image(systemName: "gearshape")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(OrbitoaColor.primaryInk)
                    .frame(width: 44, height: 44)
                    .background(OrbitoaColor.elevatedSurface, in: Circle())
                    .overlay(
                        Circle()
                            .strokeBorder(OrbitoaColor.divider, lineWidth: 1)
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

        return HStack(spacing: OrbitoaSpacing.sm) {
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
        VStack(alignment: .leading, spacing: OrbitoaSpacing.sm) {
            HStack {
                Text("Mood Reflections")
                    .font(OrbitoaTypography.editorialHeadline)
                    .foregroundStyle(OrbitoaColor.primaryInk)

                Spacer()

                Button {
                    activeViewModel.isShowingMoodSheet = true
                } label: {
                    Label("Log Mood", systemImage: "plus")
                        .font(OrbitoaTypography.caption)
                        .fontWeight(.bold)
                        .foregroundStyle(OrbitoaColor.invertedInk)
                        .padding(.horizontal, OrbitoaSpacing.md)
                        .frame(minHeight: 44)
                        .background(OrbitoaColor.periwinkleAccent, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Log Mood")
                .accessibilityHint("Opens mood reflection check-in")
            }

            if reflections.isEmpty {
                VStack(alignment: .leading, spacing: OrbitoaSpacing.xs) {
                    Text("No reflections yet")
                        .font(OrbitoaTypography.cardTitle)
                        .foregroundStyle(OrbitoaColor.primaryInk)
                    Text("Capture how your energy feels to spot gentle patterns over time.")
                        .font(OrbitoaTypography.cardSubtitle)
                        .foregroundStyle(OrbitoaColor.secondaryInk)
                }
                .padding(OrbitoaSpacing.md)
                .frame(maxWidth: .infinity, alignment: .leading)
                .orbitoaCardStyle()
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
            profile: activeProfile
        )
    }
}
