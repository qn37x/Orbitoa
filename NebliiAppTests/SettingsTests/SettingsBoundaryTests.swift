import Foundation
import SwiftData
import SwiftUI
import XCTest

@testable import NebliiApp

final class SettingsBoundaryTests: XCTestCase {
    func testAppAppearancePreferenceAndLegalDocumentBoundaries() {
        XCTAssertEqual(AppAppearancePreference.system.systemImage, "circle.lefthalf.filled")
        XCTAssertEqual(AppAppearancePreference.light.systemImage, "sun.max.fill")
        XCTAssertEqual(AppAppearancePreference.dark.systemImage, "moon.stars.fill")

        XCTAssertNil(AppAppearancePreference.system.colorScheme)
        XCTAssertEqual(AppAppearancePreference.light.colorScheme, .light)
        XCTAssertEqual(AppAppearancePreference.dark.colorScheme, .dark)

        XCTAssertEqual(AppAppearancePreference(rawPreference: "system"), .system)
        XCTAssertEqual(AppAppearancePreference(rawPreference: "light"), .light)
        XCTAssertEqual(AppAppearancePreference(rawPreference: "dark"), .dark)
        XCTAssertEqual(AppAppearancePreference(rawPreference: ""), .system)
        XCTAssertEqual(AppAppearancePreference(rawPreference: "DARK"), .system)
        XCTAssertEqual(AppAppearancePreference(rawPreference: "sepia"), .system)

        let kinds = LegalDocumentKind.allCases
        XCTAssertEqual(kinds.count, 4)
        XCTAssertEqual(Set(kinds.map(\.title)).count, 4)
        XCTAssertEqual(Set(kinds.map(\.systemImage)).count, 4)
        for kind in kinds {
            XCTAssertFalse(kind.title.isEmpty)
            XCTAssertFalse(kind.subtitle.isEmpty)
            XCTAssertFalse(kind.lastUpdated.isEmpty)
            XCTAssertFalse(kind.sections.isEmpty)
            for section in kind.sections {
                XCTAssertFalse(section.heading.isEmpty)
                XCTAssertFalse(section.body.isEmpty)
                if let badge = section.badgeText {
                    XCTAssertFalse(badge.isEmpty)
                }
            }
        }
    }


    @MainActor
    func testSettingsViewModelDisplayNameAndAllPreferenceToggles() throws {
        let container = try NebliiModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let profile = UserProfile(displayName: "Alex")
        context.insert(profile)
        try context.save()

        let viewModel = SettingsViewModel()

        XCTAssertFalse(viewModel.updateDisplayName("", profile: profile, in: context))
        XCTAssertEqual(viewModel.errorMessage, "Display name cannot be empty.")

        let exact60 = String(repeating: "Z", count: 60)
        XCTAssertTrue(viewModel.updateDisplayName(exact60, profile: profile, in: context))
        XCTAssertEqual(profile.displayName, exact60)
        XCTAssertEqual(viewModel.statusMessage, "Display name saved.")

        let padded60 = "  " + String(repeating: "B", count: 60) + "  "
        XCTAssertTrue(viewModel.updateDisplayName(padded60, profile: profile, in: context))
        XCTAssertEqual(profile.displayName, String(repeating: "B", count: 60))

        viewModel.updateUse24HourClock(true, profile: profile, in: context)
        XCTAssertEqual(viewModel.statusMessage, "24-hour clock enabled.")
        viewModel.updateUse24HourClock(false, profile: profile, in: context)
        XCTAssertEqual(viewModel.statusMessage, "12-hour clock enabled.")

        viewModel.updateNotificationsEnabled(false, profile: profile, in: context)
        XCTAssertEqual(viewModel.statusMessage, "Reminders paused.")
        viewModel.updateNotificationsEnabled(true, profile: profile, in: context)
        XCTAssertEqual(viewModel.statusMessage, "Reminders enabled.")

        viewModel.updateHapticsEnabled(false, profile: profile, in: context)
        XCTAssertEqual(viewModel.statusMessage, "Haptics turned off.")
        viewModel.updateHapticsEnabled(true, profile: profile, in: context)
        XCTAssertEqual(viewModel.statusMessage, "Haptics enabled.")

        viewModel.updateAppearance(.light, profile: profile, in: context)
        XCTAssertEqual(viewModel.statusMessage, "Appearance set to Light.")
        viewModel.updateAppearance(.system, profile: profile, in: context)
        XCTAssertEqual(viewModel.statusMessage, "Appearance set to System.")

        viewModel.updatePlanningStyle(.flexibleTodos, profile: profile, in: context)
        XCTAssertEqual(viewModel.statusMessage, "Planning style set to Flexible To-Dos.")
        viewModel.updatePreferredSoundscape(.silence, profile: profile, in: context)
        XCTAssertEqual(viewModel.statusMessage, "Default soundscape set to Silence.")

        let saved = try XCTUnwrap(context.fetch(FetchDescriptor<UserProfile>()).first)
        XCTAssertFalse(saved.use24HourClock)
        XCTAssertTrue(saved.notificationsEnabled)
        XCTAssertTrue(saved.hapticsEnabled)
        XCTAssertEqual(saved.preferredAppearanceRaw, "system")
        XCTAssertEqual(saved.planningStyle, .flexibleTodos)
        XCTAssertEqual(saved.preferredSoundscape, .silence)
    }

    @MainActor

    @MainActor
    func testExportNilProfileInvalidAppearanceAndFullWorkspaceReset() throws {
        let viewModel = SettingsViewModel()

        let emptyJSON = viewModel.exportLocalSummaryJSON(profile: nil, tasks: [], routines: [])
        XCTAssertEqual(viewModel.statusMessage, "Exported local workspace summary JSON.")
        let emptyData = try XCTUnwrap(emptyJSON.data(using: .utf8))
        let decodedEmpty = try JSONDecoder().decode(LocalWorkspaceSummaryExport.self, from: emptyData)
        XCTAssertEqual(decodedEmpty.displayName, "Neblii Friend")
        XCTAssertEqual(decodedEmpty.planningStyle, "hybridVisual")
        XCTAssertEqual(decodedEmpty.appearance, "system")
        XCTAssertEqual(decodedEmpty.totalTasks, 0)
        XCTAssertEqual(decodedEmpty.totalRoutines, 0)

        let fallbackProfile = UserProfile(
            displayName: "Casey",
            email: "secret@neblii.test",
            authProvider: "apple-secret",
            preferredAppearanceRaw: "neon-invalid"
        )
        let fallbackJSON = viewModel.exportLocalSummaryJSON(
            profile: fallbackProfile,
            tasks: [],
            routines: []
        )
        XCTAssertFalse(fallbackJSON.contains("secret@neblii.test"))
        XCTAssertFalse(fallbackJSON.contains("apple-secret"))
        let fallbackData = try XCTUnwrap(fallbackJSON.data(using: .utf8))
        let decodedFallback = try JSONDecoder().decode(
            LocalWorkspaceSummaryExport.self,
            from: fallbackData
        )
        XCTAssertEqual(decodedFallback.appearance, "system")

        let container = try NebliiModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        context.insert(RoutineTemplate(title: "Custom Routine", isActive: true))
        context.insert(
            CalendarConnection(
                provider: .googleCalendar,
                accountEmail: "custom@example.com",
                calendarIdentifier: "cal-1",
                calendarTitle: "Custom Cal"
            )
        )
        try context.save()

        let didReset = viewModel.resetDemoWorkspace(
            in: context,
            referenceDate: Date(timeIntervalSince1970: 1_700_000_000)
        )
        XCTAssertTrue(didReset)
        XCTAssertEqual(viewModel.statusMessage, "Demo workspace reset to defaults.")

        let routines = try context.fetch(FetchDescriptor<RoutineTemplate>())
        let calendars = try context.fetch(FetchDescriptor<CalendarConnection>())
        XCTAssertFalse(routines.contains(where: { $0.title == "Custom Routine" }))
        XCTAssertFalse(calendars.contains(where: { $0.calendarTitle == "Custom Cal" }))
    }
}
