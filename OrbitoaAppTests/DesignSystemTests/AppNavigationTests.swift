import SwiftUI
import XCTest

@testable import OrbitoaApp

final class AppNavigationTests: XCTestCase {
    func testAppTabMetadataIsComplete() {
        XCTAssertEqual(AppTab.allCases, [.todo, .today, .focus, .progress])
        XCTAssertEqual(Set(AppTab.allCases.map(\.title)).count, AppTab.allCases.count)
        XCTAssertEqual(Set(AppTab.allCases.map(\.systemImage)).count, AppTab.allCases.count)
        XCTAssertEqual(Set(AppTab.allCases.map(\.accessibilityLabel)).count, AppTab.allCases.count)
        XCTAssertEqual(AppTab.todo.systemImage, "checkmark.square")
        XCTAssertEqual(AppTab.today.systemImage, "calendar")
        XCTAssertEqual(AppTab.focus.systemImage, "circle.dashed")
        XCTAssertEqual(AppTab.progress.systemImage, "chart.bar.fill")

        for tab in AppTab.allCases {
            XCTAssertEqual(tab.id, tab.rawValue)
            XCTAssertFalse(tab.title.isEmpty)
            XCTAssertFalse(tab.systemImage.isEmpty)
            XCTAssertFalse(tab.accessibilityLabel.isEmpty)
        }
    }

    func testAppSheetIdentifiersAreUnique() {
        let taskID = UUID()
        let otherTaskID = UUID()

        XCTAssertEqual(AppSheet.taskComposer(editingTaskID: nil).id, "taskComposer-new")
        XCTAssertEqual(
            AppSheet.taskComposer(editingTaskID: taskID).id,
            "taskComposer-\(taskID.uuidString)"
        )
        XCTAssertEqual(AppSheet.aiCompanion.id, "aiCompanion")
        XCTAssertEqual(AppSheet.moodCheckIn.id, "moodCheckIn")
        XCTAssertNotEqual(
            AppSheet.taskComposer(editingTaskID: taskID).id,
            AppSheet.taskComposer(editingTaskID: otherTaskID).id
        )

        let sheets: [AppSheet] = [
            .taskComposer(editingTaskID: nil),
            .taskComposer(editingTaskID: taskID),
            .aiCompanion,
            .moodCheckIn
        ]

        let ids = Set(sheets.map(\.id))
        XCTAssertEqual(ids.count, sheets.count)
    }

    func testDeepLinkParsingValidURLs() throws {
        let taskID = UUID()
        let cases: [(String, OrbitoaDeepLink)] = [
            ("orbitoa://today", .tab(.today)),
            ("ORBITOA://TODAY", .tab(.today)),
            ("orbitoa://ToDo", .tab(.todo)),
            ("orbitoa://focus", .tab(.focus)),
            ("orbitoa://Focus", .tab(.focus)),
            ("orbitoa://progress", .tab(.progress)),
            ("orbitoa://PROGRESS", .tab(.progress)),
            ("orbitoa://ai", .aiCompanion),
            ("ORBITOA://AI", .aiCompanion),
            ("orbitoa://settings", .route(.appSettings)),
            ("orbitoa://SETTINGS", .route(.appSettings)),
            ("orbitoa://calendars", .route(.calendarSettings)),
            ("orbitoa://CALENDARS", .route(.calendarSettings)),
            ("orbitoa://task/\(taskID.uuidString)", .task(taskID)),
            ("ORBITOA://TASK/\(taskID.uuidString.lowercased())", .task(taskID)),
            ("orbitoa://task/\(taskID.uuidString)/edit", .task(taskID))
        ]

        for (urlString, expected) in cases {
            let url = try XCTUnwrap(URL(string: urlString))
            XCTAssertEqual(OrbitoaDeepLink.parse(url), expected, "Failed parsing \(urlString)")
        }
    }

    func testDeepLinkParsingRejectsInvalidURLs() throws {
        let validID = UUID()
        let invalidURLs = [
            "https://orbitoa.app/today",
            "http://today",
            "orbitoaapp://today",
            "today",
            "orbitoa://",
            "orbitoa:///today",
            "orbitoa://unknown-route",
            "orbitoa://task",
            "orbitoa://task/",
            "orbitoa://task/not-a-valid-uuid",
            "orbitoa://task/extra/\(validID.uuidString)",
            "orbitoa://paywall",
            "orbitoa://Paywall"
        ]

        for urlString in invalidURLs {
            let url = try XCTUnwrap(URL(string: urlString))
            XCTAssertNil(OrbitoaDeepLink.parse(url), "Expected nil for \(urlString)")
        }
    }

    @MainActor
    func testRouterStackAndSheetTransitions() async {
        let router = AppRouter()
        XCTAssertEqual(router.selectedTab, .today)
        XCTAssertTrue(router.navigationPath.isEmpty)
        XCTAssertNil(router.activeSheet)
        XCTAssertFalse(router.isShowingOnboarding)

        let customRouter = AppRouter(
            selectedTab: .focus,
            navigationPath: [.appSettings],
            activeSheet: .moodCheckIn,
            isShowingOnboarding: true
        )
        XCTAssertEqual(customRouter.selectedTab, .focus)
        XCTAssertEqual(customRouter.navigationPath, [.appSettings])
        XCTAssertEqual(customRouter.activeSheet, .moodCheckIn)
        XCTAssertTrue(customRouter.isShowingOnboarding)

        router.pop()
        XCTAssertTrue(router.navigationPath.isEmpty)
        XCTAssertEqual(router.selectedTab, .today)
        XCTAssertNil(router.activeSheet)

        router.popToRoot()
        XCTAssertTrue(router.navigationPath.isEmpty)

        router.push(.appSettings)
        router.push(.calendarSettings)
        router.push(.legalPrivacy)
        XCTAssertEqual(router.navigationPath, [.appSettings, .calendarSettings, .legalPrivacy])

        router.pop()
        XCTAssertEqual(router.navigationPath, [.appSettings, .calendarSettings])

        router.popToRoot()
        XCTAssertTrue(router.navigationPath.isEmpty)

        router.present(.aiCompanion)
        XCTAssertEqual(router.activeSheet, .aiCompanion)

        router.present(.moodCheckIn)
        XCTAssertEqual(router.activeSheet, .moodCheckIn)

        router.dismissSheet()
        XCTAssertNil(router.activeSheet)
    }

    @MainActor
    func testRouterHandleDeepLinkUpdatesStateAndIgnoresInvalidLinks() async throws {
        let router = AppRouter()
        router.push(.appSettings)
        router.present(.moodCheckIn)

        let focusURL = try XCTUnwrap(URL(string: "orbitoa://focus"))
        XCTAssertTrue(router.handleDeepLink(focusURL))
        XCTAssertEqual(router.selectedTab, .focus)
        XCTAssertTrue(router.navigationPath.isEmpty)
        XCTAssertNil(router.activeSheet)

        router.push(.routinesLibrary)
        let aiURL = try XCTUnwrap(URL(string: "orbitoa://ai"))
        XCTAssertTrue(router.handleDeepLink(aiURL))
        XCTAssertEqual(router.selectedTab, .focus)
        XCTAssertEqual(router.navigationPath, [.routinesLibrary])
        XCTAssertEqual(router.activeSheet, .aiCompanion)

        let taskID = UUID()
        let taskURL = try XCTUnwrap(URL(string: "orbitoa://task/\(taskID.uuidString)"))
        XCTAssertTrue(router.handleDeepLink(taskURL))
        XCTAssertEqual(router.selectedTab, .today)
        XCTAssertEqual(router.navigationPath, [.taskDetail(taskID)])
        XCTAssertNil(router.activeSheet)

        router.present(.moodCheckIn)
        let settingsURL = try XCTUnwrap(URL(string: "orbitoa://settings"))
        XCTAssertTrue(router.handleDeepLink(settingsURL))
        XCTAssertEqual(router.selectedTab, .today)
        XCTAssertEqual(router.navigationPath, [.taskDetail(taskID), .appSettings])
        XCTAssertNil(router.activeSheet)

        router.present(.aiCompanion)
        let invalidURL = try XCTUnwrap(URL(string: "https://example.com/today"))
        XCTAssertFalse(router.handleDeepLink(invalidURL))
        let removedPaywallURL = try XCTUnwrap(URL(string: "orbitoa://paywall"))
        XCTAssertFalse(router.handleDeepLink(removedPaywallURL))
        XCTAssertEqual(router.selectedTab, .today)
        XCTAssertEqual(router.navigationPath, [.taskDetail(taskID), .appSettings])
        XCTAssertEqual(router.activeSheet, .aiCompanion)
    }

    @MainActor
    func testTabShellViewInstantiatesAcrossTabs() async {
        for tab in AppTab.allCases {
            let router = AppRouter(selectedTab: tab)
            let shell = OrbitoaTabShellView(
                router: router,
                onTapAICompanion: {},
                todo: { Text("Todo") },
                today: { Text("Today") },
                focus: { Text("Focus") },
                progress: { Text("Progress") }
            )
            _ = shell.body
            XCTAssertEqual(router.selectedTab, tab)
        }
    }

    @MainActor
    func testRouterMaintainsIndependentNavigationPathsPerTab() async {
        let router = AppRouter(selectedTab: .today)
        router.push(.appSettings, in: .today)
        router.push(.routinesLibrary, in: .progress)

        XCTAssertEqual(router.navigationPath(for: .today), [.appSettings])
        XCTAssertEqual(router.navigationPath(for: .progress), [.routinesLibrary])
        XCTAssertTrue(router.navigationPath(for: .todo).isEmpty)
        XCTAssertEqual(router.navigationPath, [.appSettings])

        router.selectedTab = .progress
        XCTAssertEqual(router.navigationPath, [.routinesLibrary])

        router.pop(in: .today)
        XCTAssertTrue(router.navigationPath(for: .today).isEmpty)
        XCTAssertEqual(router.navigationPath(for: .progress), [.routinesLibrary])

        router.push(.calendarSettings, in: .todo)
        router.popAllToRoot()
        for tab in AppTab.allCases {
            XCTAssertTrue(router.navigationPath(for: tab).isEmpty)
        }
    }
}
