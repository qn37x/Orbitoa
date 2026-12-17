import Foundation
import SwiftData
import SwiftUI
import XCTest

@testable import OrbitoaApp

private final class BoundaryWidgetReloader: OrbitoaWidgetReloading, @unchecked Sendable {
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

private final class BoundaryLiveActivityController: OrbitoaLiveActivityControlling, @unchecked Sendable {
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

private struct BoundaryCoordinatorHarness {
    let coordinator: OrbitoaRootCoordinator
    let defaults: OrbitoaSharedDefaults
    let reloader: BoundaryWidgetReloader
}

private struct MoodInputCase {
    let rawEnergy: Int
    let rawNote: String
    let expectedEnergy: Int
    let expectedNote: String
}

final class OrbitoaRootCoordinatorBoundaryTests: XCTestCase {
    private var suiteName: String = ""

    override func setUp() {
        super.setUp()
        suiteName = "group.com.orbitoa.boundary.\(UUID().uuidString)"
    }

    override func tearDown() {
        if !suiteName.isEmpty {
            UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName)
        }
        suiteName = ""
        super.tearDown()
    }

    @MainActor
    private func makeCoordinator() -> BoundaryCoordinatorHarness {
        let defaults = OrbitoaSharedDefaults(suiteName: suiteName)
        let reloader = BoundaryWidgetReloader()
        let manager = OrbitoaLiveActivityManager(
            sharedDefaults: defaults,
            activityController: BoundaryLiveActivityController(),
            widgetReloader: reloader
        )
        let coordinator = OrbitoaRootCoordinator(
            sharedDefaults: defaults,
            liveActivityManager: manager
        )
        return BoundaryCoordinatorHarness(coordinator: coordinator, defaults: defaults, reloader: reloader)
    }

    @MainActor
    func testBootstrapGuardPreservesStateAndPreexistingCompletedProfile() throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let completed = UserProfile(displayName: "Returning", hasCompletedOnboarding: true)
        container.mainContext.insert(completed)
        try container.mainContext.save()

        let harness = makeCoordinator()
        harness.coordinator.bootstrapIfNeeded(in: container.mainContext, referenceDate: Date())

        XCTAssertTrue(harness.coordinator.hasBootstrapped)
        XCTAssertFalse(harness.coordinator.router.isShowingOnboarding)
        XCTAssertEqual(harness.reloader.reloadAllCount, 1)

        harness.coordinator.router.isShowingOnboarding = true
        harness.coordinator.router.push(.appSettings)
        harness.coordinator.bootstrapIfNeeded(in: container.mainContext, referenceDate: Date())

        XCTAssertTrue(harness.coordinator.router.isShowingOnboarding)
        XCTAssertEqual(harness.coordinator.router.navigationPath, [.appSettings])
        XCTAssertEqual(harness.reloader.reloadAllCount, 1)
    }

    @MainActor
    func testStartFocusPopsMultipleRoutesAndBannerAndAppearanceVariants() {
        let coordinator = makeCoordinator().coordinator
        let task = OrbitoaTask(title: "Deep writing", emoji: "✍️", durationMinutes: 35)

        coordinator.router.push(.appSettings)
        coordinator.router.push(.taskDetail(task.id))
        coordinator.router.present(.paywall)
        coordinator.isShowingWidgetGuide = true
        coordinator.isShowingLearnHub = true

        coordinator.startFocus(for: task)

        XCTAssertEqual(coordinator.focusedTask?.id, task.id)
        XCTAssertEqual(coordinator.router.selectedTab, .focus)
        XCTAssertTrue(coordinator.router.navigationPath.isEmpty)
        XCTAssertNil(coordinator.router.activeSheet)
        XCTAssertFalse(coordinator.isShowingWidgetGuide)
        XCTAssertFalse(coordinator.isShowingLearnHub)

        let proMonthlyProfile = UserProfile(
            subscriptionTier: .proMonthly,
            preferredAppearanceRaw: "invalid"
        )
        XCTAssertFalse(coordinator.shouldShowProBanner(for: proMonthlyProfile))
        XCTAssertNil(coordinator.preferredColorScheme(for: proMonthlyProfile))

        let uppercaseAppearance = UserProfile(preferredAppearanceRaw: "DARK")
        XCTAssertNil(coordinator.preferredColorScheme(for: uppercaseAppearance))

        let emptyAppearance = UserProfile(preferredAppearanceRaw: "")
        XCTAssertNil(coordinator.preferredColorScheme(for: emptyAppearance))
    }

    @MainActor
    func testRecordMoodCheckInEnergyClampingTrimmingAndThresholdBoundaries() throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let preexisting = TrophyRecord(kind: .mindfulWeek, progressCount: 0, isUnlocked: false)
        container.mainContext.insert(preexisting)
        try container.mainContext.save()

        let coordinator = makeCoordinator().coordinator
        let inputs: [MoodInputCase] = [
            MoodInputCase(rawEnergy: 0, rawNote: "  \n\t  ", expectedEnergy: 1, expectedNote: ""),
            MoodInputCase(rawEnergy: -4, rawNote: "\nCalm start\t ", expectedEnergy: 1, expectedNote: "Calm start"),
            MoodInputCase(rawEnergy: 1, rawNote: "Boundary low", expectedEnergy: 1, expectedNote: "Boundary low"),
            MoodInputCase(rawEnergy: 5, rawNote: "Boundary high", expectedEnergy: 5, expectedNote: "Boundary high"),
            MoodInputCase(rawEnergy: 6, rawNote: "Clamped six", expectedEnergy: 5, expectedNote: "Clamped six"),
            MoodInputCase(rawEnergy: 42, rawNote: "Clamped high", expectedEnergy: 5, expectedNote: "Clamped high")
        ]

        for (index, item) in inputs.enumerated() {
            coordinator.recordMoodCheckIn(
                mood: .calm,
                energyLevel: item.rawEnergy,
                note: item.rawNote,
                in: container.mainContext
            )
            XCTAssertEqual(preexisting.progressCount, index + 1)
            XCTAssertFalse(preexisting.isUnlocked)
            XCTAssertNil(preexisting.unlockedAt)
        }

        coordinator.recordMoodCheckIn(mood: .grateful, energyLevel: 4, note: "Day 7", in: container.mainContext)
        XCTAssertEqual(preexisting.progressCount, 7)
        XCTAssertTrue(preexisting.isUnlocked)
        let unlockedDate = try XCTUnwrap(preexisting.unlockedAt)

        coordinator.recordMoodCheckIn(mood: .calm, energyLevel: 3, note: "Day 8", in: container.mainContext)
        XCTAssertEqual(preexisting.progressCount, 8)
        XCTAssertTrue(preexisting.isUnlocked)
        XCTAssertEqual(preexisting.unlockedAt, unlockedDate)

        let reflections = try container.mainContext.fetch(FetchDescriptor<MoodReflection>())
        XCTAssertEqual(reflections.count, 8)

        let byNote = Dictionary(
            reflections.map { ($0.note, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        for item in inputs {
            let stored = try XCTUnwrap(byNote[item.expectedNote])
            XCTAssertEqual(stored.energyLevel, item.expectedEnergy)
            XCTAssertEqual(stored.mood, .calm)
        }

        let day7 = try XCTUnwrap(byNote["Day 7"])
        XCTAssertEqual(day7.mood, .grateful)
        XCTAssertEqual(day7.energyLevel, 4)

        let day8 = try XCTUnwrap(byNote["Day 8"])
        XCTAssertEqual(day8.mood, .calm)
        XCTAssertEqual(day8.energyLevel, 3)
    }

    @MainActor
    func testUnlockTrophyBoundariesAndAlreadyUnlockedGuard() throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let coordinator = makeCoordinator().coordinator

        let underTarget = TrophyRecord(kind: .deepDiver, progressCount: 2, isUnlocked: false)
        let overTarget = TrophyRecord(kind: .routineMaster, progressCount: 12, isUnlocked: false)
        let fixedDate = Date(timeIntervalSince1970: 1_650_000_000)
        let alreadyUnlocked = TrophyRecord(
            kind: .steadyFlame,
            progressCount: 3,
            isUnlocked: true,
            unlockedAt: fixedDate
        )
        container.mainContext.insert(underTarget)
        container.mainContext.insert(overTarget)
        container.mainContext.insert(alreadyUnlocked)
        try container.mainContext.save()

        coordinator.unlockTrophy(underTarget, in: container.mainContext)
        XCTAssertTrue(underTarget.isUnlocked)
        XCTAssertEqual(underTarget.progressCount, TrophyKind.deepDiver.unlockRequirement)
        XCTAssertNotNil(underTarget.unlockedAt)

        coordinator.unlockTrophy(overTarget, in: container.mainContext)
        XCTAssertTrue(overTarget.isUnlocked)
        XCTAssertEqual(overTarget.progressCount, 12)
        XCTAssertNotNil(overTarget.unlockedAt)

        coordinator.unlockTrophy(alreadyUnlocked, in: container.mainContext)
        XCTAssertTrue(alreadyUnlocked.isUnlocked)
        XCTAssertEqual(alreadyUnlocked.progressCount, 3)
        XCTAssertEqual(alreadyUnlocked.unlockedAt, fixedDate)
    }

    @MainActor
    func testSyncWidgetTasksChronologicalOrderingAndAccountDeletionMultipleProfiles() throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let harness = makeCoordinator()
        let coordinator = harness.coordinator

        let baseDay = Date(timeIntervalSince1970: 1_700_000_000)
        let calendar = Calendar(identifier: .gregorian)
        let earlier = baseDay.addingTimeInterval(600)
        let later = baseDay.addingTimeInterval(3_600)
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: baseDay) ?? baseDay

        let anytimeTask = OrbitoaTask(title: "Anytime", section: .anytime)
        let laterTask = OrbitoaTask(title: "Later", section: .day, scheduledDate: baseDay, startTime: later)
        let earlierTask = OrbitoaTask(title: "Earlier", section: .morning, scheduledDate: baseDay, startTime: earlier)
        let tomorrowTask = OrbitoaTask(title: "Tomorrow", section: .morning, scheduledDate: tomorrow, startTime: tomorrow)

        coordinator.syncWidgetTasks(
            from: [anytimeTask, laterTask, tomorrowTask, earlierTask],
            referenceDate: baseDay
        )

        XCTAssertEqual(
            harness.defaults.loadWidgetTasks().map(\.id),
            [earlierTask.id, laterTask.id, anytimeTask.id]
        )
        XCTAssertEqual(harness.reloader.reloadAllCount, 1)

        container.mainContext.insert(UserProfile(displayName: "First", hasCompletedOnboarding: true))
        container.mainContext.insert(UserProfile(displayName: "Second", hasCompletedOnboarding: true))
        try container.mainContext.save()

        coordinator.router.push(.appSettings)
        coordinator.router.push(.legalPrivacy)
        coordinator.router.present(.moodCheckIn)
        coordinator.focusedTask = earlierTask
        coordinator.isShowingWidgetGuide = true
        coordinator.isShowingLearnHub = true

        coordinator.handleAccountDeleted(in: container.mainContext)

        let profiles = try container.mainContext.fetch(FetchDescriptor<UserProfile>())
        XCTAssertEqual(profiles.count, 1)
        XCTAssertFalse(try XCTUnwrap(profiles.first).hasCompletedOnboarding)
        XCTAssertTrue(coordinator.router.navigationPath.isEmpty)
        XCTAssertNil(coordinator.router.activeSheet)
        XCTAssertNil(coordinator.focusedTask)
        XCTAssertFalse(coordinator.isShowingWidgetGuide)
        XCTAssertFalse(coordinator.isShowingLearnHub)
        XCTAssertTrue(coordinator.router.isShowingOnboarding)
        XCTAssertTrue(harness.defaults.loadWidgetTasks().isEmpty)
        XCTAssertEqual(harness.reloader.reloadAllCount, 2)
    }
}
