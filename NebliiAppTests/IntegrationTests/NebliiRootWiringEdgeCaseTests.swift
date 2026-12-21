import Foundation
import SwiftData
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif
import XCTest

@testable import NebliiApp

final class NebliiRootWiringEdgeCaseTests: XCTestCase {
    private var suiteName: String = ""

    override func setUp() {
        super.setUp()
        suiteName = "group.com.neblii.wiringedge.\(UUID().uuidString)"
    }

    override func tearDown() {
        if !suiteName.isEmpty {
            UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName)
        }
        suiteName = ""
        super.tearDown()
    }

    func testDeepLinkResolverCaseSensitivityTrailingSlashesAndEmptyHosts() throws {
        let sampleID = UUID()
        let validCases: [(String, NebliiRootDeepLinkAction)] = [
            ("NEBLII://TODAY", .core(.tab(.today))),
            ("Neblii://ToDo", .core(.tab(.todo))),
            ("neblii://fOcUs", .core(.tab(.focus))),
            ("NEBLII://PROGRESS", .core(.tab(.progress))),
            ("Neblii://AI", .core(.aiCompanion)),
            ("NEBLII://SETTINGS", .core(.route(.appSettings))),
            ("NEBLII://CALENDARS", .core(.route(.calendarSettings))),
            ("Neblii://Onboarding", .onboarding),
            ("NEBLII://DESKTOP", .core(.route(.desktopCompanion))),
            ("Neblii://Legal", .core(.route(.legalPrivacy))),
            ("NEBLII://ACCOUNT", .core(.route(.accountManagement))),
            ("NEBLII://TASK/\(sampleID.uuidString)/", .core(.task(sampleID))),
            ("Neblii://Routine/\(sampleID.uuidString)/", .core(.route(.routineDetail(sampleID))))
        ]

        for (rawURL, expected) in validCases {
            let url = try XCTUnwrap(URL(string: rawURL))
            XCTAssertEqual(NebliiRootDeepLinkResolver.resolve(url), expected, "Failed for \(rawURL)")
        }

        let invalidStrings = [
            "neblii:",
            "https://today",
            "ftp://neblii/today",
            "neblii://task",
            "neblii://task/",
            "neblii://task/not-a-uuid",
            "neblii://task/extra/\(sampleID.uuidString)",
            "neblii://lesson/",
            "neblii://paywall",
            "neblii://learn",
            "neblii://lesson/\(sampleID.uuidString)"
        ]
        for rawURL in invalidStrings {
            let url = try XCTUnwrap(URL(string: rawURL))
            XCTAssertNil(NebliiRootDeepLinkResolver.resolve(url), "Expected nil for \(rawURL)")
        }
    }

    @MainActor
    func testHandleIncomingURLModalAndTaskSideEffects() throws {
        let defaults = NebliiSharedDefaults(suiteName: suiteName)
        let coordinator = NebliiRootCoordinator(sharedDefaults: defaults)
        let sampleID = UUID()

        coordinator.router.present(.moodCheckIn)
        XCTAssertTrue(coordinator.handleIncomingURL(try XCTUnwrap(URL(string: "neblii://widgets"))))
        XCTAssertTrue(coordinator.isShowingWidgetGuide)
        XCTAssertNil(coordinator.router.activeSheet)

        coordinator.router.present(.aiCompanion)
        coordinator.isShowingWidgetGuide = true
        XCTAssertTrue(coordinator.handleIncomingURL(try XCTUnwrap(URL(string: "neblii://onboarding"))))
        XCTAssertTrue(coordinator.router.isShowingOnboarding)
        XCTAssertFalse(coordinator.isShowingWidgetGuide)
        XCTAssertNil(coordinator.router.activeSheet)

        coordinator.router.selectedTab = .focus
        coordinator.router.navigationPath = [.appSettings, .legalPrivacy]
        coordinator.router.present(.moodCheckIn)
        coordinator.isShowingWidgetGuide = true

        let taskURL = try XCTUnwrap(URL(string: "neblii://task/\(sampleID.uuidString)"))
        XCTAssertTrue(coordinator.handleIncomingURL(taskURL))
        XCTAssertEqual(coordinator.router.selectedTab, .today)
        XCTAssertEqual(coordinator.router.navigationPath, [.taskDetail(sampleID)])
        XCTAssertNil(coordinator.router.activeSheet)
        XCTAssertFalse(coordinator.isShowingWidgetGuide)
    }

    @MainActor
    func testHandleIncomingURLCoreRoutesTabsAndInvalidNoOp() throws {
        let defaults = NebliiSharedDefaults(suiteName: suiteName)
        let coordinator = NebliiRootCoordinator(sharedDefaults: defaults)

        let coreRouteCases: [(String, AppRoute)] = [
            ("neblii://settings", .appSettings),
            ("neblii://calendars", .calendarSettings)
        ]
        for (rawURL, expectedRoute) in coreRouteCases {
            coordinator.router.present(.aiCompanion)
            coordinator.isShowingWidgetGuide = true
            XCTAssertTrue(coordinator.handleIncomingURL(try XCTUnwrap(URL(string: rawURL))))
            XCTAssertEqual(coordinator.router.navigationPath.last, expectedRoute)
            XCTAssertNil(coordinator.router.activeSheet)
            XCTAssertFalse(coordinator.isShowingWidgetGuide)
        }

        let coreTabCases: [(String, AppTab)] = [
            ("neblii://today", .today),
            ("neblii://focus", .focus),
            ("neblii://progress", .progress)
        ]
        for (rawURL, expectedTab) in coreTabCases {
            coordinator.router.push(.appSettings)
            coordinator.router.present(.moodCheckIn)
            coordinator.isShowingWidgetGuide = true
            XCTAssertTrue(coordinator.handleIncomingURL(try XCTUnwrap(URL(string: rawURL))))
            XCTAssertEqual(coordinator.router.selectedTab, expectedTab)
            XCTAssertTrue(coordinator.router.navigationPath.isEmpty)
            XCTAssertNil(coordinator.router.activeSheet)
            XCTAssertFalse(coordinator.isShowingWidgetGuide)
        }

        coordinator.router.selectedTab = .progress
        coordinator.router.navigationPath = [.legalPrivacy]
        coordinator.router.present(.aiCompanion)
        coordinator.isShowingWidgetGuide = true
        coordinator.router.isShowingOnboarding = true

        XCTAssertFalse(coordinator.handleIncomingURL(try XCTUnwrap(URL(string: "https://neblii.app/today"))))
        XCTAssertEqual(coordinator.router.selectedTab, .progress)
        XCTAssertEqual(coordinator.router.navigationPath, [.legalPrivacy])
        XCTAssertEqual(coordinator.router.activeSheet, .aiCompanion)
        XCTAssertTrue(coordinator.isShowingWidgetGuide)
        XCTAssertTrue(coordinator.router.isShowingOnboarding)
    }

    @MainActor
    func testRouteSheetAndContainerHostingEdgeCases() throws {
        let container = try NebliiModelContainerFactory.makeContainer(inMemory: true)
        let darkProfile = UserProfile(
            preferredAppearanceRaw: "dark"
        )
        container.mainContext.insert(darkProfile)
        try container.mainContext.save()

        let coordinator = NebliiRootCoordinator(sharedDefaults: NebliiSharedDefaults(suiteName: suiteName))
        coordinator.bootstrapIfNeeded(in: container.mainContext)

        #if canImport(UIKit)
        hostAndLayout(NebliiRootContainerView(coordinator: coordinator).modelContainer(container))

        let fallbackRoutes: [AppRoute] = [
            .routineDetail(UUID())
        ]
        for route in fallbackRoutes {
            let hosted = NavigationStack {
                NebliiRouteDestinationView(route: route, coordinator: coordinator)
            }
            .modelContainer(container)
            hostAndLayout(hosted)
        }

        let edgeSheets: [AppSheet] = [
            .taskComposer(editingTaskID: UUID())
        ]
        for sheet in edgeSheets {
            hostAndLayout(
                NebliiSheetDestinationView(sheet: sheet, coordinator: coordinator)
                    .modelContainer(container)
            )
        }
        #endif

        XCTAssertEqual(coordinator.preferredColorScheme(for: darkProfile), .dark)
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
