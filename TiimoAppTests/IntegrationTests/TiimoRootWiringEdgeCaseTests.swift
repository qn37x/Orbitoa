import Foundation
import SwiftData
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif
import XCTest

@testable import TiimoApp

final class TiimoRootWiringEdgeCaseTests: XCTestCase {
    private var suiteName: String = ""

    override func setUp() {
        super.setUp()
        suiteName = "group.com.tiimoclone.wiringedge.\(UUID().uuidString)"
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
        let validCases: [(String, TiimoRootDeepLinkAction)] = [
            ("TIIMO://TODAY", .core(.tab(.today))),
            ("Tiimo://ToDo", .core(.tab(.todo))),
            ("tIiMo://fOcUs", .core(.tab(.focus))),
            ("TIIMO://PROGRESS", .core(.tab(.progress))),
            ("Tiimo://AI", .core(.aiCompanion)),
            ("TIIMO://SETTINGS", .core(.route(.appSettings))),
            ("Tiimo://Paywall", .core(.route(.paywall))),
            ("TIIMO://CALENDARS", .core(.route(.calendarSettings))),
            ("TIIMO://LEARN", .learnHub),
            ("Tiimo://Onboarding", .onboarding),
            ("TIIMO://DESKTOP", .core(.route(.desktopCompanion))),
            ("Tiimo://Legal", .core(.route(.legalPrivacy))),
            ("TIIMO://ACCOUNT", .core(.route(.accountManagement))),
            ("TIIMO://TASK/\(sampleID.uuidString)/", .core(.task(sampleID))),
            ("Tiimo://Routine/\(sampleID.uuidString)/", .core(.route(.routineDetail(sampleID)))),
            ("TIIMO://LESSON/\(sampleID.uuidString)/", .core(.route(.lessonDetail(sampleID))))
        ]

        for (rawURL, expected) in validCases {
            let url = try XCTUnwrap(URL(string: rawURL))
            XCTAssertEqual(TiimoRootDeepLinkResolver.resolve(url), expected, "Failed for \(rawURL)")
        }

        let invalidStrings = [
            "tiimo:",
            "https://today",
            "ftp://tiimo/today",
            "tiimo://task",
            "tiimo://task/",
            "tiimo://task/not-a-uuid",
            "tiimo://task/extra/\(sampleID.uuidString)",
            "tiimo://lesson/"
        ]
        for rawURL in invalidStrings {
            let url = try XCTUnwrap(URL(string: rawURL))
            XCTAssertNil(TiimoRootDeepLinkResolver.resolve(url), "Expected nil for \(rawURL)")
        }
    }

    @MainActor
    func testHandleIncomingURLModalAndTaskSideEffects() throws {
        let defaults = TiimoSharedDefaults(suiteName: suiteName)
        let coordinator = TiimoRootCoordinator(sharedDefaults: defaults)
        let sampleID = UUID()

        coordinator.router.present(.paywall)
        coordinator.isShowingLearnHub = true
        XCTAssertTrue(coordinator.handleIncomingURL(try XCTUnwrap(URL(string: "tiimo://widgets"))))
        XCTAssertTrue(coordinator.isShowingWidgetGuide)
        XCTAssertFalse(coordinator.isShowingLearnHub)
        XCTAssertNil(coordinator.router.activeSheet)

        coordinator.router.present(.moodCheckIn)
        XCTAssertTrue(coordinator.handleIncomingURL(try XCTUnwrap(URL(string: "tiimo://learn"))))
        XCTAssertTrue(coordinator.isShowingLearnHub)
        XCTAssertFalse(coordinator.isShowingWidgetGuide)
        XCTAssertNil(coordinator.router.activeSheet)

        coordinator.router.present(.aiCompanion)
        coordinator.isShowingWidgetGuide = true
        XCTAssertTrue(coordinator.handleIncomingURL(try XCTUnwrap(URL(string: "tiimo://onboarding"))))
        XCTAssertTrue(coordinator.router.isShowingOnboarding)
        XCTAssertFalse(coordinator.isShowingWidgetGuide)
        XCTAssertFalse(coordinator.isShowingLearnHub)
        XCTAssertNil(coordinator.router.activeSheet)

        coordinator.router.selectedTab = .focus
        coordinator.router.navigationPath = [.appSettings, .legalPrivacy]
        coordinator.router.present(.paywall)
        coordinator.isShowingWidgetGuide = true
        coordinator.isShowingLearnHub = true

        let taskURL = try XCTUnwrap(URL(string: "tiimo://task/\(sampleID.uuidString)"))
        XCTAssertTrue(coordinator.handleIncomingURL(taskURL))
        XCTAssertEqual(coordinator.router.selectedTab, .today)
        XCTAssertEqual(coordinator.router.navigationPath, [.taskDetail(sampleID)])
        XCTAssertNil(coordinator.router.activeSheet)
        XCTAssertFalse(coordinator.isShowingWidgetGuide)
        XCTAssertFalse(coordinator.isShowingLearnHub)
    }

    @MainActor
    func testHandleIncomingURLCoreRoutesTabsAndInvalidNoOp() throws {
        let defaults = TiimoSharedDefaults(suiteName: suiteName)
        let coordinator = TiimoRootCoordinator(sharedDefaults: defaults)

        let coreRouteCases: [(String, AppRoute)] = [
            ("tiimo://settings", .appSettings),
            ("tiimo://paywall", .paywall),
            ("tiimo://calendars", .calendarSettings)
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
            ("tiimo://today", .today),
            ("tiimo://focus", .focus),
            ("tiimo://progress", .progress)
        ]
        for (rawURL, expectedTab) in coreTabCases {
            coordinator.router.push(.appSettings)
            coordinator.router.present(.paywall)
            coordinator.isShowingLearnHub = true
            XCTAssertTrue(coordinator.handleIncomingURL(try XCTUnwrap(URL(string: rawURL))))
            XCTAssertEqual(coordinator.router.selectedTab, expectedTab)
            XCTAssertTrue(coordinator.router.navigationPath.isEmpty)
            XCTAssertNil(coordinator.router.activeSheet)
            XCTAssertFalse(coordinator.isShowingLearnHub)
        }

        coordinator.router.selectedTab = .progress
        coordinator.router.navigationPath = [.legalPrivacy]
        coordinator.router.present(.aiCompanion)
        coordinator.isShowingWidgetGuide = true
        coordinator.isShowingLearnHub = true
        coordinator.router.isShowingOnboarding = true

        XCTAssertFalse(coordinator.handleIncomingURL(try XCTUnwrap(URL(string: "https://tiimo.app/today"))))
        XCTAssertEqual(coordinator.router.selectedTab, .progress)
        XCTAssertEqual(coordinator.router.navigationPath, [.legalPrivacy])
        XCTAssertEqual(coordinator.router.activeSheet, .aiCompanion)
        XCTAssertTrue(coordinator.isShowingWidgetGuide)
        XCTAssertTrue(coordinator.isShowingLearnHub)
        XCTAssertTrue(coordinator.router.isShowingOnboarding)
    }

    @MainActor
    func testRouteSheetAndContainerHostingEdgeCases() throws {
        let container = try TiimoModelContainerFactory.makeContainer(inMemory: true)
        let proProfile = UserProfile(
            subscriptionTier: .proMonthly,
            preferredAppearanceRaw: "dark"
        )
        let unlockedTrophy = TrophyRecord(
            kind: .ignition,
            progressCount: 1,
            isUnlocked: true,
            unlockedAt: Date()
        )
        container.mainContext.insert(proProfile)
        container.mainContext.insert(unlockedTrophy)
        try container.mainContext.save()

        let coordinator = TiimoRootCoordinator(sharedDefaults: TiimoSharedDefaults(suiteName: suiteName))
        coordinator.bootstrapIfNeeded(in: container.mainContext)

        #if canImport(UIKit)
        hostAndLayout(TiimoRootContainerView(coordinator: coordinator).modelContainer(container))

        let fallbackRoutes: [AppRoute] = [
            .routineDetail(UUID()),
            .lessonDetail(UUID())
        ]
        for route in fallbackRoutes {
            let hosted = NavigationStack {
                TiimoRouteDestinationView(route: route, coordinator: coordinator)
            }
            .modelContainer(container)
            hostAndLayout(hosted)
        }

        let edgeSheets: [AppSheet] = [
            .taskComposer(editingTaskID: UUID()),
            .trophyDetail(unlockedTrophy.id)
        ]
        for sheet in edgeSheets {
            hostAndLayout(
                TiimoSheetDestinationView(sheet: sheet, coordinator: coordinator)
                    .modelContainer(container)
            )
        }
        #endif

        XCTAssertFalse(coordinator.shouldShowProBanner(for: proProfile))
        XCTAssertEqual(coordinator.preferredColorScheme(for: proProfile), .dark)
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
