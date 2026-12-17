import Foundation
import SwiftData
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif
import XCTest

@testable import OrbitoaApp

final class SettingsPaywallViewsTests: XCTestCase {
    @MainActor
    func testPaywallViewsInstantiateAndLayoutCleanly() throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let profile = UserProfile(displayName: "Alex", subscriptionTier: .proAnnual)
        container.mainContext.insert(profile)
        try container.mainContext.save()

        let paywallViewModel = PaywallViewModel(initialTier: .proAnnual)
        paywallViewModel.statusMessage = "Active plan synced."

        var legalTapped = false
        var dismissed = false

        let paywallDefault = PaywallView().modelContainer(container)
        let rawPaywallInjected = PaywallView(
            viewModel: paywallViewModel,
            onOpenLegal: { legalTapped = true },
            onDismiss: { dismissed = true }
        )
        let paywallInjected = rawPaywallInjected.modelContainer(container)

        let planCard = PaywallPlanCardView(
            plan: PaywallPlanOption.defaultPlans[0],
            isSelected: true,
            isActivePlan: true
        ) {}

        let benefitsCard = PaywallBenefitsCard()
        let errorBanner = PaywallFeedbackBanner(text: "Error banner", isError: true)
        let okBanner = PaywallFeedbackBanner(text: "Success banner", isError: false)

        #if canImport(UIKit)
        hostAndLayout(NavigationStack { paywallDefault })
        hostAndLayout(NavigationStack { paywallInjected })
        hostAndLayout(planCard)
        hostAndLayout(benefitsCard)
        hostAndLayout(errorBanner)
        hostAndLayout(okBanner)
        #endif

        rawPaywallInjected.onOpenLegal?()
        rawPaywallInjected.onDismiss?()
        XCTAssertTrue(legalTapped)
        XCTAssertTrue(dismissed)
    }

    @MainActor
    func testAppSettingsAndSubViewsInstantiateAndLayoutCleanly() throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        try OrbitoaSeedStore.seedIfNeeded(
            in: container.mainContext,
            referenceDate: Date(timeIntervalSince1970: 1_700_000_000)
        )

        let emptyContainer = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let settingsViewModel = SettingsViewModel(
            now: Date(timeIntervalSince1970: 1_700_000_000),
            initialSession: DesktopPairingEngine.makeSession(seed: 10)
        )
        settingsViewModel.statusMessage = "Settings ready."

        var callbackCount = 0
        let rawWithCallbacks = AppSettingsView(
            viewModel: settingsViewModel,
            onOpenAccount: { callbackCount += 1 },
            onOpenCalendars: { callbackCount += 1 },
            onOpenPaywall: { callbackCount += 1 },
            onOpenWidgets: { callbackCount += 1 },
            onOpenDesktop: { callbackCount += 1 },
            onOpenLegal: { callbackCount += 1 },
            onReplayOnboarding: { callbackCount += 1 }
        )
        let withCallbacks = rawWithCallbacks.modelContainer(container)

        let standalone = AppSettingsView().modelContainer(container)
        let unseeded = AppSettingsView().modelContainer(emptyContainer)

        let profiles = try container.mainContext.fetch(FetchDescriptor<UserProfile>())
        let seededProfile = try XCTUnwrap(profiles.first)

        let accountCard = SettingsAccountProCard(profile: seededProfile)
        let prefsCard = SettingsPreferencesCard(
            displayNameDraft: .constant("Alex"),
            profile: seededProfile,
            handlers: SettingsPreferencesHandlers()
        )
        let rowCard = SettingsNavRowCard(
            title: "Desktop Companion",
            subtitle: "Pair browser session",
            systemImage: "desktopcomputer",
            badgeColor: .lavender,
            trailingBadge: "ABC-234"
        )
        let feedbackBanner = SettingsFeedbackBanner(text: "Saved", isError: false)

        #if canImport(UIKit)
        hostAndLayout(NavigationStack { withCallbacks })
        hostAndLayout(NavigationStack { standalone })
        hostAndLayout(NavigationStack { unseeded })
        hostAndLayout(NavigationStack { accountCard })
        hostAndLayout(prefsCard)
        hostAndLayout(rowCard)
        hostAndLayout(feedbackBanner)
        #endif

        rawWithCallbacks.onOpenAccount?()
        rawWithCallbacks.onOpenCalendars?()
        rawWithCallbacks.onOpenPaywall?()
        rawWithCallbacks.onOpenWidgets?()
        rawWithCallbacks.onOpenDesktop?()
        rawWithCallbacks.onOpenLegal?()
        rawWithCallbacks.onReplayOnboarding?()
        XCTAssertEqual(callbackCount, 7)
    }

    @MainActor
    func testLegalAndDesktopCompanionViewsLayoutCleanly() {
        let settingsViewModel = SettingsViewModel(
            now: Date(timeIntervalSince1970: 1_700_000_000),
            initialSession: DesktopPairingEngine.makeSession(seed: 55)
        )

        #if canImport(UIKit)
        for kind in LegalDocumentKind.allCases {
            hostAndLayout(NavigationStack { LegalPrivacyView(initialKind: kind) })
        }
        hostAndLayout(NavigationStack { DesktopCompanionView() })
        hostAndLayout(NavigationStack { DesktopCompanionView(viewModel: settingsViewModel) })
        hostAndLayout(DesktopBrowserPreviewCard(reduceTransparency: true))
        hostAndLayout(DesktopBrowserPreviewCard(reduceTransparency: false))
        #endif
    }

    @MainActor
    func testSettingsAndPaywallAlternateVisualStateBranches() throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let paywallErrorVM = PaywallViewModel(initialTier: .free)
        paywallErrorVM.errorMessage = "Purchase failed"

        let customPlanNoBadges = PaywallPlanOption(
            id: PaywallProductID.monthly.rawValue,
            tier: .proMonthly,
            title: "Monthly",
            subtitle: "Flexible subtitle fallback",
            displayPrice: "$7.99",
            periodLabel: "/ month"
        )
        let unselectedCard = PaywallPlanCardView(
            plan: customPlanNoBadges,
            isSelected: false,
            isActivePlan: false
        ) {}

        let guestProfile = UserProfile(displayName: "Guest", isAuthenticated: false)
        let localAuthProfile = UserProfile(displayName: "Local", isAuthenticated: true)
        let emailAuthProfile = UserProfile(
            displayName: "Email",
            email: "alex@orbitoa.app",
            isAuthenticated: true,
            subscriptionTier: .proLifetime
        )
        let expiredSession = DesktopPairingEngine.makeSession(
            seed: 88,
            now: Date(timeIntervalSince1970: 1_000_000)
        )
        let expiredSettingsVM = SettingsViewModel(initialSession: expiredSession)
        expiredSettingsVM.errorMessage = "Code expired"

        #if canImport(UIKit)
        hostAndLayout(NavigationStack { PaywallView(viewModel: paywallErrorVM).modelContainer(container) })
        hostAndLayout(unselectedCard)
        hostAndLayout(NavigationStack { SettingsAccountProCard(profile: nil) })
        hostAndLayout(NavigationStack { SettingsAccountProCard(profile: guestProfile) })
        hostAndLayout(NavigationStack { SettingsAccountProCard(profile: localAuthProfile) })
        hostAndLayout(NavigationStack { SettingsAccountProCard(profile: emailAuthProfile, onOpenPaywall: {}) })
        hostAndLayout(NavigationStack { SettingsAccountProCard(profile: emailAuthProfile) })
        hostAndLayout(
            SettingsNavRowCard(
                title: "Reset Demo Data",
                subtitle: "Restore defaults",
                systemImage: "arrow.counterclockwise",
                badgeColor: .blush,
                isDestructive: true
            )
        )
        hostAndLayout(SettingsFeedbackBanner(text: "Error banner", isError: true))
        hostAndLayout(NavigationStack { DesktopCompanionView(viewModel: expiredSettingsVM) })
        hostAndLayout(NavigationStack { AppSettingsView(viewModel: expiredSettingsVM).modelContainer(container) })
        #endif
        XCTAssertEqual(expiredSettingsVM.errorMessage, "Code expired")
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
