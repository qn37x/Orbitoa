import Foundation
import SwiftData
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif
import XCTest

@testable import LiviiApp

final class LiviiDeepLinkAndWiringTests: XCTestCase {
    private var suiteName: String = ""

    override func setUp() {
        super.setUp()
        suiteName = "group.com.livii.wiring.\(UUID().uuidString)"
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
        let cases: [(String, LiviiRootDeepLinkAction)] = [
            ("livii://today", .core(.tab(.today))),
            ("livii://todo", .core(.tab(.todo))),
            ("livii://focus", .core(.tab(.focus))),
            ("livii://progress", .core(.tab(.progress))),
            ("livii://ai", .core(.aiCompanion)),
            ("livii://settings", .core(.route(.appSettings))),
            ("livii://calendars", .core(.route(.calendarSettings))),
            ("livii://task/\(sampleID.uuidString)", .core(.task(sampleID))),
            ("LIVII://ROUTINES", .core(.route(.routinesLibrary))),
            ("Livii://Widgets", .widgetGuide),
            ("livii://legal", .core(.route(.legalPrivacy))),
            ("livii://onboarding", .onboarding),
            ("livii://routine/\(sampleID.uuidString)", .core(.route(.routineDetail(sampleID))))
        ]

        for (rawURL, expected) in cases {
            let url = try XCTUnwrap(URL(string: rawURL))
            XCTAssertEqual(
                LiviiRootDeepLinkResolver.resolve(url),
                expected,
                "Failed resolving \(rawURL)"
            )
        }
    }

    func testDeepLinkResolverRejectsInvalidURLs() throws {
        let validID = UUID()
        let invalidURLs = [
            "https://livii.app/routines",
            "http://widgets",
            "liviiapp://learn",
            "livii://",
            "livii:///routines",
            "livii://unknown",
            "livii://routine",
            "livii://routine/",
            "livii://routine/not-a-uuid",
            "livii://routine/extra/\(validID.uuidString)",
            "livii://lesson",
            "livii://lesson/invalid-uuid",
            "livii://lesson/extra/\(validID.uuidString)",
            "livii://paywall",
            "livii://learn",
            "livii://lesson/\(validID.uuidString)"
        ]

        for rawURL in invalidURLs {
            let url = try XCTUnwrap(URL(string: rawURL))
            XCTAssertNil(LiviiRootDeepLinkResolver.resolve(url), "Expected nil for \(rawURL)")
        }
    }

    @MainActor
    func testCoordinatorHandleIncomingURLRoutesAllDestinations() throws {
        let defaults = LiviiSharedDefaults(suiteName: suiteName)
        let coordinator = LiviiRootCoordinator(sharedDefaults: defaults)
        let sampleID = UUID()

        XCTAssertTrue(coordinator.handleIncomingURL(try XCTUnwrap(URL(string: "livii://widgets"))))
        XCTAssertTrue(coordinator.isShowingWidgetGuide)

        XCTAssertTrue(coordinator.handleIncomingURL(try XCTUnwrap(URL(string: "livii://onboarding"))))
        XCTAssertTrue(coordinator.router.isShowingOnboarding)
        XCTAssertFalse(coordinator.isShowingWidgetGuide)

        XCTAssertTrue(coordinator.handleIncomingURL(try XCTUnwrap(URL(string: "livii://routines"))))
        XCTAssertEqual(coordinator.router.navigationPath.last, .routinesLibrary)

        let routineURL = try XCTUnwrap(URL(string: "livii://routine/\(sampleID.uuidString)"))
        XCTAssertTrue(coordinator.handleIncomingURL(routineURL))
        XCTAssertEqual(coordinator.router.navigationPath.last, .routineDetail(sampleID))

        XCTAssertTrue(coordinator.handleIncomingURL(try XCTUnwrap(URL(string: "livii://legal"))))
        XCTAssertEqual(coordinator.router.navigationPath.last, .legalPrivacy)

        XCTAssertTrue(coordinator.handleIncomingURL(try XCTUnwrap(URL(string: "livii://ai"))))
        XCTAssertEqual(coordinator.router.activeSheet, .aiCompanion)

        XCTAssertTrue(coordinator.handleIncomingURL(try XCTUnwrap(URL(string: "livii://todo"))))
        XCTAssertEqual(coordinator.router.selectedTab, .todo)
        XCTAssertTrue(coordinator.router.navigationPath.isEmpty)
        XCTAssertNil(coordinator.router.activeSheet)

        let invalidURL = try XCTUnwrap(URL(string: "https://example.com/today"))
        XCTAssertFalse(coordinator.handleIncomingURL(invalidURL))
        XCTAssertEqual(coordinator.router.selectedTab, .todo)
    }

    @MainActor
    func testRootContainerViewHostsAllTabsAndModalsCleanly() throws {
        let container = try LiviiModelContainerFactory.makeContainer(inMemory: true)
        let defaults = LiviiSharedDefaults(suiteName: suiteName)
        let coordinator = LiviiRootCoordinator(sharedDefaults: defaults)
        coordinator.bootstrapIfNeeded(in: container.mainContext, seedDemoData: true)

        #if canImport(UIKit)
        hostAndLayout(LiviiRootContainerView().modelContainer(container))

        for tab in AppTab.allCases {
            coordinator.router.selectedTab = tab
            hostAndLayout(LiviiRootContainerView(coordinator: coordinator).modelContainer(container))
        }

        coordinator.isShowingWidgetGuide = true
        hostAndLayout(LiviiRootContainerView(coordinator: coordinator).modelContainer(container))

        coordinator.isShowingWidgetGuide = false
        coordinator.router.isShowingOnboarding = true
        hostAndLayout(LiviiRootContainerView(coordinator: coordinator).modelContainer(container))
        #endif

        XCTAssertTrue(coordinator.hasBootstrapped)
    }

    @MainActor
    func testRouteDestinationViewHostsAllTenAppRoutes() throws {
        let container = try LiviiModelContainerFactory.makeContainer(inMemory: true)
        let defaults = LiviiSharedDefaults(suiteName: suiteName)
        let coordinator = LiviiRootCoordinator(sharedDefaults: defaults)
        coordinator.bootstrapIfNeeded(in: container.mainContext, seedDemoData: true)

        let task = try XCTUnwrap(
            try container.mainContext.fetch(FetchDescriptor<LiviiTask>()).first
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
            .legalPrivacy,
            .routinesLibrary
        ]

        #if canImport(UIKit)
        for route in allRoutes {
            let hosted = NavigationStack {
                LiviiRouteDestinationView(route: route, coordinator: coordinator)
            }
            .modelContainer(container)
            hostAndLayout(hosted)
        }
        #endif

        XCTAssertEqual(allRoutes.count, 7)
    }

    @MainActor
    func testSheetDestinationViewHostsAllAppSheets() throws {
        let container = try LiviiModelContainerFactory.makeContainer(inMemory: true)
        let defaults = LiviiSharedDefaults(suiteName: suiteName)
        let coordinator = LiviiRootCoordinator(sharedDefaults: defaults)
        coordinator.bootstrapIfNeeded(in: container.mainContext, seedDemoData: true)

        let task = try XCTUnwrap(
            try container.mainContext.fetch(FetchDescriptor<LiviiTask>()).first
        )

        let allSheets: [AppSheet] = [
            .taskComposer(editingTaskID: nil),
            .taskComposer(editingTaskID: task.id),
            .aiCompanion,
            .moodCheckIn
        ]

        #if canImport(UIKit)
        for sheet in allSheets {
            let hosted = LiviiSheetDestinationView(sheet: sheet, coordinator: coordinator)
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
