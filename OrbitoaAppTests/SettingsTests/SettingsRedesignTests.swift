import Foundation
import SwiftData
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif
import XCTest

@testable import OrbitoaApp

final class SettingsRedesignTests: XCTestCase {
    @MainActor
    func testNewSettingsPreferencesPersistAndValidate() throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let profile = UserProfile(displayName: "Iram")
        context.insert(profile)
        try context.save()

        let viewModel = SettingsViewModel()

        XCTAssertEqual(profile.preferredFontStyleRaw, "default")
        XCTAssertEqual(profile.preferredThemeRaw, "cosmicLatte")
        XCTAssertEqual(profile.preferredAppIconRaw, "default")
        XCTAssertEqual(profile.calendarLayoutRaw, "timeline")
        XCTAssertEqual(profile.firstDayOfWeekRaw, "automatic")

        viewModel.updateFontStyle(.rounded, profile: profile, in: context)
        viewModel.updateTheme(.oledMinimal, profile: profile, in: context)
        viewModel.updateAppIcon(.dark, profile: profile, in: context)
        viewModel.updateCalendarLayout(.compact, profile: profile, in: context)
        viewModel.updateFirstDayOfWeek(.monday, profile: profile, in: context)

        XCTAssertEqual(profile.preferredFontStyleRaw, "rounded")
        XCTAssertEqual(profile.preferredThemeRaw, "oledMinimal")
        XCTAssertEqual(profile.preferredAppIconRaw, "dark")
        XCTAssertEqual(profile.calendarLayoutRaw, "compact")
        XCTAssertEqual(profile.firstDayOfWeekRaw, "monday")
    }

    @MainActor
    func testProgressHeaderAndSettingsSheetsLayoutCleanly() {
        #if canImport(UIKit)
        hostAndLayout(
            ProgressLiquidGlassHeaderBar(
                profileDisplayName: "Iram",
                shareSummaryText: "Orbitoa progress summary",
                onTapProfile: {},
                onOpenSettings: {}
            )
        )
        hostAndLayout(SettingsProfileSection(displayName: "Iram", onEditName: {}))
        hostAndLayout(EditProfileNameSheet(initialName: "Iram", onSave: { _ in true }))
        hostAndLayout(AppleRemindersInfoSheet())
        hostAndLayout(SettingsNotificationsSheet(isEnabled: false, onToggle: { _ in }))
        #endif

        XCTAssertEqual(AppRoute.legalDocument(.termsOfService), .legalDocument(.termsOfService))
        XCTAssertNotEqual(AppRoute.legalDocument(.privacyPolicy), .legalDocument(.termsOfService))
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
