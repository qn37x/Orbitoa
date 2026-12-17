import SwiftUI
import XCTest

@testable import YolloaApp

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
        let trophyID = UUID()
        let otherTrophyID = UUID()

        XCTAssertEqual(AppSheet.taskComposer(editingTaskID: nil).id, "taskComposer-new")
        XCTAssertEqual(
            AppSheet.taskComposer(editingTaskID: taskID).id,
            "taskComposer-\(taskID.uuidString)"
        )
        XCTAssertEqual(AppSheet.aiCompanion.id, "aiCompanion")
        XCTAssertEqual(AppSheet.moodCheckIn.id, "moodCheckIn")
        XCTAssertEqual(AppSheet.paywall.id, "paywall")
        XCTAssertEqual(
            AppSheet.trophyDetail(trophyID).id,
            "trophyDetail-\(trophyID.uuidString)"
        )
        XCTAssertNotEqual(
            AppSheet.taskComposer(editingTaskID: taskID).id,
            AppSheet.taskComposer(editingTaskID: otherTaskID).id
        )
        XCTAssertNotEqual(
            AppSheet.trophyDetail(trophyID).id,
            AppSheet.trophyDetail(otherTrophyID).id
        )

        let sheets: [AppSheet] = [
            .taskComposer(editingTaskID: nil),
            .taskComposer(editingTaskID: taskID),
            .aiCompanion,
            .moodCheckIn,
            .paywall,
            .trophyDetail(trophyID)
        ]

        let ids = Set(sheets.map(\.id))
        XCTAssertEqual(ids.count, sheets.count)
    }

    func testDeepLinkParsingValidURLs() throws {
        let taskID = UUID()
        let cases: [(String, YolloaDeepLink)] = [
            ("yolloa://today", .tab(.today)),
            ("YOLLOA://TODAY", .tab(.today)),
            ("YoLlOa://ToDo", .tab(.todo)),
            ("yolloa://focus", .tab(.focus)),
            ("yolloa://Focus", .tab(.focus)),
            ("yolloa://progress", .tab(.progress)),
            ("yolloa://PROGRESS", .tab(.progress)),
            ("yolloa://ai", .aiCompanion),
            ("YOLLOA://AI", .aiCompanion),
            ("yolloa://settings", .route(.appSettings)),
            ("yolloa://SETTINGS", .route(.appSettings)),
            ("yolloa://paywall", .route(.paywall)),
            ("yolloa://Paywall", .route(.paywall)),
            ("yolloa://calendars", .route(.calendarSettings)),
            ("yolloa://CALENDARS", .route(.calendarSettings)),
            ("yolloa://task/\(taskID.uuidString)", .task(taskID)),
            ("YOLLOA://TASK/\(taskID.uuidString.lowercased())", .task(taskID)),
            ("yolloa://task/\(taskID.uuidString)/edit", .task(taskID))
        ]

        for (urlString, expected) in cases {
            let url = try XCTUnwrap(URL(string: urlString))
            XCTAssertEqual(YolloaDeepLink.parse(url), expected, "Failed parsing \(urlString)")
        }
    }

    func testDeepLinkParsingRejectsInvalidURLs() throws {
        let validID = UUID()
        let invalidURLs = [
            "https://yolloa.app/today",
            "http://today",
            "yolloaapp://today",
            "today",
            "yolloa://",
            "yolloa:///today",
            "yolloa://unknown-route",
            "yolloa://task",
            "yolloa://task/",
            "yolloa://task/not-a-valid-uuid",
            "yolloa://task/extra/\(validID.uuidString)"
        ]

        for urlString in invalidURLs {
            let url = try XCTUnwrap(URL(string: urlString))
            XCTAssertNil(YolloaDeepLink.parse(url), "Expected nil for \(urlString)")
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
            activeSheet: .paywall,
            isShowingOnboarding: true
        )
        XCTAssertEqual(customRouter.selectedTab, .focus)
        XCTAssertEqual(customRouter.navigationPath, [.appSettings])
        XCTAssertEqual(customRouter.activeSheet, .paywall)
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

        router.present(.paywall)
        XCTAssertEqual(router.activeSheet, .paywall)

        router.dismissSheet()
        XCTAssertNil(router.activeSheet)
    }

    @MainActor
    func testRouterHandleDeepLinkUpdatesStateAndIgnoresInvalidLinks() async throws {
        let router = AppRouter()
        router.push(.appSettings)
        router.present(.moodCheckIn)

        let focusURL = try XCTUnwrap(URL(string: "yolloa://focus"))
        XCTAssertTrue(router.handleDeepLink(focusURL))
        XCTAssertEqual(router.selectedTab, .focus)
        XCTAssertTrue(router.navigationPath.isEmpty)
        XCTAssertNil(router.activeSheet)

        router.push(.routinesLibrary)
        let aiURL = try XCTUnwrap(URL(string: "yolloa://ai"))
        XCTAssertTrue(router.handleDeepLink(aiURL))
        XCTAssertEqual(router.selectedTab, .focus)
        XCTAssertEqual(router.navigationPath, [.routinesLibrary])
        XCTAssertEqual(router.activeSheet, .aiCompanion)

        let taskID = UUID()
        let taskURL = try XCTUnwrap(URL(string: "yolloa://task/\(taskID.uuidString)"))
        XCTAssertTrue(router.handleDeepLink(taskURL))
        XCTAssertEqual(router.selectedTab, .today)
        XCTAssertEqual(router.navigationPath, [.taskDetail(taskID)])
        XCTAssertNil(router.activeSheet)

        router.present(.moodCheckIn)
        let paywallURL = try XCTUnwrap(URL(string: "yolloa://paywall"))
        XCTAssertTrue(router.handleDeepLink(paywallURL))
        XCTAssertEqual(router.selectedTab, .today)
        XCTAssertEqual(router.navigationPath, [.taskDetail(taskID), .paywall])
        XCTAssertNil(router.activeSheet)

        router.present(.aiCompanion)
        let invalidURL = try XCTUnwrap(URL(string: "https://example.com/today"))
        XCTAssertFalse(router.handleDeepLink(invalidURL))
        XCTAssertEqual(router.selectedTab, .today)
        XCTAssertEqual(router.navigationPath, [.taskDetail(taskID), .paywall])
        XCTAssertEqual(router.activeSheet, .aiCompanion)
    }

    @MainActor
    func testTabShellViewInstantiatesAcrossTabsAndBannerStates() async {
        for tab in AppTab.allCases {
            let router = AppRouter(selectedTab: tab)
            let shellWithBanner = YolloaTabShellView(
                router: router,
                showProBanner: true,
                onTapPro: {},
                onTapAICompanion: {},
                todo: { Text("Todo") },
                today: { Text("Today") },
                focus: { Text("Focus") },
                progress: { Text("Progress") }
            )
            let shellWithoutBanner = YolloaTabShellView(
                router: router,
                showProBanner: false,
                onTapPro: nil,
                onTapAICompanion: {},
                todo: { Text("Todo") },
                today: { Text("Today") },
                focus: { Text("Focus") },
                progress: { Text("Progress") }
            )
            _ = shellWithBanner.body
            _ = shellWithoutBanner.body
            XCTAssertEqual(router.selectedTab, tab)
        }
    }
}
