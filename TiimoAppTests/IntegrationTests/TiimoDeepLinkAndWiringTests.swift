import Foundation
import SwiftData
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif
import XCTest

@testable import TiimoApp

final class TiimoDeepLinkAndWiringTests: XCTestCase {
    private var suiteName: String = ""

    override func setUp() {
        super.setUp()
        suiteName = "group.com.tiimoclone.wiring.\(UUID().uuidString)"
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
        let cases: [(String, TiimoRootDeepLinkAction)] = [
            ("tiimo://today", .core(.tab(.today))),
            ("tiimo://todo", .core(.tab(.todo))),
            ("tiimo://focus", .core(.tab(.focus))),
            ("tiimo://progress", .core(.tab(.progress))),
            ("tiimo://ai", .core(.aiCompanion)),
            ("tiimo://settings", .core(.route(.appSettings))),
            ("tiimo://paywall", .core(.route(.paywall))),
            ("tiimo://calendars", .core(.route(.calendarSettings))),
            ("tiimo://task/\(sampleID.uuidString)", .core(.task(sampleID))),
            ("TIIMO://ROUTINES", .core(.route(.routinesLibrary))),
            ("Tiimo://Widgets", .widgetGuide),
            ("tiimo://desktop", .core(.route(.desktopCompanion))),
            ("tiimo://legal", .core(.route(.legalPrivacy))),
            ("tiimo://account", .core(.route(.accountManagement))),
            ("tiimo://learn", .learnHub),
            ("tiimo://onboarding", .onboarding),
            ("tiimo://routine/\(sampleID.uuidString)", .core(.route(.routineDetail(sampleID)))),
            ("tiimo://lesson/\(sampleID.uuidString)", .core(.route(.lessonDetail(sampleID))))
        ]

        for (rawURL, expected) in cases {
            let url = try XCTUnwrap(URL(string: rawURL))
            XCTAssertEqual(
                TiimoRootDeepLinkResolver.resolve(url),
                expected,
                "Failed resolving \(rawURL)"
            )
        }
    }

    func testDeepLinkResolverRejectsInvalidURLs() throws {
        let validID = UUID()
        let invalidURLs = [
            "https://tiimo.app/routines",
            "http://widgets",
            "tiimoapp://learn",
            "tiimo://",
            "tiimo:///routines",
            "tiimo://unknown",
            "tiimo://routine",
            "tiimo://routine/",
            "tiimo://routine/not-a-uuid",
            "tiimo://routine/extra/\(validID.uuidString)",
            "tiimo://lesson",
            "tiimo://lesson/invalid-uuid",
            "tiimo://lesson/extra/\(validID.uuidString)"
        ]

        for rawURL in invalidURLs {
            let url = try XCTUnwrap(URL(string: rawURL))
            XCTAssertNil(TiimoRootDeepLinkResolver.resolve(url), "Expected nil for \(rawURL)")
        }
    }

    @MainActor
    func testCoordinatorHandleIncomingURLRoutesAllDestinations() throws {
        let defaults = TiimoSharedDefaults(suiteName: suiteName)
        let coordinator = TiimoRootCoordinator(sharedDefaults: defaults)
        let sampleID = UUID()

        XCTAssertTrue(coordinator.handleIncomingURL(try XCTUnwrap(URL(string: "tiimo://widgets"))))
        XCTAssertTrue(coordinator.isShowingWidgetGuide)
        XCTAssertFalse(coordinator.isShowingLearnHub)

        XCTAssertTrue(coordinator.handleIncomingURL(try XCTUnwrap(URL(string: "tiimo://learn"))))
        XCTAssertTrue(coordinator.isShowingLearnHub)
        XCTAssertFalse(coordinator.isShowingWidgetGuide)

        XCTAssertTrue(coordinator.handleIncomingURL(try XCTUnwrap(URL(string: "tiimo://onboarding"))))
        XCTAssertTrue(coordinator.router.isShowingOnboarding)
        XCTAssertFalse(coordinator.isShowingLearnHub)

        XCTAssertTrue(coordinator.handleIncomingURL(try XCTUnwrap(URL(string: "tiimo://routines"))))
        XCTAssertEqual(coordinator.router.navigationPath.last, .routinesLibrary)

        let routineURL = try XCTUnwrap(URL(string: "tiimo://routine/\(sampleID.uuidString)"))
        XCTAssertTrue(coordinator.handleIncomingURL(routineURL))
        XCTAssertEqual(coordinator.router.navigationPath.last, .routineDetail(sampleID))

        let lessonURL = try XCTUnwrap(URL(string: "tiimo://lesson/\(sampleID.uuidString)"))
        XCTAssertTrue(coordinator.handleIncomingURL(lessonURL))
        XCTAssertEqual(coordinator.router.navigationPath.last, .lessonDetail(sampleID))

        XCTAssertTrue(coordinator.handleIncomingURL(try XCTUnwrap(URL(string: "tiimo://desktop"))))
        XCTAssertEqual(coordinator.router.navigationPath.last, .desktopCompanion)

        XCTAssertTrue(coordinator.handleIncomingURL(try XCTUnwrap(URL(string: "tiimo://legal"))))
        XCTAssertEqual(coordinator.router.navigationPath.last, .legalPrivacy)

        XCTAssertTrue(coordinator.handleIncomingURL(try XCTUnwrap(URL(string: "tiimo://account"))))
        XCTAssertEqual(coordinator.router.navigationPath.last, .accountManagement)

        XCTAssertTrue(coordinator.handleIncomingURL(try XCTUnwrap(URL(string: "tiimo://ai"))))
        XCTAssertEqual(coordinator.router.activeSheet, .aiCompanion)

        XCTAssertTrue(coordinator.handleIncomingURL(try XCTUnwrap(URL(string: "tiimo://todo"))))
        XCTAssertEqual(coordinator.router.selectedTab, .todo)
        XCTAssertTrue(coordinator.router.navigationPath.isEmpty)
        XCTAssertNil(coordinator.router.activeSheet)

        let invalidURL = try XCTUnwrap(URL(string: "https://example.com/today"))
        XCTAssertFalse(coordinator.handleIncomingURL(invalidURL))
        XCTAssertEqual(coordinator.router.selectedTab, .todo)
    }

    @MainActor
    func testRootContainerViewHostsAllTabsAndModalsCleanly() throws {
        let container = try TiimoModelContainerFactory.makeContainer(inMemory: true)
        let defaults = TiimoSharedDefaults(suiteName: suiteName)
        let coordinator = TiimoRootCoordinator(sharedDefaults: defaults)
        coordinator.bootstrapIfNeeded(in: container.mainContext)

        #if canImport(UIKit)
        hostAndLayout(TiimoRootContainerView().modelContainer(container))

        for tab in AppTab.allCases {
            coordinator.router.selectedTab = tab
            hostAndLayout(TiimoRootContainerView(coordinator: coordinator).modelContainer(container))
        }

        coordinator.isShowingWidgetGuide = true
        hostAndLayout(TiimoRootContainerView(coordinator: coordinator).modelContainer(container))

        coordinator.isShowingWidgetGuide = false
        coordinator.isShowingLearnHub = true
        hostAndLayout(TiimoRootContainerView(coordinator: coordinator).modelContainer(container))

        coordinator.isShowingLearnHub = false
        coordinator.router.isShowingOnboarding = true
        hostAndLayout(TiimoRootContainerView(coordinator: coordinator).modelContainer(container))
        #endif

        XCTAssertTrue(coordinator.hasBootstrapped)
    }

    @MainActor
    func testRouteDestinationViewHostsAllTenAppRoutes() throws {
        let container = try TiimoModelContainerFactory.makeContainer(inMemory: true)
        let defaults = TiimoSharedDefaults(suiteName: suiteName)
        let coordinator = TiimoRootCoordinator(sharedDefaults: defaults)
        coordinator.bootstrapIfNeeded(in: container.mainContext)

        let task = try XCTUnwrap(
            try container.mainContext.fetch(FetchDescriptor<TiimoTask>()).first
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
                TiimoRouteDestinationView(route: route, coordinator: coordinator)
            }
            .modelContainer(container)
            hostAndLayout(hosted)
        }

        let emptyContainer = try TiimoModelContainerFactory.makeContainer(inMemory: true)
        let emptyAccount = NavigationStack {
            TiimoRouteDestinationView(route: .accountManagement, coordinator: coordinator)
        }
        .modelContainer(emptyContainer)
        hostAndLayout(emptyAccount)
        #endif

        XCTAssertEqual(allRoutes.count, 11)
    }

    @MainActor
    func testSheetDestinationViewHostsAllFiveAppSheets() throws {
        let container = try TiimoModelContainerFactory.makeContainer(inMemory: true)
        let defaults = TiimoSharedDefaults(suiteName: suiteName)
        let coordinator = TiimoRootCoordinator(sharedDefaults: defaults)
        coordinator.bootstrapIfNeeded(in: container.mainContext)

        let task = try XCTUnwrap(
            try container.mainContext.fetch(FetchDescriptor<TiimoTask>()).first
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
            let hosted = TiimoSheetDestinationView(sheet: sheet, coordinator: coordinator)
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
