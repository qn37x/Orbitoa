import Foundation
import SwiftData
import XCTest

@testable import TiimoApp

private final class MockStoreKitPaywallClient: StoreKitPaywallClientProtocol, @unchecked Sendable {
    var plansToReturn: [PaywallPlanOption] = PaywallPlanOption.defaultPlans
    var entitlementToReturn: SubscriptionTier = .free
    var purchaseOutcomeToReturn: PaywallPurchaseOutcome = .purchased(.proAnnual)
    var purchaseErrorToThrow: (any Error)?
    var restoreTierToReturn: SubscriptionTier?
    var restoreErrorToThrow: (any Error)?

    private(set) var loadPlansCalls = 0
    private(set) var purchasedTiers: [SubscriptionTier] = []
    private(set) var restoreCalls = 0

    func loadPlans() async -> [PaywallPlanOption] {
        loadPlansCalls += 1
        return plansToReturn
    }

    func purchase(tier: SubscriptionTier) async throws -> PaywallPurchaseOutcome {
        purchasedTiers.append(tier)
        if let purchaseErrorToThrow {
            throw purchaseErrorToThrow
        }
        return purchaseOutcomeToReturn
    }

    func restorePurchases() async throws -> SubscriptionTier? {
        restoreCalls += 1
        if let restoreErrorToThrow {
            throw restoreErrorToThrow
        }
        return restoreTierToReturn
    }

    func currentEntitlement() async -> SubscriptionTier {
        entitlementToReturn
    }
}

final class PaywallViewModelTests: XCTestCase {
    func testPaywallProductIDMappingAndMergedPlans() {
        XCTAssertNil(PaywallProductID(tier: .free))
        XCTAssertEqual(PaywallProductID(tier: .proMonthly), .monthly)
        XCTAssertEqual(PaywallProductID(tier: .proAnnual), .annual)
        XCTAssertEqual(PaywallProductID(tier: .proLifetime), .lifetime)

        XCTAssertEqual(PaywallProductID.monthly.subscriptionTier, .proMonthly)
        XCTAssertEqual(PaywallProductID.annual.subscriptionTier, .proAnnual)
        XCTAssertEqual(PaywallProductID.lifetime.subscriptionTier, .proLifetime)
        XCTAssertEqual(PaywallProductID.monthly.id, "com.tiimoclone.pro.monthly")
        XCTAssertEqual(PaywallProductID.annual.id, "com.tiimoclone.pro.annual")
        XCTAssertEqual(PaywallProductID.lifetime.id, "com.tiimoclone.pro.lifetime")
        XCTAssertEqual(PaywallProductID.allProductIDs.count, 3)

        let defaults = PaywallPlanOption.defaultPlans
        XCTAssertEqual(defaults.count, 3)
        XCTAssertEqual(defaults.first(where: { $0.tier == .proAnnual })?.savingsPercent, 45)

        let merged = PaywallPlanOption.mergedPlans(pricesByProductID: [
            .annual: "€44.99",
            .monthly: ""
        ])
        XCTAssertEqual(merged.first(where: { $0.tier == .proAnnual })?.displayPrice, "€44.99")
        XCTAssertEqual(merged.first(where: { $0.tier == .proMonthly })?.displayPrice, "$7.99")
    }

    func testPaywallClientErrorDescriptions() {
        XCTAssertNotNil(PaywallClientError.productUnavailable.errorDescription)
        XCTAssertNotNil(PaywallClientError.unverifiedTransaction.errorDescription)
        XCTAssertEqual(
            PaywallClientError.purchaseFailed("Network timeout").errorDescription,
            "Network timeout"
        )
        XCTAssertEqual(
            PaywallClientError.purchaseFailed("").errorDescription,
            "Purchase could not be completed."
        )
        XCTAssertNotNil(PaywallClientError.restoreFoundNoEntitlements.errorDescription)
    }

    @MainActor
    func testLoadPlansReconcilesEntitlementIntoProfile() async throws {
        let container = try TiimoModelContainerFactory.makeContainer(inMemory: true)
        let profile = UserProfile(displayName: "Alex", subscriptionTier: .free)
        container.mainContext.insert(profile)
        try container.mainContext.save()

        let client = MockStoreKitPaywallClient()
        client.entitlementToReturn = .proLifetime

        let viewModel = PaywallViewModel(client: client)
        XCTAssertEqual(viewModel.selectedTier, .proAnnual)
        XCTAssertEqual(viewModel.activeTier, .free)

        await viewModel.loadPlans(profile: profile, context: container.mainContext)

        XCTAssertEqual(client.loadPlansCalls, 1)
        XCTAssertEqual(viewModel.plans.count, 3)
        XCTAssertEqual(viewModel.activeTier, .proLifetime)
        XCTAssertEqual(viewModel.selectedTier, .proLifetime)
        XCTAssertEqual(profile.subscriptionTier, .proLifetime)
        XCTAssertFalse(viewModel.isLoadingPlans)
    }

    @MainActor
    func testPurchaseSuccessPendingCancelledAndErrors() async throws {
        let container = try TiimoModelContainerFactory.makeContainer(inMemory: true)
        let profile = UserProfile(displayName: "Alex", subscriptionTier: .free)
        container.mainContext.insert(profile)
        try container.mainContext.save()

        let client = MockStoreKitPaywallClient()
        let viewModel = PaywallViewModel(client: client)

        viewModel.selectTier(.free)
        XCTAssertEqual(viewModel.selectedTier, .proAnnual)

        viewModel.selectTier(.proMonthly)
        XCTAssertEqual(viewModel.selectedTier, .proMonthly)
        XCTAssertEqual(viewModel.primaryButtonTitle, "Start Pro Monthly")

        client.purchaseOutcomeToReturn = .pending
        let pendingOK = await viewModel.purchaseSelectedPlan(
            profile: profile,
            context: container.mainContext
        )
        XCTAssertFalse(pendingOK)
        XCTAssertEqual(profile.subscriptionTier, .free)
        XCTAssertNotNil(viewModel.statusMessage)

        client.purchaseOutcomeToReturn = .userCancelled
        let cancelledOK = await viewModel.purchaseSelectedPlan(
            profile: profile,
            context: container.mainContext
        )
        XCTAssertFalse(cancelledOK)
        XCTAssertNil(viewModel.errorMessage)

        client.purchaseErrorToThrow = PaywallClientError.unverifiedTransaction
        let failedOK = await viewModel.purchaseSelectedPlan(
            profile: profile,
            context: container.mainContext
        )
        XCTAssertFalse(failedOK)
        XCTAssertEqual(
            viewModel.errorMessage,
            PaywallClientError.unverifiedTransaction.localizedDescription
        )

        client.purchaseErrorToThrow = nil
        client.purchaseOutcomeToReturn = .purchased(.proAnnual)
        viewModel.selectTier(.proAnnual)
        let successOK = await viewModel.purchaseSelectedPlan(
            profile: profile,
            context: container.mainContext
        )
        XCTAssertTrue(successOK)
        XCTAssertEqual(viewModel.activeTier, .proAnnual)
        XCTAssertEqual(profile.subscriptionTier, .proAnnual)
        XCTAssertEqual(viewModel.primaryButtonTitle, "Active: Pro Annual")
        XCTAssertNil(viewModel.errorMessage)
    }

    @MainActor
    func testRestorePurchasesOutcomes() async throws {
        let container = try TiimoModelContainerFactory.makeContainer(inMemory: true)
        let profile = UserProfile(displayName: "Alex", subscriptionTier: .free)
        container.mainContext.insert(profile)
        try container.mainContext.save()

        let client = MockStoreKitPaywallClient()
        let viewModel = PaywallViewModel(client: client)

        client.restoreTierToReturn = nil
        let emptyRestore = await viewModel.restorePurchases(
            profile: profile,
            context: container.mainContext
        )
        XCTAssertFalse(emptyRestore)
        XCTAssertEqual(
            viewModel.errorMessage,
            PaywallClientError.restoreFoundNoEntitlements.localizedDescription
        )

        client.restoreErrorToThrow = PaywallClientError.purchaseFailed("App Store unreachable")
        let errorRestore = await viewModel.restorePurchases(
            profile: profile,
            context: container.mainContext
        )
        XCTAssertFalse(errorRestore)
        XCTAssertEqual(viewModel.errorMessage, "App Store unreachable")

        client.restoreErrorToThrow = nil
        client.restoreTierToReturn = .proLifetime
        let restoredOK = await viewModel.restorePurchases(
            profile: profile,
            context: container.mainContext
        )
        XCTAssertTrue(restoredOK)
        XCTAssertEqual(client.restoreCalls, 3)
        XCTAssertEqual(viewModel.activeTier, .proLifetime)
        XCTAssertEqual(profile.subscriptionTier, .proLifetime)
        XCTAssertEqual(viewModel.statusMessage, "Restored Pro Lifetime.")
    }

    func testLiveStoreKitClientFallbackSafety() async {
        let client = LiveStoreKitPaywallClient()
        let plans = await client.loadPlans()
        XCTAssertEqual(plans.count, 3)
        let entitlement = await client.currentEntitlement()
        XCTAssertEqual(entitlement, .free)
    }
}
