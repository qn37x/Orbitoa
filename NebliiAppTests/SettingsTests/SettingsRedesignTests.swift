import Foundation
import SwiftData
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif
import XCTest

@testable import NebliiApp

final class SettingsRedesignTests: XCTestCase {
    @MainActor
    func testNewSettingsPreferencesPersistAndValidate() throws {
        let container = try NebliiModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let profile = UserProfile(displayName: "Iram", email: "iram@neblii.app", isAuthenticated: true)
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

        XCTAssertFalse(viewModel.updateEmail("invalid-email", profile: profile, in: context))
        XCTAssertEqual(viewModel.errorMessage, "Enter a valid email address.")
        XCTAssertEqual(profile.email, "iram@neblii.app")

        XCTAssertTrue(viewModel.updateEmail("  NEW@Neblii.App ", profile: profile, in: context))
        XCTAssertEqual(profile.email, "new@neblii.app")
        XCTAssertNil(viewModel.errorMessage)

        XCTAssertFalse(viewModel.redeemOfferCode("ab"))
        XCTAssertTrue(viewModel.redeemOfferCode("NEBLII2026"))

        XCTAssertTrue(viewModel.signOut(profile: profile, in: context))
        XCTAssertFalse(profile.isAuthenticated)
    }

    @MainActor
    func testRestorePurchasesUpdatesTransientState() async {
        let viewModel = SettingsViewModel()
        XCTAssertFalse(viewModel.isRestoringPurchases)

        await viewModel.restorePurchases()

        XCTAssertFalse(viewModel.isRestoringPurchases)
        XCTAssertNotNil(viewModel.statusMessage)
        XCTAssertNil(viewModel.errorMessage)
    }

    @MainActor
    func testProgressHeaderAndSettingsSheetsLayoutCleanly() {
        #if canImport(UIKit)
        hostAndLayout(
            ProgressLiquidGlassHeaderBar(
                profileDisplayName: "Iram",
                shareSummaryText: "Neblii progress summary",
                onTapProfile: {},
                onOpenSettings: {}
            )
        )
        hostAndLayout(SettingsProBannerView(action: {}))
        hostAndLayout(EditProfileNameSheet(initialName: "Iram", onSave: { _ in true }))
        hostAndLayout(ChangeEmailSheet(initialEmail: "iram@neblii.app", onSave: { _ in true }))
        hostAndLayout(SettingsNotificationsSheet(isEnabled: false, onToggle: { _ in }))
        hostAndLayout(RedeemOfferCodeSheet(onRedeem: { _ in true }))
        hostAndLayout(NebliiProInfoSheet(featureTitle: "Neblii Pro"))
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
