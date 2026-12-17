import Foundation
import SwiftData
import XCTest

@testable import OrbitoaApp

final class OnboardingAndAuthTests: XCTestCase {
    func testOnboardingStepOrderAndProgressFraction() {
        let expected: [OnboardingStep] = [
            .welcome,
            .planningStyle,
            .routinePicker,
            .notifications,
            .streakUnlock,
            .account
        ]
        XCTAssertEqual(OnboardingStep.allCases, expected)
        XCTAssertEqual(OnboardingStep.allCases.count, 6)

        for (index, step) in OnboardingStep.allCases.enumerated() {
            XCTAssertEqual(step.id, index)
            XCTAssertEqual(step.stepIndex, index)
            XCTAssertEqual(step.progressFraction, Double(index + 1) / 6.0, accuracy: 0.0001)
            XCTAssertFalse(step.headline.isEmpty)
            XCTAssertFalse(step.subtitle.isEmpty)
            XCTAssertFalse(step.primaryActionTitle.isEmpty)
            XCTAssertEqual(step.allowsSkip, step != .account)
        }

        XCTAssertEqual(Set(OnboardingStep.allCases.map(\.headline)).count, 6)
        XCTAssertEqual(Set(OnboardingStep.allCases.map(\.subtitle)).count, 6)
        XCTAssertEqual(OnboardingStep.welcome.primaryActionTitle, "Let's personalize")
        XCTAssertEqual(OnboardingStep.planningStyle.primaryActionTitle, "Continue")
        XCTAssertEqual(OnboardingStep.routinePicker.primaryActionTitle, "Continue")
        XCTAssertEqual(OnboardingStep.notifications.primaryActionTitle, "Turn on notifications")
        XCTAssertEqual(OnboardingStep.streakUnlock.primaryActionTitle, "Continue")
        XCTAssertEqual(OnboardingStep.account.primaryActionTitle, "Start planning")

        XCTAssertNil(OnboardingStep.welcome.previous)
        XCTAssertEqual(OnboardingStep.welcome.next, .planningStyle)
        XCTAssertEqual(OnboardingStep.planningStyle.previous, .welcome)
        XCTAssertEqual(OnboardingStep.planningStyle.next, .routinePicker)
        XCTAssertEqual(OnboardingStep.routinePicker.previous, .planningStyle)
        XCTAssertEqual(OnboardingStep.routinePicker.next, .notifications)
        XCTAssertEqual(OnboardingStep.notifications.previous, .routinePicker)
        XCTAssertEqual(OnboardingStep.notifications.next, .streakUnlock)
        XCTAssertEqual(OnboardingStep.streakUnlock.previous, .notifications)
        XCTAssertEqual(OnboardingStep.streakUnlock.next, .account)
        XCTAssertEqual(OnboardingStep.account.previous, .streakUnlock)
        XCTAssertNil(OnboardingStep.account.next)
    }

    func testOnboardingRoutineChipCatalogAndClamping() {
        let clampedZero = OnboardingRoutineChip(
            id: "custom-zero",
            title: "Quick breath",
            emoji: "🌬️",
            section: .morning,
            durationMinutes: 0
        )
        XCTAssertEqual(clampedZero.durationMinutes, 1)
        XCTAssertEqual(clampedZero.badgeColor, .lavender)
        XCTAssertFalse(clampedZero.isRecommended)

        let clampedNeg = OnboardingRoutineChip(
            id: "custom-neg",
            title: "Micro pause",
            emoji: "🫧",
            section: .day,
            durationMinutes: -10
        )
        XCTAssertEqual(clampedNeg.durationMinutes, 1)

        let exactMin = OnboardingRoutineChip(
            id: "custom-min",
            title: "Water sip",
            emoji: "💧",
            section: .evening,
            durationMinutes: 2
        )
        XCTAssertEqual(exactMin.durationMinutes, 2)

        let catalog = OnboardingRoutineChip.defaultCatalog
        XCTAssertGreaterThanOrEqual(catalog.count, 6)
        XCTAssertTrue(catalog.contains(where: \.isRecommended))
        XCTAssertTrue(catalog.contains(where: { !$0.isRecommended }))
        XCTAssertTrue(catalog.contains(where: { $0.section == .morning }))
        XCTAssertTrue(catalog.contains(where: { $0.section == .day }))
        XCTAssertTrue(catalog.contains(where: { $0.section == .evening }))
        XCTAssertEqual(Set(catalog.map(\.id)).count, catalog.count)
    }

    @MainActor
    func testViewModelStepProgressionAndRoutineSelection() async {
        let client = MockOnboardingNotificationClient(shouldGrant: true)
        let viewModel = OnboardingViewModel(notificationClient: client)

        XCTAssertEqual(viewModel.currentStep, .welcome)
        XCTAssertTrue(viewModel.canAdvanceFromCurrentStep)
        XCTAssertEqual(viewModel.progressFraction, 1.0 / 6.0, accuracy: 0.0001)

        viewModel.advance()
        XCTAssertEqual(viewModel.currentStep, .planningStyle)
        viewModel.selectedPlanningStyle = .structuredRoutines

        viewModel.advance()
        XCTAssertEqual(viewModel.currentStep, .routinePicker)
        XCTAssertFalse(viewModel.canAdvanceFromCurrentStep)
        XCTAssertTrue(viewModel.selectedChipIDs.isEmpty)

        // Cannot advance without selecting at least one chip
        viewModel.advance()
        XCTAssertEqual(viewModel.currentStep, .routinePicker)

        let firstChip = viewModel.availableRoutineChips[0]
        viewModel.toggleChip(firstChip)
        XCTAssertTrue(viewModel.isChipSelected(firstChip))
        XCTAssertTrue(viewModel.canAdvanceFromCurrentStep)

        viewModel.toggleChip(firstChip)
        XCTAssertFalse(viewModel.isChipSelected(firstChip))
        XCTAssertFalse(viewModel.canAdvanceFromCurrentStep)

        viewModel.suggestRecommendedRoutines()
        XCTAssertTrue(viewModel.didUseSuggestedRoutines)
        XCTAssertFalse(viewModel.selectedChipIDs.isEmpty)
        XCTAssertTrue(viewModel.canAdvanceFromCurrentStep)

        viewModel.advance()
        XCTAssertEqual(viewModel.currentStep, .notifications)

        viewModel.goBack()
        XCTAssertEqual(viewModel.currentStep, .routinePicker)
    }

    @MainActor
    func testNotificationPermissionOutcomes() async {
        let grantClient = MockOnboardingNotificationClient(shouldGrant: true)
        let grantVM = OnboardingViewModel(
            initialStep: .notifications,
            notificationClient: grantClient
        )
        await grantVM.requestNotifications()
        XCTAssertEqual(grantVM.notificationStatus, .authorized)
        XCTAssertNil(grantVM.notificationErrorMessage)
        XCTAssertEqual(grantClient.requestCallCount, 1)

        let denyClient = MockOnboardingNotificationClient(shouldGrant: false)
        let denyVM = OnboardingViewModel(
            initialStep: .notifications,
            notificationClient: denyClient
        )
        await denyVM.requestNotifications()
        XCTAssertEqual(denyVM.notificationStatus, .denied)
        XCTAssertNil(denyVM.notificationErrorMessage)
        XCTAssertEqual(denyClient.requestCallCount, 1)

        let failingClient = MockOnboardingNotificationClient(
            shouldGrant: false,
            errorToThrow: OnboardingNotificationError.systemUnavailable
        )
        let failVM = OnboardingViewModel(
            initialStep: .notifications,
            notificationClient: failingClient
        )
        await failVM.requestNotifications()
        XCTAssertEqual(failVM.notificationStatus, .denied)
        XCTAssertNotNil(failVM.notificationErrorMessage)
        XCTAssertEqual(failingClient.requestCallCount, 1)
    }

    @MainActor
    func testSkipAndIgnitionTrophyUnlockPersistence() async throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let profile = UserProfile(hasCompletedOnboarding: false, currentStreakDays: 0)
        let ignition = TrophyRecord(kind: .ignition, progressCount: 0, isUnlocked: false)
        context.insert(profile)
        context.insert(ignition)
        try context.save()

        let client = MockOnboardingNotificationClient(shouldGrant: true)
        let viewModel = OnboardingViewModel(notificationClient: client)
        viewModel.selectedPlanningStyle = .flexibleTodos
        viewModel.suggestRecommendedRoutines()
        await viewModel.requestNotifications()

        viewModel.jumpToStep(.streakUnlock)
        XCTAssertFalse(viewModel.canAdvanceFromCurrentStep)
        viewModel.unlockFirstStreak()
        XCTAssertTrue(viewModel.hasUnlockedFirstStreak)
        XCTAssertTrue(viewModel.canAdvanceFromCurrentStep)

        viewModel.advance()
        XCTAssertEqual(viewModel.currentStep, .account)

        try viewModel.completeOnboarding(in: context, profile: profile)
        XCTAssertTrue(profile.hasCompletedOnboarding)
        XCTAssertEqual(profile.planningStyle, .flexibleTodos)
        XCTAssertTrue(profile.notificationsEnabled)
        XCTAssertEqual(profile.currentStreakDays, 1)
        XCTAssertEqual(profile.longestStreakDays, 1)
        XCTAssertTrue(ignition.isUnlocked)
        XCTAssertEqual(ignition.progressCount, 1)

        let createdTasks = try context.fetch(FetchDescriptor<OrbitoaTask>())
        XCTAssertEqual(createdTasks.count, viewModel.selectedChipIDs.count)

        // Calling completeOnboarding again does not duplicate tasks or double-increment streak
        try viewModel.completeOnboarding(in: context, profile: profile)
        XCTAssertEqual(profile.currentStreakDays, 1)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<OrbitoaTask>()), createdTasks.count)
    }

    @MainActor
    func testSkipAdvancesToAccountWithoutUnlockingStreak() async throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let profile = UserProfile(hasCompletedOnboarding: false, currentStreakDays: 0)
        context.insert(profile)
        try context.save()

        let viewModel = OnboardingViewModel(
            notificationClient: MockOnboardingNotificationClient(shouldGrant: false)
        )
        viewModel.skip()
        XCTAssertEqual(viewModel.currentStep, .account)
        XCTAssertFalse(viewModel.hasUnlockedFirstStreak)

        try viewModel.completeOnboarding(in: context, profile: profile)
        XCTAssertTrue(profile.hasCompletedOnboarding)
        XCTAssertFalse(profile.notificationsEnabled)
        XCTAssertEqual(profile.currentStreakDays, 0)
        let trophies = try context.fetch(FetchDescriptor<TrophyRecord>())
        XCTAssertTrue(trophies.isEmpty)
    }
}
