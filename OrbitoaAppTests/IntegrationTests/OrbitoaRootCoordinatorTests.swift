import Foundation
import SwiftData
import SwiftUI
import XCTest

@testable import OrbitoaApp

private final class IntegrationWidgetReloader: OrbitoaWidgetReloading, @unchecked Sendable {
    private let lock = NSLock()
    var reloadAllCount = 0

    func reloadAllTimelines() {
        lock.lock()
        reloadAllCount += 1
        lock.unlock()
    }

    func reloadTimelines(ofKind kind: String) {
        lock.lock()
        reloadAllCount += 1
        lock.unlock()
    }
}

private final class IntegrationLiveActivityController: OrbitoaLiveActivityControlling, @unchecked Sendable {
    var areActivitiesEnabled: Bool { true }
    var activeActivityCount: Int { 0 }

    func startActivity(
        attributes: OrbitoaFocusActivityAttributes,
        state: OrbitoaFocusActivityAttributes.ContentState
    ) throws -> String? {
        nil
    }

    func updateActiveActivities(state: OrbitoaFocusActivityAttributes.ContentState) async {}

    func endActiveActivities(finalState: OrbitoaFocusActivityAttributes.ContentState?) async {}
}

private struct CoordinatorHarness {
    let coordinator: OrbitoaRootCoordinator
    let defaults: OrbitoaSharedDefaults
    let reloader: IntegrationWidgetReloader
}

final class OrbitoaRootCoordinatorTests: XCTestCase {
    private var suiteName: String = ""

    override func setUp() {
        super.setUp()
        suiteName = "group.com.orbitoa.integration.\(UUID().uuidString)"
    }

    override func tearDown() {
        if !suiteName.isEmpty {
            UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName)
        }
        suiteName = ""
        super.tearDown()
    }

    @MainActor
    private func makeCoordinator() -> CoordinatorHarness {
        let defaults = OrbitoaSharedDefaults(suiteName: suiteName)
        let reloader = IntegrationWidgetReloader()
        let manager = OrbitoaLiveActivityManager(
            sharedDefaults: defaults,
            activityController: IntegrationLiveActivityController(),
            widgetReloader: reloader
        )
        let coordinator = OrbitoaRootCoordinator(
            sharedDefaults: defaults,
            liveActivityManager: manager
        )
        return CoordinatorHarness(coordinator: coordinator, defaults: defaults, reloader: reloader)
    }

    @MainActor
    func testBootstrapIfNeededSeedsIdempotentlyAndSyncsWidgets() throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let harness = makeCoordinator()
        let anchor = Date(timeIntervalSince1970: 1_700_000_000)

        harness.coordinator.bootstrapIfNeeded(in: container.mainContext, referenceDate: anchor)

        XCTAssertTrue(harness.coordinator.hasBootstrapped)
        XCTAssertNil(harness.coordinator.bootstrapErrorMessage)
        XCTAssertFalse(harness.coordinator.router.isShowingOnboarding)
        XCTAssertEqual(harness.reloader.reloadAllCount, 1)

        let seededTasks = try container.mainContext.fetch(FetchDescriptor<OrbitoaTask>())
        let seededProfiles = try container.mainContext.fetch(FetchDescriptor<UserProfile>())
        let seededTrophies = try container.mainContext.fetch(FetchDescriptor<TrophyRecord>())
        XCTAssertFalse(seededTasks.isEmpty)
        XCTAssertEqual(seededProfiles.count, 1)
        XCTAssertEqual(seededTrophies.count, TrophyKind.allCases.count)
        XCTAssertFalse(harness.defaults.loadWidgetTasks().isEmpty)

        harness.coordinator.bootstrapIfNeeded(in: container.mainContext, referenceDate: anchor)
        XCTAssertEqual(harness.reloader.reloadAllCount, 1)
        let tasksAfterSecondCall = try container.mainContext.fetch(FetchDescriptor<OrbitoaTask>())
        XCTAssertEqual(tasksAfterSecondCall.count, seededTasks.count)
    }

    @MainActor
    func testBootstrapShowsOnboardingWhenProfileIsIncomplete() throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let profile = UserProfile(displayName: "New User", hasCompletedOnboarding: false)
        container.mainContext.insert(profile)
        try container.mainContext.save()

        let harness = makeCoordinator()
        harness.coordinator.bootstrapIfNeeded(in: container.mainContext, referenceDate: Date())

        XCTAssertTrue(harness.coordinator.hasBootstrapped)
        XCTAssertTrue(harness.coordinator.router.isShowingOnboarding)
    }

    @MainActor
    func testStartFocusOpenTaskDetailAndOpenTaskComposer() throws {
        let coordinator = makeCoordinator().coordinator
        let task = OrbitoaTask(title: "Write architecture notes", emoji: "📝", durationMinutes: 45)

        coordinator.openTaskComposer()
        XCTAssertEqual(coordinator.router.activeSheet, .taskComposer(editingTaskID: nil))

        coordinator.openTaskComposer(editing: task.id)
        XCTAssertEqual(coordinator.router.activeSheet, .taskComposer(editingTaskID: task.id))

        coordinator.openTaskDetail(for: task)
        XCTAssertEqual(coordinator.router.navigationPath, [.taskDetail(task.id)])

        coordinator.isShowingWidgetGuide = true
        coordinator.isShowingLearnHub = true
        coordinator.startFocus(for: task)

        XCTAssertEqual(coordinator.focusedTask?.id, task.id)
        XCTAssertEqual(coordinator.router.selectedTab, .focus)
        XCTAssertTrue(coordinator.router.navigationPath.isEmpty)
        XCTAssertNil(coordinator.router.activeSheet)
        XCTAssertFalse(coordinator.isShowingWidgetGuide)
        XCTAssertFalse(coordinator.isShowingLearnHub)
    }

    @MainActor
    func testShouldShowProBannerAndPreferredColorScheme() {
        let coordinator = makeCoordinator().coordinator

        XCTAssertTrue(coordinator.shouldShowProBanner(for: nil))
        XCTAssertNil(coordinator.preferredColorScheme(for: nil))

        let freeProfile = UserProfile(subscriptionTier: .free, preferredAppearanceRaw: "light")
        XCTAssertTrue(coordinator.shouldShowProBanner(for: freeProfile))
        XCTAssertEqual(coordinator.preferredColorScheme(for: freeProfile), .light)

        let proDarkProfile = UserProfile(subscriptionTier: .proAnnual, preferredAppearanceRaw: "dark")
        XCTAssertFalse(coordinator.shouldShowProBanner(for: proDarkProfile))
        XCTAssertEqual(coordinator.preferredColorScheme(for: proDarkProfile), .dark)

        let systemProfile = UserProfile(subscriptionTier: .proLifetime, preferredAppearanceRaw: "system")
        XCTAssertFalse(coordinator.shouldShowProBanner(for: systemProfile))
        XCTAssertNil(coordinator.preferredColorScheme(for: systemProfile))
    }

    @MainActor
    func testRecordMoodCheckInAdvancesAndUnlocksMindfulWeek() throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let coordinator = makeCoordinator().coordinator
        coordinator.recordMoodCheckIn(mood: .calm, energyLevel: 4, note: "  Steady focus today  ", in: container.mainContext)

        let reflections = try container.mainContext.fetch(FetchDescriptor<MoodReflection>())
        XCTAssertEqual(reflections.count, 1)
        XCTAssertEqual(reflections.first?.mood, .calm)
        XCTAssertEqual(reflections.first?.energyLevel, 4)
        XCTAssertEqual(reflections.first?.note, "Steady focus today")

        let trophies = try container.mainContext.fetch(FetchDescriptor<TrophyRecord>())
        let mindful = try XCTUnwrap(trophies.first(where: { $0.kind == .mindfulWeek }))
        XCTAssertEqual(mindful.progressCount, 1)
        XCTAssertFalse(mindful.isUnlocked)

        mindful.progressCount = TrophyKind.mindfulWeek.unlockRequirement - 1
        coordinator.recordMoodCheckIn(mood: .grateful, energyLevel: 5, note: "Great wrap up", in: container.mainContext)
        XCTAssertEqual(mindful.progressCount, TrophyKind.mindfulWeek.unlockRequirement)
        XCTAssertTrue(mindful.isUnlocked)
        XCTAssertNotNil(mindful.unlockedAt)
    }

    @MainActor
    func testUnlockTrophyMarksUnlockedAndIsIdempotent() throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let coordinator = makeCoordinator().coordinator
        let trophy = TrophyRecord(kind: .ignition, progressCount: 0, isUnlocked: false)
        container.mainContext.insert(trophy)
        try container.mainContext.save()

        coordinator.unlockTrophy(trophy, in: container.mainContext)
        XCTAssertTrue(trophy.isUnlocked)
        XCTAssertGreaterThanOrEqual(trophy.progressCount, TrophyKind.ignition.unlockRequirement)
        let firstUnlockedAt = try XCTUnwrap(trophy.unlockedAt)

        coordinator.unlockTrophy(trophy, in: container.mainContext)
        XCTAssertEqual(trophy.unlockedAt, firstUnlockedAt)
    }

    @MainActor
    func testHandleAccountDeletedResetsStateAndTriggersOnboarding() throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let harness = makeCoordinator()
        let coordinator = harness.coordinator
        coordinator.bootstrapIfNeeded(in: container.mainContext)

        let task = OrbitoaTask(title: "Focus block")
        container.mainContext.insert(task)
        coordinator.focusedTask = task
        coordinator.router.push(.appSettings)
        coordinator.router.present(.paywall)
        coordinator.isShowingWidgetGuide = true
        coordinator.isShowingLearnHub = true

        coordinator.handleAccountDeleted(in: container.mainContext)

        XCTAssertTrue(coordinator.router.navigationPath.isEmpty)
        XCTAssertNil(coordinator.router.activeSheet)
        XCTAssertNil(coordinator.focusedTask)
        XCTAssertFalse(coordinator.isShowingWidgetGuide)
        XCTAssertFalse(coordinator.isShowingLearnHub)
        XCTAssertTrue(coordinator.router.isShowingOnboarding)
        XCTAssertTrue(harness.defaults.loadWidgetTasks().isEmpty)
        XCTAssertGreaterThanOrEqual(harness.reloader.reloadAllCount, 2)

        let profiles = try container.mainContext.fetch(FetchDescriptor<UserProfile>())
        XCTAssertEqual(profiles.count, 1)
        XCTAssertFalse(try XCTUnwrap(profiles.first).hasCompletedOnboarding)
    }

    @MainActor
    func testSyncWidgetTasksFiltersTodayAndAnytimeTasks() {
        let harness = makeCoordinator()
        let calendar = Calendar(identifier: .gregorian)
        let today = Date(timeIntervalSince1970: 1_700_000_000)
        let yesterday = calendar.date(byAdding: .day, value: -1, to: today) ?? today

        let anytimeTask = OrbitoaTask(title: "Anytime", section: .anytime)
        let todayTask = OrbitoaTask(title: "Morning", section: .morning, scheduledDate: today, startTime: today)
        let yesterdayTask = OrbitoaTask(title: "Past", section: .day, scheduledDate: yesterday, startTime: yesterday)

        harness.coordinator.syncWidgetTasks(from: [anytimeTask, todayTask, yesterdayTask], referenceDate: today)

        let saved = harness.defaults.loadWidgetTasks()
        XCTAssertEqual(saved.map(\.id), [todayTask.id, anytimeTask.id])
        XCTAssertEqual(harness.reloader.reloadAllCount, 1)
    }

    @MainActor
    func testModalPresentationMutualExclusionAndDeepLinkClearsOnboarding() throws {
        let coordinator = makeCoordinator().coordinator

        coordinator.replayOnboarding()
        XCTAssertTrue(coordinator.router.isShowingOnboarding)
        XCTAssertNil(coordinator.router.activeSheet)
        XCTAssertFalse(coordinator.isShowingWidgetGuide)
        XCTAssertFalse(coordinator.isShowingLearnHub)

        coordinator.presentSheet(.paywall)
        XCTAssertEqual(coordinator.router.activeSheet, .paywall)
        XCTAssertFalse(coordinator.router.isShowingOnboarding)
        XCTAssertFalse(coordinator.isShowingWidgetGuide)
        XCTAssertFalse(coordinator.isShowingLearnHub)

        coordinator.openWidgetGuide()
        XCTAssertTrue(coordinator.isShowingWidgetGuide)
        XCTAssertNil(coordinator.router.activeSheet)
        XCTAssertFalse(coordinator.isShowingLearnHub)
        XCTAssertFalse(coordinator.router.isShowingOnboarding)

        coordinator.openLearnHub()
        XCTAssertTrue(coordinator.isShowingLearnHub)
        XCTAssertNil(coordinator.router.activeSheet)
        XCTAssertFalse(coordinator.isShowingWidgetGuide)
        XCTAssertFalse(coordinator.router.isShowingOnboarding)

        coordinator.openTaskComposer()
        XCTAssertEqual(coordinator.router.activeSheet, .taskComposer(editingTaskID: nil))
        XCTAssertFalse(coordinator.isShowingLearnHub)
        XCTAssertFalse(coordinator.isShowingWidgetGuide)
        XCTAssertFalse(coordinator.router.isShowingOnboarding)

        coordinator.replayOnboarding()
        XCTAssertTrue(coordinator.handleIncomingURL(try XCTUnwrap(URL(string: "orbitoa://today"))))
        XCTAssertFalse(coordinator.router.isShowingOnboarding)

        coordinator.replayOnboarding()
        XCTAssertTrue(coordinator.handleIncomingURL(try XCTUnwrap(URL(string: "orbitoa://widgets"))))
        XCTAssertFalse(coordinator.router.isShowingOnboarding)
        XCTAssertTrue(coordinator.isShowingWidgetGuide)

        coordinator.replayOnboarding()
        XCTAssertTrue(coordinator.handleIncomingURL(try XCTUnwrap(URL(string: "orbitoa://learn"))))
        XCTAssertFalse(coordinator.router.isShowingOnboarding)
        XCTAssertTrue(coordinator.isShowingLearnHub)
    }
}
