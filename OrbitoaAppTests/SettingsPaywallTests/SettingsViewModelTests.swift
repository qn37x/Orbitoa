import Foundation
import SwiftData
import XCTest

@testable import OrbitoaApp

final class SettingsViewModelTests: XCTestCase {
    @MainActor
    func testDisplayNameAndPreferenceMutationsPersist() throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let profile = UserProfile(displayName: "Alex", planningStyle: .hybridVisual)
        context.insert(profile)
        try context.save()

        let viewModel = SettingsViewModel(
            now: Date(timeIntervalSince1970: 1_700_000_000),
            initialSession: DesktopPairingEngine.makeSession(seed: 42)
        )

        XCTAssertFalse(viewModel.updateDisplayName("   \n ", profile: profile, in: context))
        XCTAssertEqual(viewModel.errorMessage, "Display name cannot be empty.")
        XCTAssertEqual(profile.displayName, "Alex")

        XCTAssertTrue(viewModel.updateDisplayName("  Sam Rivera  ", profile: profile, in: context))
        XCTAssertEqual(profile.displayName, "Sam Rivera")
        XCTAssertNil(viewModel.errorMessage)

        let overlong = String(repeating: "A", count: 80)
        XCTAssertTrue(viewModel.updateDisplayName(overlong, profile: profile, in: context))
        XCTAssertEqual(profile.displayName.count, 60)

        viewModel.updatePlanningStyle(.structuredRoutines, profile: profile, in: context)
        viewModel.updateAppearance(.dark, profile: profile, in: context)
        viewModel.updateUse24HourClock(true, profile: profile, in: context)
        viewModel.updateNotificationsEnabled(false, profile: profile, in: context)
        viewModel.updateHapticsEnabled(false, profile: profile, in: context)
        viewModel.updatePreferredSoundscape(.rainOnWindow, profile: profile, in: context)

        let fetchedProfiles = try context.fetch(FetchDescriptor<UserProfile>())
        let saved = try XCTUnwrap(fetchedProfiles.first)
        XCTAssertEqual(saved.planningStyle, .structuredRoutines)
        XCTAssertEqual(saved.preferredAppearanceRaw, "dark")
        XCTAssertTrue(saved.use24HourClock)
        XCTAssertFalse(saved.notificationsEnabled)
        XCTAssertFalse(saved.hapticsEnabled)
        XCTAssertEqual(saved.preferredSoundscape, .rainOnWindow)
    }

    @MainActor
    func testExportLocalSummaryJSONContainsSafeCountsOnly() throws {
        let profile = UserProfile(
            displayName: "Alex",
            email: "alex@private.example",
            planningStyle: .flexibleTodos,
            subscriptionTier: .proAnnual,
            currentStreakDays: 6,
            longestStreakDays: 11,
            preferredAppearanceRaw: "light"
        )
        let tasks = [
            OrbitoaTask(title: "One", isCompleted: true),
            OrbitoaTask(title: "Two", isCompleted: false),
            OrbitoaTask(title: "Three", isCompleted: true)
        ]
        let routines = [
            RoutineTemplate(title: "Morning", isActive: true),
            RoutineTemplate(title: "Evening", isActive: false)
        ]

        let viewModel = SettingsViewModel()
        let jsonString = viewModel.exportLocalSummaryJSON(
            profile: profile,
            tasks: tasks,
            routines: routines
        )

        XCTAssertFalse(jsonString.contains("alex@private.example"))
        XCTAssertEqual(viewModel.lastExportJSON, jsonString)

        let data = try XCTUnwrap(jsonString.data(using: .utf8))
        let decoded = try JSONDecoder().decode(LocalWorkspaceSummaryExport.self, from: data)
        XCTAssertEqual(decoded.schemaVersion, 1)
        XCTAssertEqual(decoded.displayName, "Alex")
        XCTAssertEqual(decoded.planningStyle, "flexibleTodos")
        XCTAssertEqual(decoded.subscriptionTier, "proAnnual")
        XCTAssertEqual(decoded.appearance, "light")
        XCTAssertEqual(decoded.currentStreakDays, 6)
        XCTAssertEqual(decoded.longestStreakDays, 11)
        XCTAssertEqual(decoded.totalTasks, 3)
        XCTAssertEqual(decoded.completedTasks, 2)
        XCTAssertEqual(decoded.totalRoutines, 2)
        XCTAssertEqual(decoded.activeRoutines, 1)
    }

    @MainActor
    func testResetDemoWorkspaceClearsCustomEntitiesAndReseeds() throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext

        let customTask = OrbitoaTask(title: "Custom Temporary Task")
        let customProfile = UserProfile(displayName: "Custom User", subscriptionTier: .proMonthly)
        context.insert(customTask)
        context.insert(customProfile)
        try context.save()

        let viewModel = SettingsViewModel()
        let didReset = viewModel.resetDemoWorkspace(
            in: context,
            referenceDate: Date(timeIntervalSince1970: 1_700_000_000)
        )
        XCTAssertTrue(didReset)
        XCTAssertNil(viewModel.errorMessage)

        let tasks = try context.fetch(FetchDescriptor<OrbitoaTask>())
        let profiles = try context.fetch(FetchDescriptor<UserProfile>())
        let routines = try context.fetch(FetchDescriptor<RoutineTemplate>())
        let calendars = try context.fetch(FetchDescriptor<CalendarConnection>())

        XCTAssertFalse(tasks.contains(where: { $0.title == "Custom Temporary Task" }))
        XCTAssertEqual(tasks.count, 6)
        XCTAssertEqual(profiles.count, 1)
        XCTAssertEqual(profiles.first?.displayName, "Alex")
        XCTAssertEqual(profiles.first?.subscriptionTier, .free)
        XCTAssertEqual(routines.count, 3)
        XCTAssertEqual(calendars.count, 2)
    }
}
