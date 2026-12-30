import Foundation
import Observation
import SwiftData

/// Coordinates step progression, routine personalization, notifications, and Ignition unlock.
@Observable
@MainActor
public final class OnboardingViewModel {
    public private(set) var currentStep: OnboardingStep
    public var selectedPlanningStyle: PlanningStyle
    public let availableRoutineChips: [OnboardingRoutineChip]
    public private(set) var selectedChipIDs: Set<String>
    public private(set) var didUseSuggestedRoutines: Bool = false
    public private(set) var notificationStatus: OnboardingNotificationStatus = .notDetermined
    public private(set) var isRequestingNotifications: Bool = false
    public private(set) var notificationErrorMessage: String?
    public private(set) var hasUnlockedFirstStreak: Bool = false
    public var preferredDisplayName: String = ""

    private let notificationClient: any OnboardingNotificationClient
    private var didApplyStreakReward: Bool = false

    public var progressFraction: Double {
        currentStep.progressFraction
    }

    public var canAdvanceFromCurrentStep: Bool {
        switch currentStep {
        case .welcome, .planningStyle, .notifications, .localName:
            return true
        case .routinePicker:
            return !selectedChipIDs.isEmpty
        case .streakUnlock:
            return hasUnlockedFirstStreak
        }
    }

    public var selectedChips: [OnboardingRoutineChip] {
        availableRoutineChips.filter { selectedChipIDs.contains($0.id) }
    }

    public init(
        initialStep: OnboardingStep = .welcome,
        initialPlanningStyle: PlanningStyle = .hybridVisual,
        routineCatalog: [OnboardingRoutineChip] = OnboardingRoutineChip.defaultCatalog,
        notificationClient: any OnboardingNotificationClient = LiveOnboardingNotificationClient()
    ) {
        self.currentStep = initialStep
        self.selectedPlanningStyle = initialPlanningStyle
        self.availableRoutineChips = routineCatalog
        self.selectedChipIDs = []
        self.notificationClient = notificationClient
    }

    /// Selects the curated recommended routines when the user taps "✨ Suggest for me".
    public func suggestRecommendedRoutines() {
        let recommended = availableRoutineChips.filter(\.isRecommended).map(\.id)
        if recommended.isEmpty, let firstID = availableRoutineChips.first?.id {
            selectedChipIDs = [firstID]
        } else {
            selectedChipIDs = Set(recommended)
        }
        didUseSuggestedRoutines = true
    }

    /// Toggles selection of a single routine chip.
    public func toggleChip(_ chip: OnboardingRoutineChip) {
        if selectedChipIDs.contains(chip.id) {
            selectedChipIDs.remove(chip.id)
        } else {
            selectedChipIDs.insert(chip.id)
        }
    }

    /// Returns whether `chip` is currently selected.
    public func isChipSelected(_ chip: OnboardingRoutineChip) -> Bool {
        selectedChipIDs.contains(chip.id)
    }

    /// Advances to the next onboarding step when `canAdvanceFromCurrentStep` is satisfied.
    public func advance() {
        guard canAdvanceFromCurrentStep, let next = currentStep.next else {
            return
        }
        currentStep = next
    }

    /// Moves back one step when available.
    public func goBack() {
        guard let previous = currentStep.previous else {
            return
        }
        currentStep = previous
    }

    /// Jumps directly to the final local name step when the user taps SKIP.
    public func skip() {
        currentStep = .localName
    }

    /// Moves to a specific step cleanly.
    public func jumpToStep(_ step: OnboardingStep) {
        currentStep = step
    }

    /// Requests system notification permission via the injected `OnboardingNotificationClient`.
    public func requestNotifications() async {
        guard !isRequestingNotifications else {
            return
        }
        isRequestingNotifications = true
        notificationErrorMessage = nil
        defer { isRequestingNotifications = false }

        do {
            let granted = try await notificationClient.requestAuthorization()
            notificationStatus = granted ? .authorized : .denied
        } catch {
            notificationStatus = .denied
            notificationErrorMessage = "Notifications couldn't be enabled right now. You can turn them on in Settings."
        }
    }

    /// Marks the First Spark (Ignition) streak milestone as unlocked.
    public func unlockFirstStreak() {
        hasUnlockedFirstStreak = true
    }

    /// Persists onboarding preferences, selected routine tasks, and initial streak state.
    public func completeOnboarding(
        in context: ModelContext,
        profile: UserProfile,
        referenceDate: Date = Date()
    ) throws {
            let targetProfile: UserProfile
      if profile.modelContext != nil {
            targetProfile = profile
        } else if let existing = try context.fetch(FetchDescriptor<UserProfile>()).first {
            targetProfile = existing
        } else {
            context.insert(profile)
            targetProfile = profile
        }

        let trimmedName = preferredDisplayName.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedName.isEmpty {
            targetProfile.displayName = String(trimmedName.prefix(60))
        }
        targetProfile.planningStyle = selectedPlanningStyle
        targetProfile.notificationsEnabled = (notificationStatus == .authorized)
        targetProfile.hasCompletedOnboarding = true
        if targetProfile !== profile {
            profile.hasCompletedOnboarding = true
        }

        if hasUnlockedFirstStreak {
            applyStreakReward(profile: targetProfile)
        }

        try persistSelectedRoutineTasks(in: context, referenceDate: referenceDate)
        try context.save()
    }

    private func applyStreakReward(profile: UserProfile) {
        if !didApplyStreakReward {
            if profile.currentStreakDays == 0 {
                profile.recordStreakDay()
            }
            didApplyStreakReward = true
        }
    }

    private func persistSelectedRoutineTasks(in context: ModelContext, referenceDate: Date) throws {
        let chosen = selectedChips
        guard !chosen.isEmpty else {
            return
        }

        let existingTasks = try context.fetch(FetchDescriptor<LiviiTask>())
        let existingTitles = Set(existingTasks.map { $0.title.lowercased() })
        let calendar = Calendar.current
        let dayStart = calendar.startOfDay(for: referenceDate)

        for (index, chip) in chosen.enumerated() {
            guard !existingTitles.contains(chip.title.lowercased()) else {
                continue
            }
            let startTime = scheduledStartTime(
                for: chip.section,
                offsetIndex: index,
                dayStart: dayStart,
                calendar: calendar
            )
            let task = LiviiTask(
                title: chip.title,
                notes: "Added during onboarding personalization.",
                emoji: chip.emoji,
                badgeColor: chip.badgeColor,
                section: chip.section,
                priority: .medium,
                scheduledDate: chip.section == .anytime ? nil : dayStart,
                startTime: startTime,
                durationMinutes: chip.durationMinutes,
                sortOrder: existingTasks.count + index,
                categoryName: "Routine",
                createdAt: referenceDate
            )
            context.insert(task)
        }
    }

    private func scheduledStartTime(
        for section: TimeOfDaySection,
        offsetIndex: Int,
        dayStart: Date,
        calendar: Calendar
    ) -> Date? {
        guard let baseHour = section.defaultStartHour else {
            return nil
        }
        let minuteOffset = (offsetIndex % 3) * 20
        return calendar.date(
            bySettingHour: baseHour,
            minute: minuteOffset,
            second: 0,
            of: dayStart
        )
    }
}
