import Foundation
import SwiftData
import XCTest

@testable import OrbitoaApp

final class OnboardingBoundaryTests: XCTestCase {
    @MainActor
    func testStepNavigationBoundariesAndCanAdvanceRules() async {
        let vm = OnboardingViewModel(notificationClient: MockOnboardingNotificationClient())

        XCTAssertEqual(vm.currentStep, .welcome)
        vm.goBack()
        XCTAssertEqual(vm.currentStep, .welcome)

        vm.jumpToStep(.routinePicker)
        XCTAssertFalse(vm.canAdvanceFromCurrentStep)
        vm.advance()
        XCTAssertEqual(vm.currentStep, .routinePicker)

        vm.toggleChip(vm.availableRoutineChips[0])
        XCTAssertTrue(vm.canAdvanceFromCurrentStep)
        XCTAssertEqual(vm.selectedChips.map(\.id), [vm.availableRoutineChips[0].id])

        vm.advance()
        XCTAssertEqual(vm.currentStep, .notifications)
        XCTAssertTrue(vm.canAdvanceFromCurrentStep)
        vm.advance()
        XCTAssertEqual(vm.currentStep, .streakUnlock)
        XCTAssertFalse(vm.canAdvanceFromCurrentStep)

        vm.advance()
        XCTAssertEqual(vm.currentStep, .streakUnlock)

        vm.unlockFirstStreak()
        XCTAssertTrue(vm.canAdvanceFromCurrentStep)
        vm.advance()
        XCTAssertEqual(vm.currentStep, .account)
        XCTAssertTrue(vm.canAdvanceFromCurrentStep)

        vm.advance()
        XCTAssertEqual(vm.currentStep, .account)
    }

    @MainActor
    func testSuggestRecommendedRoutinesBranchesAndEmptyCatalog() async {
        let vm = OnboardingViewModel(notificationClient: MockOnboardingNotificationClient())
        vm.suggestRecommendedRoutines()
        let expectedIDs = Set(OnboardingRoutineChip.defaultCatalog.filter(\.isRecommended).map(\.id))
        let nonRecommendedIDs = Set(
            OnboardingRoutineChip.defaultCatalog.filter { !$0.isRecommended }.map(\.id)
        )
        XCTAssertTrue(vm.didUseSuggestedRoutines)
        XCTAssertEqual(vm.selectedChipIDs, expectedIDs)
        XCTAssertTrue(vm.selectedChipIDs.isDisjoint(with: nonRecommendedIDs))
        XCTAssertEqual(Set(vm.selectedChips.map(\.id)), expectedIDs)

        let unrecommendedCatalog = [
            OnboardingRoutineChip(id: "first", title: "First", emoji: "1️⃣", section: .morning, durationMinutes: 5),
            OnboardingRoutineChip(id: "second", title: "Second", emoji: "2️⃣", section: .day, durationMinutes: 10)
        ]
        let fallbackVM = OnboardingViewModel(
            routineCatalog: unrecommendedCatalog,
            notificationClient: MockOnboardingNotificationClient()
        )
        fallbackVM.suggestRecommendedRoutines()
        XCTAssertTrue(fallbackVM.didUseSuggestedRoutines)
        XCTAssertEqual(fallbackVM.selectedChipIDs, ["first"])
        XCTAssertEqual(fallbackVM.selectedChips.map(\.title), ["First"])

        let emptyVM = OnboardingViewModel(
            routineCatalog: [],
            notificationClient: MockOnboardingNotificationClient()
        )
        emptyVM.suggestRecommendedRoutines()
        XCTAssertTrue(emptyVM.didUseSuggestedRoutines)
        XCTAssertTrue(emptyVM.selectedChipIDs.isEmpty)
        XCTAssertTrue(emptyVM.selectedChips.isEmpty)
    }

    @MainActor
    func testNotificationClientStatusTransitionsAndErrorRecovery() async throws {
        let failingClient = MockOnboardingNotificationClient(
            initialStatus: .notDetermined,
            shouldGrant: false,
            errorToThrow: OnboardingNotificationError.systemUnavailable
        )
        let initialStatus = await failingClient.currentAuthorizationStatus()
        XCTAssertEqual(initialStatus, .notDetermined)

        let vm = OnboardingViewModel(initialStep: .notifications, notificationClient: failingClient)
        await vm.requestNotifications()
        XCTAssertFalse(vm.isRequestingNotifications)
        XCTAssertEqual(vm.notificationStatus, .denied)
        XCTAssertNotNil(vm.notificationErrorMessage)
        let statusAfterError = await failingClient.currentAuthorizationStatus()
        XCTAssertEqual(statusAfterError, .notDetermined)

        let grantClient = MockOnboardingNotificationClient(initialStatus: .notDetermined, shouldGrant: true)
        let retryVM = OnboardingViewModel(initialStep: .notifications, notificationClient: grantClient)
        let denyClient = MockOnboardingNotificationClient(initialStatus: .notDetermined, shouldGrant: false)
        _ = try await denyClient.requestAuthorization()
        let deniedAfter = await denyClient.currentAuthorizationStatus()
        XCTAssertEqual(deniedAfter, .denied)

        await retryVM.requestNotifications()
        XCTAssertFalse(retryVM.isRequestingNotifications)
        XCTAssertEqual(retryVM.notificationStatus, .authorized)
        XCTAssertNil(retryVM.notificationErrorMessage)
        let grantedAfter = await grantClient.currentAuthorizationStatus()
        XCTAssertEqual(grantedAfter, .authorized)
    }

    @MainActor
    func testCompleteOnboardingCreatesIgnitionTrophyAndPreservesExistingStreak() async throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let profile = UserProfile(hasCompletedOnboarding: false, currentStreakDays: 3, longestStreakDays: 3)
        context.insert(profile)
        try context.save()

        let refDate = Date(timeIntervalSince1970: 1_750_000_000)
        let vm = OnboardingViewModel(notificationClient: MockOnboardingNotificationClient())
        vm.unlockFirstStreak()
        try vm.completeOnboarding(in: context, profile: profile, referenceDate: refDate)

        XCTAssertTrue(profile.hasCompletedOnboarding)
        XCTAssertFalse(profile.notificationsEnabled)
        XCTAssertEqual(profile.currentStreakDays, 3)

        let trophies = try context.fetch(FetchDescriptor<TrophyRecord>())
        XCTAssertEqual(trophies.count, 1)
        let createdTrophy = try XCTUnwrap(trophies.first)
        XCTAssertEqual(createdTrophy.kind, .ignition)
        XCTAssertTrue(createdTrophy.isUnlocked)
        XCTAssertEqual(createdTrophy.progressCount, 1)
        XCTAssertEqual(createdTrophy.unlockedAt, refDate)
    }

    @MainActor
    func testCompleteOnboardingRespectsLockedAndAlreadyUnlockedIgnitionTrophies() async throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let oldDate = Date(timeIntervalSince1970: 1_700_000_000)
        let newDate = Date(timeIntervalSince1970: 1_750_000_000)

        let profileLocked = UserProfile(hasCompletedOnboarding: false, currentStreakDays: 0)
        let lockedIgnition = TrophyRecord(kind: .ignition, progressCount: 0, isUnlocked: false)
        context.insert(profileLocked)
        context.insert(lockedIgnition)
        try context.save()

        let noUnlockVM = OnboardingViewModel(notificationClient: MockOnboardingNotificationClient())
        try noUnlockVM.completeOnboarding(in: context, profile: profileLocked, referenceDate: newDate)
        XCTAssertFalse(lockedIgnition.isUnlocked)
        XCTAssertEqual(lockedIgnition.progressCount, 0)
        XCTAssertNil(lockedIgnition.unlockedAt)
        XCTAssertEqual(profileLocked.currentStreakDays, 0)

        lockedIgnition.isUnlocked = true
        lockedIgnition.progressCount = 2
        lockedIgnition.unlockedAt = oldDate
        let unlockVM = OnboardingViewModel(notificationClient: MockOnboardingNotificationClient())
        unlockVM.unlockFirstStreak()
        try unlockVM.completeOnboarding(in: context, profile: profileLocked, referenceDate: newDate)
        XCTAssertEqual(lockedIgnition.progressCount, 2)
        XCTAssertEqual(lockedIgnition.unlockedAt, oldDate)
        XCTAssertEqual(profileLocked.currentStreakDays, 1)
    }

    @MainActor
    func testPersistSelectedRoutineTasksSchedulingAndCaseInsensitiveDedupe() async throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let profile = UserProfile(hasCompletedOnboarding: false)
        let existingTask = OrbitoaTask(title: "MORNING TEA", section: .morning)
        context.insert(profile)
        context.insert(existingTask)
        try context.save()

        let catalog = [
            OnboardingRoutineChip(id: "c0", title: "Morning tea", emoji: "🍵", section: .morning, durationMinutes: 10),
            OnboardingRoutineChip(id: "c1", title: "Anytime note", emoji: "🗒️", section: .anytime, durationMinutes: 5),
            OnboardingRoutineChip(id: "c2", title: "Deep work", emoji: "🧠", section: .day, durationMinutes: 45),
            OnboardingRoutineChip(
                id: "c3",
                title: "Evening stretch",
                emoji: "🌙",
                section: .evening,
                durationMinutes: 15
            )
        ]
        let vm = OnboardingViewModel(
            routineCatalog: catalog,
            notificationClient: MockOnboardingNotificationClient()
        )
        for chip in catalog {
            vm.toggleChip(chip)
        }

        let refDate = Date(timeIntervalSince1970: 1_750_000_000)
        try vm.completeOnboarding(in: context, profile: profile, referenceDate: refDate)

        let tasks = try context.fetch(FetchDescriptor<OrbitoaTask>(sortBy: [SortDescriptor(\.sortOrder)]))
        XCTAssertEqual(tasks.count, 4)

        let anytimeTask = try XCTUnwrap(tasks.first(where: { $0.title == "Anytime note" }))
        XCTAssertNil(anytimeTask.scheduledDate)
        XCTAssertNil(anytimeTask.startTime)
        XCTAssertEqual(anytimeTask.sortOrder, 2)
        XCTAssertEqual(anytimeTask.categoryName, "Routine")

        let calendar = Calendar.current
        let dayStart = calendar.startOfDay(for: refDate)
        let dayTask = try XCTUnwrap(tasks.first(where: { $0.title == "Deep work" }))
        XCTAssertEqual(dayTask.scheduledDate, dayStart)
        let dayStartTime = try XCTUnwrap(dayTask.startTime)
        XCTAssertEqual(calendar.component(.hour, from: dayStartTime), 12)
        XCTAssertEqual(calendar.component(.minute, from: dayStartTime), 40)
        XCTAssertEqual(dayTask.sortOrder, 3)

        let eveningTask = try XCTUnwrap(tasks.first(where: { $0.title == "Evening stretch" }))
        let eveningStartTime = try XCTUnwrap(eveningTask.startTime)
        XCTAssertEqual(calendar.component(.hour, from: eveningStartTime), 18)
        XCTAssertEqual(calendar.component(.minute, from: eveningStartTime), 0)
        XCTAssertEqual(eveningTask.sortOrder, 4)
    }
}
