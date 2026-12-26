import Foundation
import SwiftData
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif
import XCTest

@testable import NebliiApp

final class SettingsViewsTests: XCTestCase {
    @MainActor
    func testAppSettingsAndSubViewsInstantiateAndLayoutCleanly() throws {
        let container = try NebliiModelContainerFactory.makeContainer(inMemory: true)
        try NebliiSeedStore.seedIfNeeded(
            in: container.mainContext,
            referenceDate: Date(timeIntervalSince1970: 1_700_000_000)
        )

        let emptyContainer = try NebliiModelContainerFactory.makeContainer(inMemory: true)
        let settingsViewModel = SettingsViewModel()
        settingsViewModel.statusMessage = "Settings ready."

        var callbackCount = 0
        let rawWithCallbacks = AppSettingsView(
            viewModel: settingsViewModel,
            onOpenCalendars: { callbackCount += 1 },
            onOpenWidgets: { callbackCount += 1 },
            onOpenLegal: { callbackCount += 1 },
            onReplayOnboarding: { callbackCount += 1 }
        )
        let withCallbacks = rawWithCallbacks.modelContainer(container)

        let standalone = AppSettingsView().modelContainer(container)
        let unseeded = AppSettingsView().modelContainer(emptyContainer)

        let feedbackBanner = SettingsFeedbackBanner(text: "Saved", isError: false)

        #if canImport(UIKit)
        hostAndLayout(NavigationStack { withCallbacks })
        hostAndLayout(NavigationStack { standalone })
        hostAndLayout(NavigationStack { unseeded })
        hostAndLayout(feedbackBanner)
        #endif

        rawWithCallbacks.onOpenCalendars?()
        rawWithCallbacks.onOpenWidgets?()
        rawWithCallbacks.onOpenLegal?()
        rawWithCallbacks.onReplayOnboarding?()
        XCTAssertEqual(callbackCount, 4)
    }

    @MainActor
    func testLegalViewsLayoutCleanly() {
        #if canImport(UIKit)
        for kind in LegalDocumentKind.allCases {
            hostAndLayout(NavigationStack { LegalPrivacyView(initialKind: kind) })
        }
        #endif
    }

    @MainActor
    func testSettingsAlternateVisualStateBranches() throws {
        let container = try NebliiModelContainerFactory.makeContainer(inMemory: true)
        let errorSettingsVM = SettingsViewModel()
        errorSettingsVM.errorMessage = "Save failed"

        #if canImport(UIKit)
        hostAndLayout(SettingsProfileSection(displayName: "Alex", onEditName: {}))
        hostAndLayout(SettingsFeedbackBanner(text: "Error banner", isError: true))
        hostAndLayout(NavigationStack { AppSettingsView(viewModel: errorSettingsVM).modelContainer(container) })
        #endif
        XCTAssertEqual(errorSettingsVM.errorMessage, "Save failed")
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
