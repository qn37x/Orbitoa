import Foundation
import SwiftUI
import Testing

@testable import NebliiApp

@Suite("App Blocking & Celestial Mood")
struct AppBlockingEngineTests {
    @Test("AppBlockingConfiguration clamps task thresholds and evaluates unlock rules")
    func unlockThresholdEvaluation() {
        let clampedLow = AppBlockingConfiguration(
            isEnabled: true,
            requiredTasksToUnlock: 0,
            blockedAppIDs: ["app.instagram"]
        )
        #expect(clampedLow.requiredTasksToUnlock == AppBlockingConfiguration.minRequiredTasks)

        let clampedHigh = AppBlockingConfiguration(
            isEnabled: true,
            requiredTasksToUnlock: 42,
            blockedAppIDs: ["app.instagram", "app.tiktok"]
        )
        #expect(clampedHigh.requiredTasksToUnlock == AppBlockingConfiguration.maxRequiredTasks)

        let config = AppBlockingConfiguration(
            isEnabled: true,
            requiredTasksToUnlock: 3,
            blockedAppIDs: ["app.instagram", "app.tiktok"]
        )
        #expect(!config.isUnlocked(completedTasksToday: 0))
        #expect(!config.isUnlocked(completedTasksToday: 2))
        #expect(config.remainingTasksToUnlock(completedTasksToday: 2) == 1)
        #expect(config.isUnlocked(completedTasksToday: 3))
        #expect(config.remainingTasksToUnlock(completedTasksToday: 3) == 0)
        #expect(config.summaryText == "2 apps • 3 tasks")
    }

    @MainActor
    @Test("AppBlockingStore persists configuration across UserDefaults reloads")
    func storePersistenceRoundTrip() {
        let suiteName = "neblii.tests.appBlocking.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = AppBlockingStore(defaults: defaults, storageKey: "test.blocking")
        store.configuration.isEnabled = true
        store.setRequiredTasks(5)
        store.toggleApp("app.instagram")
        #expect(store.addCustomApp(named: "Bluesky"))

        let reloaded = AppBlockingStore(defaults: defaults, storageKey: "test.blocking")
        #expect(reloaded.configuration.isEnabled)
        #expect(reloaded.configuration.requiredTasksToUnlock == 5)
        #expect(reloaded.configuration.blockedAppIDs.contains("app.instagram"))
        #expect(reloaded.configuration.customApps.contains { $0.name == "Bluesky" })
    }

    @Test("Celestial mood check-in steps expose phase subtitles and Light/Dark canvas stops")
    func celestialMoodMetadata() {
        #expect(MoodCheckInStep.veryUnpleasant.phaseSubtitle == "Deep Eclipse")
        #expect(MoodCheckInStep.neutral.phaseSubtitle == "Balanced Orbit")
        #expect(MoodCheckInStep.veryPleasant.phaseSubtitle == "Full Solar Flare")

        for step in MoodCheckInStep.allCases {
            #expect(NebliiColor.moodCanvasColors(for: step.rawValue, colorScheme: .dark).count == 2)
            #expect(NebliiColor.moodCanvasColors(for: step.rawValue, colorScheme: .light).count == 2)
        }
    }
}
