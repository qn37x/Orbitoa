import Foundation
import SwiftData
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif
import XCTest

@testable import YolloaApp

final class YolloaDeepLinkAndWiringTests: XCTestCase {
    private var suiteName: String = ""

    override func setUp() {
        super.setUp()
        suiteName = "group.com.yolloa.wiring.\(UUID().uuidString)"
    }

    override func tearDown() {
        if !suiteName.isEmpty {
            UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName)
        }
        suiteName = ""
        super.tearDown()
    }

    func testDeepLinkResolverParsesAllCoreAndExtendedURLs() throws {
        let sampleID = UUID()
        let cases: [(String, YolloaRootDeepLinkAction)] = [
            ("yolloa://today", .core(.tab(.today))),
            ("yolloa://todo", .core(.tab(.todo))),
            ("yolloa://focus", .core(.tab(.focus))),
            ("yolloa://progress", .core(.tab(.progress))),
            ("yolloa://ai", .core(.aiCompanion)),
            ("yolloa://settings", .core(.route(.appSettings))),
            ("yolloa://paywall", .core(.route(.paywall))),
            ("yolloa://calendars", .core(.route(.calendarSettings))),
            ("yolloa://task/\(sampleID.uuidString)", .core(.task(sampleID))),
            ("YOLLOA://ROUTINES", .core(.route(.routinesLibrary))),
            ("Yolloa://Widgets", .widgetGuide),
            ("yolloa://desktop", .core(.route(.desktopCompanion))),
            ("yolloa://legal", .core(.route(.legalPrivacy))),
            ("yolloa://account", .core(.route(.accountManagement))),
            ("yolloa://learn", .learnHub),
            ("yolloa://onboarding", .onboarding),
            ("yolloa://routine/\(sampleID.uuidString)", .core(.route(.routineDetail(sampleID)))),
            ("yolloa://lesson/\(sampleID.uuidString)", .core(.route(.lessonDetail(sampleID))))
        ]

        for (rawURL, expected) in cases {
            let url = try XCTUnwrap(URL(string: rawURL))
            XCTAssertEqual(
                YolloaRootDeepLinkResolver.resolve(url),
                expected,
                "Failed resolving \(rawURL)"
            )
        }
    }

    func testDeepLinkResolverRejectsInvalidURLs() throws {
        let validID = UUID()
        let invalidURLs = [
            "https://yolloa.app/routines",
            "http://widgets",
            "yolloaapp://learn",
            "yolloa://",
            "yolloa:///routines",
            "yolloa://unknown",
            "yolloa://routine",
            "yolloa://routine/",
            "yolloa://routine/not-a-uuid",
            "yolloa://routine/extra/\(validID.uuidString)",
            "yolloa://lesson",
            "yolloa://lesson/invalid-uuid",
            "yolloa://lesson/extra/\(validID.uuidString)"
        ]

        for rawURL in invalidURLs {
            let url = try XCTUnwrap(URL(string: rawURL))
            XCTAssertNil(YolloaRootDeepLinkResolver.resolve(url), "Expected nil for \(rawURL)")
        }
    }

    @MainActor
    func testCoordinatorHandleIncomingURLRoutesAllDestinations() throws {
        let defaults = YolloaSharedDefaults(suiteName: suiteName)
        let coordinator = YolloaRootCoordinator(sharedDefaults: defaults)
        let sampleID = UUID()

        XCTAssertTrue(coordinator.handleIncomingURL(try XCTUnwrap(URL(string: "yolloa://widgets"))))
        XCTAssertTrue(coordinator.isShowingWidgetGuide)
        XCTAssertFalse(coordinator.isShowingLearnHub)

        XCTAssertTrue(coordinator.handleIncomingURL(try XCTUnwrap(URL(string: "yolloa://learn"))))
        XCTAssertTrue(coordinator.isShowingLearnHub)
        XCTAssertFalse(coordinator.isShowingWidgetGuide)

        XCTAssertTrue(coordinator.handleIncomingURL(try XCTUnwrap(URL(string: "yolloa://onboarding"))))
        XCTAssertTrue(coordinator.router.isShowingOnboarding)
        XCTAssertFalse(coordinator.isShowingLearnHub)

        XCTAssertTrue(coordinator.handleIncomingURL(try XCTUnwrap(URL(string: "yolloa://routines"))))
        XCTAssertEqual(coordinator.router.navigationPath.last, .routinesLibrary)

        let routineURL = try XCTUnwrap(URL(string: "yolloa://routine/\(sampleID.uuidString)"))
        XCTAssertTrue(coordinator.handleIncomingURL(routineURL))
        XCTAssertEqual(coordinator.router.navigationPath.last, .routineDetail(sampleID))

        let lessonURL = try XCTUnwrap(URL(string: "yolloa://lesson/\(sampleID.uuidString)"))
        XCTAssertTrue(coordinator.handleIncomingURL(lessonURL))
        XCTAssertEqual(coordinator.router.navigationPath.last, .lessonDetail(sampleID))

        XCTAssertTrue(coordinator.handleIncomingURL(try XCTUnwrap(URL(string: "yolloa://desktop"))))
        XCTAssertEqual(coordinator.router.navigationPath.last, .desktopCompanion)

        XCTAssertTrue(coordinator.handleIncomingURL(try XCTUnwrap(URL(string: "yolloa://legal"))))
        XCTAssertEqual(coordinator.router.navigationPath.last, .legalPrivacy)

        XCTAssertTrue(coordinator.handleIncomingURL(try XCTUnwrap(URL(string: "yolloa://account"))))
        XCTAssertEqual(coordinator.router.navigationPath.last, .accountManagement)

        XCTAssertTrue(coordinator.handleIncomingURL(try XCTUnwrap(URL(string: "yolloa://ai"))))
        XCTAssertEqual(coordinator.router.activeSheet, .aiCompanion)

        XCTAssertTrue(coordinator.handleIncomingURL(try XCTUnwrap(URL(string: "yolloa://todo"))))
        XCTAssertEqual(coordinator.router.selectedTab, .todo)
        XCTAssertTrue(coordinator.router.navigationPath.isEmpty)
        XCTAssertNil(coordinator.router.activeSheet)

        let invalidURL = try XCTUnwrap(URL(string: "https://example.com/today"))
        XCTAssertFalse(coordinator.handleIncomingURL(invalidURL))
        XCTAssertEqual(coordinator.router.selectedTab, .todo)
    }

    @MainActor
    func testRootContainerViewHostsAllTabsAndModalsCleanly() throws {
        let container = try YolloaModelContainerFactory.makeContainer(inMemory: true)
        let defaults = YolloaSharedDefaults(suiteName: suiteName)
        let coordinator = YolloaRootCoordinator(sharedDefaults: defaults)
        coordinator.bootstrapIfNeeded(in: container.mainContext)

        #if canImport(UIKit)
        hostAndLayout(YolloaRootContainerView().modelContainer(container))

        for tab in AppTab.allCases {
            coordinator.router.selectedTab = tab
            hostAndLayout(YolloaRootContainerView(coordinator: coordinator).modelContainer(container))
        }

        coordinator.isShowingWidgetGuide = true
        hostAndLayout(YolloaRootContainerView(coordinator: coordinator).modelContainer(container))

        coordinator.isShowingWidgetGuide = false
        coordinator.isShowingLearnHub = true
        hostAndLayout(YolloaRootContainerView(coordinator: coordinator).modelContainer(container))

        coordinator.isShowingLearnHub = false
        coordinator.router.isShowingOnboarding = true
        hostAndLayout(YolloaRootContainerView(coordinator: coordinator).modelContainer(container))
        #endif

        XCTAssertTrue(coordinator.hasBootstrapped)
    }

    @MainActor
    func testRouteDestinationViewHostsAllTenAppRoutes() throws {
        let container = try YolloaModelContainerFactory.makeContainer(inMemory: true)
        let defaults = YolloaSharedDefaults(suiteName: suiteName)
        let coordinator = YolloaRootCoordinator(sharedDefaults: defaults)
        coordinator.bootstrapIfNeeded(in: container.mainContext)

        let task = try XCTUnwrap(
            try container.mainContext.fetch(FetchDescriptor<YolloaTask>()).first
        )
        let routine = try XCTUnwrap(
            try container.mainContext.fetch(FetchDescriptor<RoutineTemplate>()).first
        )
        let lesson = try XCTUnwrap(LearnCatalog.allLessons.first)

        let allRoutes: [AppRoute] = [
            .taskDetail(task.id),
            .taskDetail(UUID()),
            .routineDetail(routine.id),
            .lessonDetail(lesson.id),
            .calendarSettings,
            .appSettings,
            .paywall,
            .desktopCompanion,
            .legalPrivacy,
            .routinesLibrary,
            .accountManagement
        ]

        #if canImport(UIKit)
        for route in allRoutes {
            let hosted = NavigationStack {
                YolloaRouteDestinationView(route: route, coordinator: coordinator)
            }
            .modelContainer(container)
            hostAndLayout(hosted)
        }

        let emptyContainer = try YolloaModelContainerFactory.makeContainer(inMemory: true)
        let emptyAccount = NavigationStack {
            YolloaRouteDestinationView(route: .accountManagement, coordinator: coordinator)
        }
        .modelContainer(emptyContainer)
        hostAndLayout(emptyAccount)
        #endif

        XCTAssertEqual(allRoutes.count, 11)
    }

    @MainActor
    func testSheetDestinationViewHostsAllFiveAppSheets() throws {
        let container = try YolloaModelContainerFactory.makeContainer(inMemory: true)
        let defaults = YolloaSharedDefaults(suiteName: suiteName)
        let coordinator = YolloaRootCoordinator(sharedDefaults: defaults)
        coordinator.bootstrapIfNeeded(in: container.mainContext)

        let task = try XCTUnwrap(
            try container.mainContext.fetch(FetchDescriptor<YolloaTask>()).first
        )
        let trophy = try XCTUnwrap(
            try container.mainContext.fetch(FetchDescriptor<TrophyRecord>()).first
        )

        let allSheets: [AppSheet] = [
            .taskComposer(editingTaskID: nil),
            .taskComposer(editingTaskID: task.id),
            .aiCompanion,
            .moodCheckIn,
            .paywall,
            .trophyDetail(trophy.id),
            .trophyDetail(UUID())
        ]

        #if canImport(UIKit)
        for sheet in allSheets {
            let hosted = YolloaSheetDestinationView(sheet: sheet, coordinator: coordinator)
                .modelContainer(container)
            hostAndLayout(hosted)
        }
        #endif

        XCTAssertEqual(allSheets.count, 7)
    }

    #if canImport(UIKit)
    @MainActor
    private func hostAndLayout<V: View>(_ view: V) {
        let controller = UIHostingController(rootView: view)
        controller.loadViewIfNeeded()
        controller.view.frame = CGRect(x: 0, y: 0, width: 390, height: 844)
        controller.view.layoutIfNeeded()
        XCTAssertNotNil(controller.view)
    }
    #endif
}
