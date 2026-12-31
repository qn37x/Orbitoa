import Foundation
import SwiftData
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif
import XCTest

@testable import LiviiApp

final class LiviiRootWiringEdgeCaseTests: XCTestCase {
    private var suiteName: String = ""

    override func setUp() {
        super.setUp()
        suiteName = "group.com.livii.wiringedge.\(UUID().uuidString)"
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
        let validCases: [(String, LiviiRootDeepLinkAction)] = [
            ("LIVII://TODAY", .core(.tab(.today))),
            ("Livii://ToDo", .core(.tab(.todo))),
            ("livii://fOcUs", .core(.tab(.focus))),
            ("LIVII://PROGRESS", .core(.tab(.progress))),
            ("Livii://AI", .core(.aiCompanion)),
            ("LIVII://SETTINGS", .core(.route(.appSettings))),
            ("LIVII://CALENDARS", .core(.route(.calendarSettings))),
            ("Livii://Onboarding", .onboarding),
            ("Livii://Legal", .core(.route(.legalPrivacy))),
            ("LIVII://TASK/\(sampleID.uuidString)/", .core(.task(sampleID))),
            ("Livii://Routine/\(sampleID.uuidString)/", .core(.route(.routineDetail(sampleID))))
        ]

        for (rawURL, expected) in validCases {
            let url = try XCTUnwrap(URL(string: rawURL))
            XCTAssertEqual(LiviiRootDeepLinkResolver.resolve(url), expected, "Failed for \(rawURL)")
        }

        let invalidStrings = [
            "livii:",
            "https://today",
            "ftp://livii/today",
            "livii://task",
            "livii://task/",
            "livii://task/not-a-uuid",
            "livii://task/extra/\(sampleID.uuidString)",
            "livii://lesson/",
            "livii://paywall",
            "livii://learn",
            "livii://lesson/\(sampleID.uuidString)"
        ]
        for rawURL in invalidStrings {
            let url = try XCTUnwrap(URL(string: rawURL))
            XCTAssertNil(LiviiRootDeepLinkResolver.resolve(url), "Expected nil for \(rawURL)")
        }
    }

    @MainActor
    func testHandleIncomingURLModalAndTaskSideEffects() throws {
        let defaults = LiviiSharedDefaults(suiteName: suiteName)
        let coordinator = LiviiRootCoordinator(sharedDefaults: defaults)
        let sampleID = UUID()

        coordinator.router.present(.moodCheckIn)
        XCTAssertTrue(coordinator.handleIncomingURL(try XCTUnwrap(URL(string: "livii://widgets"))))
        XCTAssertTrue(coordinator.isShowingWidgetGuide)
        XCTAssertNil(coordinator.router.activeSheet)

        coordinator.router.present(.aiCompanion)
        coordinator.isShowingWidgetGuide = true
        XCTAssertTrue(coordinator.handleIncomingURL(try XCTUnwrap(URL(string: "livii://onboarding"))))
        XCTAssertTrue(coordinator.router.isShowingOnboarding)
        XCTAssertFalse(coordinator.isShowingWidgetGuide)
        XCTAssertNil(coordinator.router.activeSheet)

        coordinator.router.selectedTab = .focus
        coordinator.router.navigationPath = [.appSettings, .legalPrivacy]
        coordinator.router.present(.moodCheckIn)
        coordinator.isShowingWidgetGuide = true

        let taskURL = try XCTUnwrap(URL(string: "livii://task/\(sampleID.uuidString)"))
        XCTAssertTrue(coordinator.handleIncomingURL(taskURL))
        XCTAssertEqual(coordinator.router.selectedTab, .today)
        XCTAssertEqual(coordinator.router.navigationPath, [.taskDetail(sampleID)])
        XCTAssertNil(coordinator.router.activeSheet)
        XCTAssertFalse(coordinator.isShowingWidgetGuide)
    }

    @MainActor
    func testHandleIncomingURLCoreRoutesTabsAndInvalidNoOp() throws {
        let defaults = LiviiSharedDefaults(suiteName: suiteName)
        let coordinator = LiviiRootCoordinator(sharedDefaults: defaults)

        let coreRouteCases: [(String, AppRoute)] = [
            ("livii://settings", .appSettings),
            ("livii://calendars", .calendarSettings)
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
            ("livii://today", .today),
            ("livii://focus", .focus),
            ("livii://progress", .progress)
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

        XCTAssertFalse(coordinator.handleIncomingURL(try XCTUnwrap(URL(string: "https://livii.app/today"))))
        XCTAssertEqual(coordinator.router.selectedTab, .progress)
        XCTAssertEqual(coordinator.router.navigationPath, [.legalPrivacy])
        XCTAssertEqual(coordinator.router.activeSheet, .aiCompanion)
        XCTAssertTrue(coordinator.isShowingWidgetGuide)
        XCTAssertTrue(coordinator.router.isShowingOnboarding)
    }

    @MainActor
    func testRouteSheetAndContainerHostingEdgeCases() throws {
        let container = try LiviiModelContainerFactory.makeContainer(inMemory: true)
        let darkProfile = UserProfile(
            preferredAppearanceRaw: "dark"
        )
        container.mainContext.insert(darkProfile)
        try container.mainContext.save()

        let coordinator = LiviiRootCoordinator(sharedDefaults: LiviiSharedDefaults(suiteName: suiteName))
        coordinator.bootstrapIfNeeded(in: container.mainContext)


    @MainActor
    func testSubmitQuickVoiceIntoNewChatCreatesSessionAndRoutesToAICompanion() throws {
        let container = try LiviiModelContainerFactory.makeContainer(inMemory: true)
        let coordinator = LiviiRootCoordinator(sharedDefaults: LiviiSharedDefaults(suiteName: suiteName))
        let anchor = Date(timeIntervalSince1970: 1_750_000_000)

        coordinator.isVoiceActionBarPresented = true
        coordinator.quickVoiceController.transcript = "   "
        coordinator.submitQuickVoiceIntoNewChat(in: container.mainContext, referenceDate: anchor)
        XCTAssertTrue(coordinator.isVoiceActionBarPresented)
        XCTAssertFalse(coordinator.router.isAICompanionSelected)
        XCTAssertNotNil(coordinator.quickVoiceController.errorMessage)

        let dictatedPrompt = "Plan my afternoon: review slides and buy groceries"
        coordinator.quickVoiceController.transcript = dictatedPrompt
        coordinator.submitQuickVoiceIntoNewChat(in: container.mainContext, referenceDate: anchor)

        XCTAssertFalse(coordinator.isVoiceActionBarPresented)
        XCTAssertTrue(coordinator.router.isAICompanionSelected)
        XCTAssertNotNil(coordinator.aiCompanionViewModel.activeSession)
        XCTAssertTrue(
            coordinator.aiCompanionViewModel.messages.contains {
                $0.role == .user && $0.content == dictatedPrompt
            }
        )
    }

    #if canImport(UIKit)
        hostAndLayout(LiviiRootContainerView(coordinator: coordinator).modelContainer(container))

        let fallbackRoutes: [AppRoute] = [
            .routineDetail(UUID())
        ]
        for route in fallbackRoutes {
            let hosted = NavigationStack {
                LiviiRouteDestinationView(route: route, coordinator: coordinator)
            }
            .modelContainer(container)
            hostAndLayout(hosted)
        }

        let edgeSheets: [AppSheet] = [
            .taskComposer(editingTaskID: UUID())
        ]
        for sheet in edgeSheets {
            hostAndLayout(
                LiviiSheetDestinationView(sheet: sheet, coordinator: coordinator)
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
