import Foundation
import SwiftData
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif
import XCTest

@testable import OrbitoaApp

final class OrbitoaRootWiringEdgeCaseTests: XCTestCase {
    private var suiteName: String = ""

    override func setUp() {
        super.setUp()
        suiteName = "group.com.orbitoa.wiringedge.\(UUID().uuidString)"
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
        let validCases: [(String, OrbitoaRootDeepLinkAction)] = [
            ("ORBITOA://TODAY", .core(.tab(.today))),
            ("Orbitoa://ToDo", .core(.tab(.todo))),
            ("orbitoa://fOcUs", .core(.tab(.focus))),
            ("ORBITOA://PROGRESS", .core(.tab(.progress))),
            ("Orbitoa://AI", .core(.aiCompanion)),
            ("ORBITOA://SETTINGS", .core(.route(.appSettings))),
            ("ORBITOA://CALENDARS", .core(.route(.calendarSettings))),
            ("Orbitoa://Onboarding", .onboarding),
            ("ORBITOA://DESKTOP", .core(.route(.desktopCompanion))),
            ("Orbitoa://Legal", .core(.route(.legalPrivacy))),
            ("ORBITOA://ACCOUNT", .core(.route(.accountManagement))),
            ("ORBITOA://TASK/\(sampleID.uuidString)/", .core(.task(sampleID))),
            ("Orbitoa://Routine/\(sampleID.uuidString)/", .core(.route(.routineDetail(sampleID))))
        ]

        for (rawURL, expected) in validCases {
            let url = try XCTUnwrap(URL(string: rawURL))
            XCTAssertEqual(OrbitoaRootDeepLinkResolver.resolve(url), expected, "Failed for \(rawURL)")
        }

        let invalidStrings = [
            "orbitoa:",
            "https://today",
            "ftp://orbitoa/today",
            "orbitoa://task",
            "orbitoa://task/",
            "orbitoa://task/not-a-uuid",
            "orbitoa://task/extra/\(sampleID.uuidString)",
            "orbitoa://lesson/",
            "orbitoa://paywall",
            "orbitoa://learn",
            "orbitoa://lesson/\(sampleID.uuidString)"
        ]
        for rawURL in invalidStrings {
            let url = try XCTUnwrap(URL(string: rawURL))
            XCTAssertNil(OrbitoaRootDeepLinkResolver.resolve(url), "Expected nil for \(rawURL)")
        }
    }

    @MainActor
    func testHandleIncomingURLModalAndTaskSideEffects() throws {
        let defaults = OrbitoaSharedDefaults(suiteName: suiteName)
        let coordinator = OrbitoaRootCoordinator(sharedDefaults: defaults)
        let sampleID = UUID()

        coordinator.router.present(.moodCheckIn)
        XCTAssertTrue(coordinator.handleIncomingURL(try XCTUnwrap(URL(string: "orbitoa://widgets"))))
        XCTAssertTrue(coordinator.isShowingWidgetGuide)
        XCTAssertNil(coordinator.router.activeSheet)

        coordinator.router.present(.aiCompanion)
        coordinator.isShowingWidgetGuide = true
        XCTAssertTrue(coordinator.handleIncomingURL(try XCTUnwrap(URL(string: "orbitoa://onboarding"))))
        XCTAssertTrue(coordinator.router.isShowingOnboarding)
        XCTAssertFalse(coordinator.isShowingWidgetGuide)
        XCTAssertNil(coordinator.router.activeSheet)

        coordinator.router.selectedTab = .focus
        coordinator.router.navigationPath = [.appSettings, .legalPrivacy]
        coordinator.router.present(.moodCheckIn)
        coordinator.isShowingWidgetGuide = true

        let taskURL = try XCTUnwrap(URL(string: "orbitoa://task/\(sampleID.uuidString)"))
        XCTAssertTrue(coordinator.handleIncomingURL(taskURL))
        XCTAssertEqual(coordinator.router.selectedTab, .today)
        XCTAssertEqual(coordinator.router.navigationPath, [.taskDetail(sampleID)])
        XCTAssertNil(coordinator.router.activeSheet)
        XCTAssertFalse(coordinator.isShowingWidgetGuide)
    }

    @MainActor
    func testHandleIncomingURLCoreRoutesTabsAndInvalidNoOp() throws {
        let defaults = OrbitoaSharedDefaults(suiteName: suiteName)
        let coordinator = OrbitoaRootCoordinator(sharedDefaults: defaults)

        let coreRouteCases: [(String, AppRoute)] = [
            ("orbitoa://settings", .appSettings),
            ("orbitoa://calendars", .calendarSettings)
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
            ("orbitoa://today", .today),
            ("orbitoa://focus", .focus),
            ("orbitoa://progress", .progress)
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

        XCTAssertFalse(coordinator.handleIncomingURL(try XCTUnwrap(URL(string: "https://orbitoa.app/today"))))
        XCTAssertEqual(coordinator.router.selectedTab, .progress)
        XCTAssertEqual(coordinator.router.navigationPath, [.legalPrivacy])
        XCTAssertEqual(coordinator.router.activeSheet, .aiCompanion)
        XCTAssertTrue(coordinator.isShowingWidgetGuide)
        XCTAssertTrue(coordinator.router.isShowingOnboarding)
    }

    @MainActor
    func testRouteSheetAndContainerHostingEdgeCases() throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let darkProfile = UserProfile(
            preferredAppearanceRaw: "dark"
        )
        container.mainContext.insert(darkProfile)
        try container.mainContext.save()

        let coordinator = OrbitoaRootCoordinator(sharedDefaults: OrbitoaSharedDefaults(suiteName: suiteName))
        coordinator.bootstrapIfNeeded(in: container.mainContext)

        #if canImport(UIKit)
        hostAndLayout(OrbitoaRootContainerView(coordinator: coordinator).modelContainer(container))

        let fallbackRoutes: [AppRoute] = [
            .routineDetail(UUID())
        ]
        for route in fallbackRoutes {
            let hosted = NavigationStack {
                OrbitoaRouteDestinationView(route: route, coordinator: coordinator)
            }
            .modelContainer(container)
            hostAndLayout(hosted)
        }

        let edgeSheets: [AppSheet] = [
            .taskComposer(editingTaskID: UUID())
        ]
        for sheet in edgeSheets {
            hostAndLayout(
                OrbitoaSheetDestinationView(sheet: sheet, coordinator: coordinator)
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
