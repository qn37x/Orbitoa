import Foundation
import SwiftData
import SwiftUI
import XCTest

@testable import NebliiApp

private final class BoundaryWidgetReloader: NebliiWidgetReloading, @unchecked Sendable {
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

private final class BoundaryLiveActivityController: NebliiLiveActivityControlling, @unchecked Sendable {
    var areActivitiesEnabled: Bool { true }
    var activeActivityCount: Int { 0 }

    func startActivity(
        attributes: NebliiFocusActivityAttributes,
        state: NebliiFocusActivityAttributes.ContentState
    ) throws -> String? {
        nil
    }

    func updateActiveActivities(state: NebliiFocusActivityAttributes.ContentState) async {}

    func endActiveActivities(finalState: NebliiFocusActivityAttributes.ContentState?) async {}
}

private struct BoundaryCoordinatorHarness {
    let coordinator: NebliiRootCoordinator
    let defaults: NebliiSharedDefaults
    let reloader: BoundaryWidgetReloader
}

private struct MoodInputCase {
    let rawEnergy: Int
    let rawNote: String
    let expectedEnergy: Int
    let expectedNote: String
}

final class NebliiRootCoordinatorBoundaryTests: XCTestCase {
    private var suiteName: String = ""

    override func setUp() {
        super.setUp()
        suiteName = "group.com.neblii.boundary.\(UUID().uuidString)"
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
        let defaults = NebliiSharedDefaults(suiteName: suiteName)
        let reloader = BoundaryWidgetReloader()
        let manager = NebliiLiveActivityManager(
            sharedDefaults: defaults,
            activityController: BoundaryLiveActivityController(),
            widgetReloader: reloader
        )
        let coordinator = NebliiRootCoordinator(
            sharedDefaults: defaults,
            liveActivityManager: manager
        )
        return BoundaryCoordinatorHarness(coordinator: coordinator, defaults: defaults, reloader: reloader)
    }

    @MainActor
    func testBootstrapGuardPreservesStateAndPreexistingCompletedProfile() throws {
        let container = try NebliiModelContainerFactory.makeContainer(inMemory: true)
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
        let task = NebliiTask(title: "Deep writing", emoji: "✍️", durationMinutes: 35)

        coordinator.router.push(.appSettings)
        coordinator.router.push(.taskDetail(task.id))
        coordinator.router.present(.moodCheckIn)
        coordinator.isShowingWidgetGuide = true

        coordinator.startFocus(for: task)

        XCTAssertEqual(coordinator.focusedTask?.id, task.id)
        XCTAssertEqual(coordinator.router.selectedTab, .focus)
        XCTAssertTrue(coordinator.router.navigationPath.isEmpty)
        XCTAssertNil(coordinator.router.activeSheet)
        XCTAssertFalse(coordinator.isShowingWidgetGuide)

        let invalidAppearanceProfile = UserProfile(
            preferredAppearanceRaw: "invalid"
        )
        XCTAssertNil(coordinator.preferredColorScheme(for: invalidAppearanceProfile))

        let uppercaseAppearance = UserProfile(preferredAppearanceRaw: "DARK")
        XCTAssertNil(coordinator.preferredColorScheme(for: uppercaseAppearance))

        let emptyAppearance = UserProfile(preferredAppearanceRaw: "")
        XCTAssertNil(coordinator.preferredColorScheme(for: emptyAppearance))
    }

    @MainActor
    func testRecordMoodCheckInEnergyClampingAndTrimming() throws {
        let container = try NebliiModelContainerFactory.makeContainer(inMemory: true)
        let coordinator = makeCoordinator().coordinator
        let inputs: [MoodInputCase] = [
            MoodInputCase(rawEnergy: 0, rawNote: "  \n\t  ", expectedEnergy: 1, expectedNote: ""),
            MoodInputCase(rawEnergy: -4, rawNote: "\nCalm start\t ", expectedEnergy: 1, expectedNote: "Calm start"),
            MoodInputCase(rawEnergy: 1, rawNote: "Boundary low", expectedEnergy: 1, expectedNote: "Boundary low"),
            MoodInputCase(rawEnergy: 5, rawNote: "Boundary high", expectedEnergy: 5, expectedNote: "Boundary high"),
            MoodInputCase(rawEnergy: 6, rawNote: "Clamped six", expectedEnergy: 5, expectedNote: "Clamped six"),
            MoodInputCase(rawEnergy: 42, rawNote: "Clamped high", expectedEnergy: 5, expectedNote: "Clamped high")
        ]

        for item in inputs {
            coordinator.recordMoodCheckIn(
                mood: .calm,
                energyLevel: item.rawEnergy,
                note: item.rawNote,
                in: container.mainContext
            )
        }

        let reflections = try container.mainContext.fetch(FetchDescriptor<MoodReflection>())
        XCTAssertEqual(reflections.count, inputs.count)

        let byNote = Dictionary(
            reflections.map { ($0.note, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        for item in inputs {
            let stored = try XCTUnwrap(byNote[item.expectedNote])
            XCTAssertEqual(stored.energyLevel, item.expectedEnergy)
            XCTAssertEqual(stored.mood, .calm)
        }
    }

    @MainActor
    func testSyncWidgetTasksChronologicalOrderingAndAccountDeletionMultipleProfiles() throws {
        let container = try NebliiModelContainerFactory.makeContainer(inMemory: true)
        let harness = makeCoordinator()
        let coordinator = harness.coordinator

        let baseDay = Date(timeIntervalSince1970: 1_700_000_000)
        let calendar = Calendar(identifier: .gregorian)
        let earlier = baseDay.addingTimeInterval(600)
        let later = baseDay.addingTimeInterval(3_600)
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: baseDay) ?? baseDay

        let anytimeTask = NebliiTask(title: "Anytime", section: .anytime)
        let laterTask = NebliiTask(title: "Later", section: .day, scheduledDate: baseDay, startTime: later)
        let earlierTask = NebliiTask(title: "Earlier", section: .morning, scheduledDate: baseDay, startTime: earlier)
        let tomorrowTask = NebliiTask(title: "Tomorrow", section: .morning, scheduledDate: tomorrow, startTime: tomorrow)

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

        coordinator.handleAccountDeleted(in: container.mainContext)

        let profiles = try container.mainContext.fetch(FetchDescriptor<UserProfile>())
        XCTAssertEqual(profiles.count, 1)
        XCTAssertFalse(try XCTUnwrap(profiles.first).hasCompletedOnboarding)
        XCTAssertTrue(coordinator.router.navigationPath.isEmpty)
        XCTAssertNil(coordinator.router.activeSheet)
        XCTAssertNil(coordinator.focusedTask)
        XCTAssertFalse(coordinator.isShowingWidgetGuide)
        XCTAssertTrue(coordinator.router.isShowingOnboarding)
        XCTAssertTrue(harness.defaults.loadWidgetTasks().isEmpty)
        XCTAssertEqual(harness.reloader.reloadAllCount, 2)
    }
}
