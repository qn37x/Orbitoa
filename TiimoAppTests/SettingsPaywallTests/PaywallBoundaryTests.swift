import Foundation
import SwiftData
import XCTest

@testable import TiimoApp

private actor GatedPaywallClient: StoreKitPaywallClientProtocol {
    private var purchaseContinuation: CheckedContinuation<PaywallPurchaseOutcome, Never>?
    private var purchaseEnteredContinuation: CheckedContinuation<Void, Never>?
    private var restoreContinuation: CheckedContinuation<SubscriptionTier?, Never>?
    private var restoreEnteredContinuation: CheckedContinuation<Void, Never>?

    private(set) var purchaseCallCount = 0
    private(set) var restoreCallCount = 0

    func loadPlans() async -> [PaywallPlanOption] {
        PaywallPlanOption.defaultPlans
    }

    func purchase(tier: SubscriptionTier) async throws -> PaywallPurchaseOutcome {
        purchaseCallCount += 1
        return await withCheckedContinuation { continuation in
            purchaseContinuation = continuation
            purchaseEnteredContinuation?.resume()
            purchaseEnteredContinuation = nil
        }
    }

    func waitUntilPurchaseEntered() async {
        if purchaseContinuation != nil {
            return
        }
        await withCheckedContinuation { continuation in
            purchaseEnteredContinuation = continuation
        }
    }

    func resumePurchase(with outcome: PaywallPurchaseOutcome) {
        purchaseContinuation?.resume(returning: outcome)
        purchaseContinuation = nil
    }

    func restorePurchases() async throws -> SubscriptionTier? {
        restoreCallCount += 1
        return await withCheckedContinuation { continuation in
            restoreContinuation = continuation
            restoreEnteredContinuation?.resume()
            restoreEnteredContinuation = nil
        }
    }

    func waitUntilRestoreEntered() async {
        if restoreContinuation != nil {
            return
        }
        await withCheckedContinuation { continuation in
            restoreEnteredContinuation = continuation
        }
    }

    func resumeRestore(with tier: SubscriptionTier?) {
        restoreContinuation?.resume(returning: tier)
        restoreContinuation = nil
    }

    func currentEntitlement() async -> SubscriptionTier {
        .free
    }
}

private final class StubPaywallClient: StoreKitPaywallClientProtocol, @unchecked Sendable {
    var plansToReturn: [PaywallPlanOption] = PaywallPlanOption.defaultPlans
    var entitlementToReturn: SubscriptionTier = .free
    var purchaseOutcome: PaywallPurchaseOutcome = .purchased(.proAnnual)
    var purchaseError: (any Error)?
    var restoreTier: SubscriptionTier?
    var restoreError: (any Error)?
    private(set) var purchaseCalls = 0

    func loadPlans() async -> [PaywallPlanOption] {
        plansToReturn
    }

    func purchase(tier: SubscriptionTier) async throws -> PaywallPurchaseOutcome {
        purchaseCalls += 1
        if let purchaseError {
            throw purchaseError
        }
        return purchaseOutcome
    }

    func restorePurchases() async throws -> SubscriptionTier? {
        if let restoreError {
            throw restoreError
        }
        return restoreTier
    }

    func currentEntitlement() async -> SubscriptionTier {
        entitlementToReturn
    }
}

private struct GenericStoreError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}

final class PaywallBoundaryTests: XCTestCase {
    func testPaywallProductIDMergedPlansAndErrorsBoundaries() {
        XCTAssertNil(PaywallProductID(rawValue: "com.tiimoclone.pro.unknown"))
        XCTAssertNil(PaywallProductID(tier: .free))
        for productID in PaywallProductID.allCases {
            XCTAssertEqual(PaywallProductID(rawValue: productID.rawValue), productID)
        }
        XCTAssertEqual(
            PaywallProductID.allProductIDs,
            [
                "com.tiimoclone.pro.monthly",
                "com.tiimoclone.pro.annual",
                "com.tiimoclone.pro.lifetime"
            ]
        )

        let defaults = PaywallPlanOption.defaultPlans
        XCTAssertEqual(defaults.map(\.tier), [.proAnnual, .proMonthly, .proLifetime])
        XCTAssertEqual(defaults.map(\.savingsPercent), [45, nil, nil])
        XCTAssertEqual(defaults.map(\.badgeText), ["Save 45%", nil, "Forever Access"])
        XCTAssertEqual(PaywallPlanOption.mergedPlans(pricesByProductID: [:]), defaults)

        let partial = PaywallPlanOption.mergedPlans(pricesByProductID: [.monthly: "£6.99"])
        XCTAssertEqual(partial.map(\.tier), [.proAnnual, .proMonthly, .proLifetime])
        XCTAssertEqual(partial[0].displayPrice, "$49.99")
        XCTAssertEqual(partial[1].displayPrice, "£6.99")
        XCTAssertEqual(partial[1].periodLabel, "/ month")
        XCTAssertEqual(partial[2].displayPrice, "$129.99")

        let full = PaywallPlanOption.mergedPlans(pricesByProductID: [
            .annual: "€49,99",
            .monthly: "€7,99",
            .lifetime: "€129,99"
        ])
        XCTAssertEqual(full.map(\.displayPrice), ["€49,99", "€7,99", "€129,99"])

        let descriptions = [
            PaywallClientError.productUnavailable.errorDescription,
            PaywallClientError.unverifiedTransaction.errorDescription,
            PaywallClientError.purchaseFailed("Timed out").errorDescription,
            PaywallClientError.purchaseFailed("").errorDescription,
            PaywallClientError.restoreFoundNoEntitlements.errorDescription
        ].compactMap { $0 }
        XCTAssertEqual(descriptions.count, 5)
        XCTAssertTrue(descriptions.allSatisfy { !$0.isEmpty })
        XCTAssertEqual(Set(descriptions).count, 5)
    }

    func testLiveStoreKitClientFreeTierPurchaseThrowsProductUnavailable() async {
        let client = LiveStoreKitPaywallClient()
        do {
            _ = try await client.purchase(tier: .free)
            XCTFail("Expected productUnavailable error for .free tier")
        } catch let error as PaywallClientError {
            XCTAssertEqual(error, .productUnavailable)
        } catch {
            XCTFail("Unexpected error type: \(error)")
        }
    }

    @MainActor
    func testViewModelInitSyncSelectTierAndButtonTitles() {
        let monthlyVM = PaywallViewModel(client: StubPaywallClient(), initialTier: .proMonthly)
        XCTAssertEqual(monthlyVM.activeTier, .proMonthly)
        XCTAssertEqual(monthlyVM.selectedTier, .proMonthly)
        XCTAssertEqual(monthlyVM.primaryButtonTitle, "Active: Pro Monthly")

        let lifetimeVM = PaywallViewModel(client: StubPaywallClient(), initialTier: .proLifetime)
        XCTAssertEqual(lifetimeVM.activeTier, .proLifetime)
        XCTAssertEqual(lifetimeVM.selectedTier, .proLifetime)
        XCTAssertEqual(lifetimeVM.primaryButtonTitle, "Active: Pro Lifetime")

        lifetimeVM.errorMessage = "Keep error when selecting free"
        lifetimeVM.selectTier(.free)
        XCTAssertEqual(lifetimeVM.selectedTier, .proLifetime)
        XCTAssertEqual(lifetimeVM.errorMessage, "Keep error when selecting free")

        lifetimeVM.selectTier(.proAnnual)
        XCTAssertEqual(lifetimeVM.selectedTier, .proAnnual)
        XCTAssertNil(lifetimeVM.errorMessage)
        XCTAssertEqual(lifetimeVM.primaryButtonTitle, "Start Pro Annual")

        lifetimeVM.syncActiveTier(from: nil)
        XCTAssertEqual(lifetimeVM.activeTier, .free)
        XCTAssertEqual(lifetimeVM.selectedTier, .proAnnual)

        let proProfile = UserProfile(displayName: "Sam", subscriptionTier: .proMonthly)
        lifetimeVM.syncActiveTier(from: proProfile)
        XCTAssertEqual(lifetimeVM.activeTier, .proMonthly)
        XCTAssertEqual(lifetimeVM.selectedTier, .proMonthly)

        let freeProfile = UserProfile(displayName: "Sam", subscriptionTier: .free)
        lifetimeVM.syncActiveTier(from: freeProfile)
        XCTAssertEqual(lifetimeVM.activeTier, .free)
        XCTAssertEqual(lifetimeVM.selectedTier, .proMonthly)

        lifetimeVM.selectTier(.proLifetime)
        XCTAssertEqual(lifetimeVM.primaryButtonTitle, "Unlock Lifetime Pro")
        XCTAssertEqual(lifetimeVM.selectedPlan?.tier, .proLifetime)

        lifetimeVM.selectedTier = .free
        XCTAssertEqual(lifetimeVM.primaryButtonTitle, "Unlock Tiimo Pro")
        XCTAssertNil(lifetimeVM.selectedPlan)

        let emptyPlansVM = PaywallViewModel(client: StubPaywallClient(), plans: [])
        XCTAssertNil(emptyPlansVM.selectedPlan)
    }

    @MainActor
    func testLoadPlansEmptyCustomAndEntitlementBranches() async {
        let client = StubPaywallClient()
        client.plansToReturn = []
        client.entitlementToReturn = .free
        let proProfile = UserProfile(displayName: "Alex", subscriptionTier: .proMonthly)

        let viewModel = PaywallViewModel(client: client)
        await viewModel.loadPlans(profile: proProfile, context: nil)
        XCTAssertEqual(viewModel.plans.count, 3)
        XCTAssertEqual(viewModel.activeTier, .proMonthly)
        XCTAssertEqual(proProfile.subscriptionTier, .proMonthly)

        let customPlan = PaywallPlanOption(
            id: PaywallProductID.annual.rawValue,
            tier: .proAnnual,
            title: "Promo Annual",
            subtitle: "Special offer",
            displayPrice: "$29.99",
            periodLabel: "/ year"
        )
        client.plansToReturn = [customPlan]
        client.entitlementToReturn = .proAnnual
        await viewModel.loadPlans(profile: nil, context: nil)
        XCTAssertEqual(viewModel.plans, [customPlan])
        XCTAssertEqual(viewModel.activeTier, .proAnnual)
        XCTAssertEqual(viewModel.selectedTier, .proAnnual)
    }

    @MainActor
    func testPurchaseAndRestoreEdgeAndGenericErrorPaths() async throws {
        let container = try TiimoModelContainerFactory.makeContainer(inMemory: true)
        let profile = UserProfile(displayName: "Alex", subscriptionTier: .free)
        container.mainContext.insert(profile)
        try container.mainContext.save()

        let client = StubPaywallClient()
        let viewModel = PaywallViewModel(client: client)

        viewModel.selectedTier = .free
        let freeBlocked = await viewModel.purchaseSelectedPlan(profile: profile, context: container.mainContext)
        XCTAssertFalse(freeBlocked)
        XCTAssertEqual(client.purchaseCalls, 0)
        XCTAssertEqual(viewModel.errorMessage, PaywallClientError.productUnavailable.localizedDescription)

        viewModel.selectTier(.proMonthly)
        client.purchaseOutcome = .pending
        _ = await viewModel.purchaseSelectedPlan(profile: profile, context: container.mainContext)
        XCTAssertNotNil(viewModel.statusMessage)

        client.purchaseOutcome = .userCancelled
        let cancelled = await viewModel.purchaseSelectedPlan(profile: profile, context: container.mainContext)
        XCTAssertFalse(cancelled)
        XCTAssertNil(viewModel.statusMessage)
        XCTAssertNil(viewModel.errorMessage)

        client.purchaseError = GenericStoreError(message: "Generic store failure")
        let genericFailed = await viewModel.purchaseSelectedPlan(profile: profile, context: container.mainContext)
        XCTAssertFalse(genericFailed)
        XCTAssertEqual(viewModel.errorMessage, "Generic store failure")

        client.purchaseError = nil
        client.purchaseOutcome = .purchased(.proLifetime)
        let upgraded = await viewModel.purchaseSelectedPlan(profile: profile, context: container.mainContext)
        XCTAssertTrue(upgraded)
        XCTAssertEqual(viewModel.activeTier, .proLifetime)
        XCTAssertEqual(viewModel.selectedTier, .proLifetime)
        XCTAssertEqual(viewModel.statusMessage, "Welcome to Tiimo Pro (Pro Lifetime)!")
        XCTAssertEqual(profile.subscriptionTier, .proLifetime)

        let nilProfilePurchase = await viewModel.purchaseSelectedPlan(profile: nil, context: nil)
        XCTAssertTrue(nilProfilePurchase)

        client.restoreTier = .free
        let freeRestore = await viewModel.restorePurchases(profile: profile, context: container.mainContext)
        XCTAssertFalse(freeRestore)
        XCTAssertNil(viewModel.statusMessage)
        XCTAssertEqual(
            viewModel.errorMessage,
            PaywallClientError.restoreFoundNoEntitlements.localizedDescription
        )

        client.restoreError = GenericStoreError(message: "Restore network error")
        let genericRestoreErr = await viewModel.restorePurchases(profile: profile, context: container.mainContext)
        XCTAssertFalse(genericRestoreErr)
        XCTAssertEqual(viewModel.errorMessage, "Restore network error")

        client.restoreError = nil
        client.restoreTier = .proMonthly
        let nilProfileRestore = await viewModel.restorePurchases(profile: nil, context: nil)
        XCTAssertTrue(nilProfileRestore)
        XCTAssertEqual(viewModel.activeTier, .proMonthly)
        XCTAssertEqual(viewModel.statusMessage, "Restored Pro Monthly.")
    }

    @MainActor
    func testIsProcessingReentrancyGuardsForPurchaseAndRestore() async {
        let client = GatedPaywallClient()
        let viewModel = PaywallViewModel(client: client)

        let firstPurchase = Task { @MainActor in
            await viewModel.purchaseSelectedPlan(profile: nil, context: nil)
        }
        await client.waitUntilPurchaseEntered()

        XCTAssertTrue(viewModel.isProcessing)
        XCTAssertEqual(viewModel.primaryButtonTitle, "Processing...")
        let concurrentPurchase = await viewModel.purchaseSelectedPlan(profile: nil, context: nil)
        let concurrentRestore = await viewModel.restorePurchases(profile: nil, context: nil)
        XCTAssertFalse(concurrentPurchase)
        XCTAssertFalse(concurrentRestore)
        let purchaseCallsDuringFlight = await client.purchaseCallCount
        let restoreCallsDuringFlight = await client.restoreCallCount
        XCTAssertEqual(purchaseCallsDuringFlight, 1)
        XCTAssertEqual(restoreCallsDuringFlight, 0)

        await client.resumePurchase(with: .purchased(.proAnnual))
        let firstOutcome = await firstPurchase.value
        XCTAssertTrue(firstOutcome)
        XCTAssertFalse(viewModel.isProcessing)
        XCTAssertEqual(viewModel.activeTier, .proAnnual)

        let firstRestore = Task { @MainActor in
            await viewModel.restorePurchases(profile: nil, context: nil)
        }
        await client.waitUntilRestoreEntered()

        XCTAssertTrue(viewModel.isProcessing)
        let secondRestore = await viewModel.restorePurchases(profile: nil, context: nil)
        let blockedPurchase = await viewModel.purchaseSelectedPlan(profile: nil, context: nil)
        XCTAssertFalse(secondRestore)
        XCTAssertFalse(blockedPurchase)
        let restoreCallsAfterGuard = await client.restoreCallCount
        let purchaseCallsAfterGuard = await client.purchaseCallCount
        XCTAssertEqual(restoreCallsAfterGuard, 1)
        XCTAssertEqual(purchaseCallsAfterGuard, 1)

        await client.resumeRestore(with: .proLifetime)
        let restoreOutcome = await firstRestore.value
        XCTAssertTrue(restoreOutcome)
        XCTAssertFalse(viewModel.isProcessing)
        XCTAssertEqual(viewModel.activeTier, .proLifetime)
    }
}
