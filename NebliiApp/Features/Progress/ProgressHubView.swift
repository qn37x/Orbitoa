import SwiftData
import SwiftUI

/// Primary Progress tab dashboard uniting streaks, weekly analytics, and mood reflections.
public struct ProgressHubView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \NebliiTask.createdAt, order: .reverse) private var tasks: [NebliiTask]
    @Query(sort: \FocusSessionRecord.startedAt, order: .reverse) private var sessions: [FocusSessionRecord]
    @Query(sort: \MoodReflection.createdAt, order: .reverse) private var reflections: [MoodReflection]
    @Query private var profiles: [UserProfile]

    @State private var fallbackViewModel = ProgressViewModel()
    @State private var isShowingEditProfileName = false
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

    private var progressShareSummary: String {
        let name = activeProfile?.displayName ?? "Neblii"
        let streak = activeViewModel.summary.currentStreakDays
        let completed = activeViewModel.summary.completedTasksCount
        let total = activeViewModel.summary.totalTasksCount
        let focusMinutes = activeViewModel.summary.totalFocusMinutes
        return "\(name)'s Neblii Progress: \(streak)-day streak, "
            + "\(completed)/\(total) tasks completed, \(focusMinutes)m focused."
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
            .background(NebliiColor.canvas.ignoresSafeArea())
            .onAppear {
                syncAnalytics()
            }
            .onChange(of: refreshSignature) { _, _ in
                syncAnalytics()
            }
            .sheet(isPresented: $bindableViewModel.isShowingMoodSheet) {
                moodCheckInSheet
            }
            .sheet(isPresented: $isShowingEditProfileName) {
                EditProfileNameSheet(initialName: activeProfile?.displayName ?? "") { newName in
                    saveProfileDisplayName(newName)
                }
            }
    }

    private var scrollContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: NebliiSpacing.lg) {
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
            .padding(NebliiSpacing.md)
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
        VStack(alignment: .leading, spacing: NebliiSpacing.md) {
            ProgressLiquidGlassHeaderBar(
                profileDisplayName: activeProfile?.displayName ?? "Neblii Friend",
                shareSummaryText: progressShareSummary,
                onTapProfile: {
                    isShowingEditProfileName = true
                },
                onOpenSettings: onOpenSettings
            )

            VStack(alignment: .leading, spacing: NebliiSpacing.xxs) {
                Text("Progress")
                    .font(NebliiTypography.displayTitle)
                    .foregroundStyle(NebliiColor.primaryInk)

                Text("Celebrate gentle consistency & mood patterns")
                    .font(NebliiTypography.cardSubtitle)
                    .foregroundStyle(NebliiColor.secondaryInk)
            }
        }
    }

    private var summaryMetricsRow: some View {
        let energyText = reflections.isEmpty
            ? "—"
            : String(format: "%.1f / 5", activeViewModel.summary.averageEnergyLevel)
        let moodDetail = activeViewModel.dominantMood.map { "\($0.emoji) Most common: \($0.displayName)" }
            ?? "Log a mood check-in"

        return HStack(spacing: NebliiSpacing.sm) {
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
        VStack(alignment: .leading, spacing: NebliiSpacing.sm) {
            HStack {
                Text("Mood Reflections")
                    .font(NebliiTypography.editorialHeadline)
                    .foregroundStyle(NebliiColor.primaryInk)

                Spacer()

                Button {
                    activeViewModel.isShowingMoodSheet = true
                } label: {
                    Label("Log Mood", systemImage: "plus")
                        .font(NebliiTypography.caption)
                        .fontWeight(.bold)
                        .foregroundStyle(NebliiColor.invertedInk)
                        .padding(.horizontal, NebliiSpacing.md)
                        .frame(minHeight: 44)
                        .background(NebliiColor.periwinkleAccent, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Log Mood")
                .accessibilityHint("Opens mood reflection check-in")
            }

            if reflections.isEmpty {
                VStack(alignment: .leading, spacing: NebliiSpacing.xs) {
                    Text("No reflections yet")
                        .font(NebliiTypography.cardTitle)
                        .foregroundStyle(NebliiColor.primaryInk)
                    Text("Capture how your energy feels to spot gentle patterns over time.")
                        .font(NebliiTypography.cardSubtitle)
                        .foregroundStyle(NebliiColor.secondaryInk)
                }
                .padding(NebliiSpacing.md)
                .frame(maxWidth: .infinity, alignment: .leading)
                .nebliiCardStyle()
            } else {
                ForEach(Array(reflections.prefix(3))) { reflection in
                    ProgressMoodRowCard(reflection: reflection)
                }
            }
        }
    }

    private func saveProfileDisplayName(_ name: String) -> Bool {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return false
        }
        let limited = String(trimmed.prefix(60))
        if let profile = activeProfile {
            profile.displayName = limited
        } else {
            let created = UserProfile(displayName: limited)
            modelContext.insert(created)
        }
        modelContext.nebliiSave(operation: "ProgressHubView")
        return true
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
