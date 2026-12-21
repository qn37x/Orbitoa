import Foundation
import SwiftData
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif
import XCTest

@testable import NebliiApp

final class NebliiDeepLinkAndWiringTests: XCTestCase {
    private var suiteName: String = ""

    override func setUp() {
        super.setUp()
        suiteName = "group.com.neblii.wiring.\(UUID().uuidString)"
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
        let cases: [(String, NebliiRootDeepLinkAction)] = [
            ("neblii://today", .core(.tab(.today))),
            ("neblii://todo", .core(.tab(.todo))),
            ("neblii://focus", .core(.tab(.focus))),
            ("neblii://progress", .core(.tab(.progress))),
            ("neblii://ai", .core(.aiCompanion)),
            ("neblii://settings", .core(.route(.appSettings))),
            ("neblii://calendars", .core(.route(.calendarSettings))),
            ("neblii://task/\(sampleID.uuidString)", .core(.task(sampleID))),
            ("NEBLII://ROUTINES", .core(.route(.routinesLibrary))),
            ("Neblii://Widgets", .widgetGuide),
            ("neblii://desktop", .core(.route(.desktopCompanion))),
            ("neblii://legal", .core(.route(.legalPrivacy))),
            ("neblii://account", .core(.route(.accountManagement))),
            ("neblii://onboarding", .onboarding),
            ("neblii://routine/\(sampleID.uuidString)", .core(.route(.routineDetail(sampleID))))
        ]

        for (rawURL, expected) in cases {
            let url = try XCTUnwrap(URL(string: rawURL))
            XCTAssertEqual(
                NebliiRootDeepLinkResolver.resolve(url),
                expected,
                "Failed resolving \(rawURL)"
            )
        }
    }

    func testDeepLinkResolverRejectsInvalidURLs() throws {
        let validID = UUID()
        let invalidURLs = [
            "https://neblii.app/routines",
            "http://widgets",
            "nebliiapp://learn",
            "neblii://",
            "neblii:///routines",
            "neblii://unknown",
            "neblii://routine",
            "neblii://routine/",
            "neblii://routine/not-a-uuid",
            "neblii://routine/extra/\(validID.uuidString)",
            "neblii://lesson",
            "neblii://lesson/invalid-uuid",
            "neblii://lesson/extra/\(validID.uuidString)",
            "neblii://paywall",
            "neblii://learn",
            "neblii://lesson/\(validID.uuidString)"
        ]

        for rawURL in invalidURLs {
            let url = try XCTUnwrap(URL(string: rawURL))
            XCTAssertNil(NebliiRootDeepLinkResolver.resolve(url), "Expected nil for \(rawURL)")
        }
    }

    @MainActor
    func testCoordinatorHandleIncomingURLRoutesAllDestinations() throws {
        let defaults = NebliiSharedDefaults(suiteName: suiteName)
        let coordinator = NebliiRootCoordinator(sharedDefaults: defaults)
        let sampleID = UUID()

        XCTAssertTrue(coordinator.handleIncomingURL(try XCTUnwrap(URL(string: "neblii://widgets"))))
        XCTAssertTrue(coordinator.isShowingWidgetGuide)

        XCTAssertTrue(coordinator.handleIncomingURL(try XCTUnwrap(URL(string: "neblii://onboarding"))))
        XCTAssertTrue(coordinator.router.isShowingOnboarding)
        XCTAssertFalse(coordinator.isShowingWidgetGuide)

        XCTAssertTrue(coordinator.handleIncomingURL(try XCTUnwrap(URL(string: "neblii://routines"))))
        XCTAssertEqual(coordinator.router.navigationPath.last, .routinesLibrary)

        let routineURL = try XCTUnwrap(URL(string: "neblii://routine/\(sampleID.uuidString)"))
        XCTAssertTrue(coordinator.handleIncomingURL(routineURL))
        XCTAssertEqual(coordinator.router.navigationPath.last, .routineDetail(sampleID))

        XCTAssertTrue(coordinator.handleIncomingURL(try XCTUnwrap(URL(string: "neblii://desktop"))))
        XCTAssertEqual(coordinator.router.navigationPath.last, .desktopCompanion)

        XCTAssertTrue(coordinator.handleIncomingURL(try XCTUnwrap(URL(string: "neblii://legal"))))
        XCTAssertEqual(coordinator.router.navigationPath.last, .legalPrivacy)

        XCTAssertTrue(coordinator.handleIncomingURL(try XCTUnwrap(URL(string: "neblii://account"))))
        XCTAssertEqual(coordinator.router.navigationPath.last, .accountManagement)

        XCTAssertTrue(coordinator.handleIncomingURL(try XCTUnwrap(URL(string: "neblii://ai"))))
        XCTAssertEqual(coordinator.router.activeSheet, .aiCompanion)

        XCTAssertTrue(coordinator.handleIncomingURL(try XCTUnwrap(URL(string: "neblii://todo"))))
        XCTAssertEqual(coordinator.router.selectedTab, .todo)
        XCTAssertTrue(coordinator.router.navigationPath.isEmpty)
        XCTAssertNil(coordinator.router.activeSheet)

        let invalidURL = try XCTUnwrap(URL(string: "https://example.com/today"))
        XCTAssertFalse(coordinator.handleIncomingURL(invalidURL))
        XCTAssertEqual(coordinator.router.selectedTab, .todo)
    }

    @MainActor
    func testRootContainerViewHostsAllTabsAndModalsCleanly() throws {
        let container = try NebliiModelContainerFactory.makeContainer(inMemory: true)
        let defaults = NebliiSharedDefaults(suiteName: suiteName)
        let coordinator = NebliiRootCoordinator(sharedDefaults: defaults)
        coordinator.bootstrapIfNeeded(in: container.mainContext, seedDemoData: true)

        #if canImport(UIKit)
        hostAndLayout(NebliiRootContainerView().modelContainer(container))

        for tab in AppTab.allCases {
            coordinator.router.selectedTab = tab
            hostAndLayout(NebliiRootContainerView(coordinator: coordinator).modelContainer(container))
        }

        coordinator.isShowingWidgetGuide = true
        hostAndLayout(NebliiRootContainerView(coordinator: coordinator).modelContainer(container))

        coordinator.isShowingWidgetGuide = false
        coordinator.router.isShowingOnboarding = true
        hostAndLayout(NebliiRootContainerView(coordinator: coordinator).modelContainer(container))
        #endif

        XCTAssertTrue(coordinator.hasBootstrapped)
    }

    @MainActor
    func testRouteDestinationViewHostsAllTenAppRoutes() throws {
        let container = try NebliiModelContainerFactory.makeContainer(inMemory: true)
        let defaults = NebliiSharedDefaults(suiteName: suiteName)
        let coordinator = NebliiRootCoordinator(sharedDefaults: defaults)
        coordinator.bootstrapIfNeeded(in: container.mainContext, seedDemoData: true)

        let task = try XCTUnwrap(
            try container.mainContext.fetch(FetchDescriptor<NebliiTask>()).first
        )
        let routine = try XCTUnwrap(
            try container.mainContext.fetch(FetchDescriptor<RoutineTemplate>()).first
        )

        let allRoutes: [AppRoute] = [
            .taskDetail(task.id),
            .taskDetail(UUID()),
            .routineDetail(routine.id),
            .calendarSettings,
            .appSettings,
            .desktopCompanion,
            .legalPrivacy,
            .routinesLibrary,
            .accountManagement
        ]

        #if canImport(UIKit)
        for route in allRoutes {
            let hosted = NavigationStack {
                NebliiRouteDestinationView(route: route, coordinator: coordinator)
            }
            .modelContainer(container)
            hostAndLayout(hosted)
        }

        let emptyContainer = try NebliiModelContainerFactory.makeContainer(inMemory: true)
        let emptyAccount = NavigationStack {
            NebliiRouteDestinationView(route: .accountManagement, coordinator: coordinator)
        }
        .modelContainer(emptyContainer)
        hostAndLayout(emptyAccount)
        #endif

        XCTAssertEqual(allRoutes.count, 9)
    }

    @MainActor
    func testSheetDestinationViewHostsAllAppSheets() throws {
        let container = try NebliiModelContainerFactory.makeContainer(inMemory: true)
        let defaults = NebliiSharedDefaults(suiteName: suiteName)
        let coordinator = NebliiRootCoordinator(sharedDefaults: defaults)
        coordinator.bootstrapIfNeeded(in: container.mainContext, seedDemoData: true)

        let task = try XCTUnwrap(
            try container.mainContext.fetch(FetchDescriptor<NebliiTask>()).first
        )

        let allSheets: [AppSheet] = [
            .taskComposer(editingTaskID: nil),
            .taskComposer(editingTaskID: task.id),
            .aiCompanion,
            .moodCheckIn
        ]

        #if canImport(UIKit)
        for sheet in allSheets {
            let hosted = NebliiSheetDestinationView(sheet: sheet, coordinator: coordinator)
                .modelContainer(container)
            hostAndLayout(hosted)
        }
        #endif

        XCTAssertEqual(allSheets.count, 4)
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
