import Foundation
import SwiftData
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif
import XCTest

@testable import YolloaApp

final class YolloaRootWiringEdgeCaseTests: XCTestCase {
    private var suiteName: String = ""

    override func setUp() {
        super.setUp()
        suiteName = "group.com.yolloa.wiringedge.\(UUID().uuidString)"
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
        let validCases: [(String, YolloaRootDeepLinkAction)] = [
            ("YOLLOA://TODAY", .core(.tab(.today))),
            ("Yolloa://ToDo", .core(.tab(.todo))),
            ("yOlLoA://fOcUs", .core(.tab(.focus))),
            ("YOLLOA://PROGRESS", .core(.tab(.progress))),
            ("Yolloa://AI", .core(.aiCompanion)),
            ("YOLLOA://SETTINGS", .core(.route(.appSettings))),
            ("YOLLOA://CALENDARS", .core(.route(.calendarSettings))),
            ("Yolloa://Onboarding", .onboarding),
            ("YOLLOA://DESKTOP", .core(.route(.desktopCompanion))),
            ("Yolloa://Legal", .core(.route(.legalPrivacy))),
            ("YOLLOA://ACCOUNT", .core(.route(.accountManagement))),
            ("YOLLOA://TASK/\(sampleID.uuidString)/", .core(.task(sampleID))),
            ("Yolloa://Routine/\(sampleID.uuidString)/", .core(.route(.routineDetail(sampleID))))
        ]

        for (rawURL, expected) in validCases {
            let url = try XCTUnwrap(URL(string: rawURL))
            XCTAssertEqual(YolloaRootDeepLinkResolver.resolve(url), expected, "Failed for \(rawURL)")
        }

        let invalidStrings = [
            "yolloa:",
            "https://today",
            "ftp://yolloa/today",
            "yolloa://task",
            "yolloa://task/",
            "yolloa://task/not-a-uuid",
            "yolloa://task/extra/\(sampleID.uuidString)",
            "yolloa://lesson/",
            "yolloa://paywall",
            "yolloa://learn",
            "yolloa://lesson/\(sampleID.uuidString)"
        ]
        for rawURL in invalidStrings {
            let url = try XCTUnwrap(URL(string: rawURL))
            XCTAssertNil(YolloaRootDeepLinkResolver.resolve(url), "Expected nil for \(rawURL)")
        }
    }

    @MainActor
    func testHandleIncomingURLModalAndTaskSideEffects() throws {
        let defaults = YolloaSharedDefaults(suiteName: suiteName)
        let coordinator = YolloaRootCoordinator(sharedDefaults: defaults)
        let sampleID = UUID()

        coordinator.router.present(.moodCheckIn)
        XCTAssertTrue(coordinator.handleIncomingURL(try XCTUnwrap(URL(string: "yolloa://widgets"))))
        XCTAssertTrue(coordinator.isShowingWidgetGuide)
        XCTAssertNil(coordinator.router.activeSheet)

        coordinator.router.present(.aiCompanion)
        coordinator.isShowingWidgetGuide = true
        XCTAssertTrue(coordinator.handleIncomingURL(try XCTUnwrap(URL(string: "yolloa://onboarding"))))
        XCTAssertTrue(coordinator.router.isShowingOnboarding)
        XCTAssertFalse(coordinator.isShowingWidgetGuide)
        XCTAssertNil(coordinator.router.activeSheet)

        coordinator.router.selectedTab = .focus
        coordinator.router.navigationPath = [.appSettings, .legalPrivacy]
        coordinator.router.present(.moodCheckIn)
        coordinator.isShowingWidgetGuide = true

        let taskURL = try XCTUnwrap(URL(string: "yolloa://task/\(sampleID.uuidString)"))
        XCTAssertTrue(coordinator.handleIncomingURL(taskURL))
        XCTAssertEqual(coordinator.router.selectedTab, .today)
        XCTAssertEqual(coordinator.router.navigationPath, [.taskDetail(sampleID)])
        XCTAssertNil(coordinator.router.activeSheet)
        XCTAssertFalse(coordinator.isShowingWidgetGuide)
    }

    @MainActor
    func testHandleIncomingURLCoreRoutesTabsAndInvalidNoOp() throws {
        let defaults = YolloaSharedDefaults(suiteName: suiteName)
        let coordinator = YolloaRootCoordinator(sharedDefaults: defaults)

        let coreRouteCases: [(String, AppRoute)] = [
            ("yolloa://settings", .appSettings),
            ("yolloa://calendars", .calendarSettings)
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
            ("yolloa://today", .today),
            ("yolloa://focus", .focus),
            ("yolloa://progress", .progress)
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

        XCTAssertFalse(coordinator.handleIncomingURL(try XCTUnwrap(URL(string: "https://yolloa.app/today"))))
        XCTAssertEqual(coordinator.router.selectedTab, .progress)
        XCTAssertEqual(coordinator.router.navigationPath, [.legalPrivacy])
        XCTAssertEqual(coordinator.router.activeSheet, .aiCompanion)
        XCTAssertTrue(coordinator.isShowingWidgetGuide)
        XCTAssertTrue(coordinator.router.isShowingOnboarding)
    }

    @MainActor
    func testRouteSheetAndContainerHostingEdgeCases() throws {
        let container = try YolloaModelContainerFactory.makeContainer(inMemory: true)
        let darkProfile = UserProfile(
            preferredAppearanceRaw: "dark"
        )
        container.mainContext.insert(darkProfile)
        try container.mainContext.save()

        let coordinator = YolloaRootCoordinator(sharedDefaults: YolloaSharedDefaults(suiteName: suiteName))
        coordinator.bootstrapIfNeeded(in: container.mainContext)

        #if canImport(UIKit)
        hostAndLayout(YolloaRootContainerView(coordinator: coordinator).modelContainer(container))

        let fallbackRoutes: [AppRoute] = [
            .routineDetail(UUID())
        ]
        for route in fallbackRoutes {
            let hosted = NavigationStack {
                YolloaRouteDestinationView(route: route, coordinator: coordinator)
            }
            .modelContainer(container)
            hostAndLayout(hosted)
        }

        let edgeSheets: [AppSheet] = [
            .taskComposer(editingTaskID: UUID())
        ]
        for sheet in edgeSheets {
            hostAndLayout(
                YolloaSheetDestinationView(sheet: sheet, coordinator: coordinator)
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
