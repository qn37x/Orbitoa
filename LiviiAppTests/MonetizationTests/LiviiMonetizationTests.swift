import Foundation
import XCTest

@testable import LiviiApp

private final class MockStoreKitClient: LiviiStoreKitClient, @unchecked Sendable {
    var productsToReturn: [LiviiStoreProduct] = [
        LiviiStoreProduct(
            id: .launchWeek,
            displayName: "Launch Week Lifetime",
            description: "Launch Week unlock for Livii",
            displayPrice: "$29.99",
            price: Decimal(string: "29.99") ?? 29.99
        ),
        LiviiStoreProduct(
            id: .foundingLifetime,
            displayName: "Founding Lifetime",
            description: "Founding unlock for Livii",
            displayPrice: "$49.99",
            price: Decimal(string: "49.99") ?? 49.99
        ),
        LiviiStoreProduct(
            id: .founderSupporter,
            displayName: "Founder / Supporter",
            description: "Supporter unlock for Livii",
            displayPrice: "$99.99",
            price: Decimal(string: "99.99") ?? 99.99
        )
    ]
    var fetchError: Error?
    var purchaseOutcome: LiviiPurchaseOutcome = .purchased(.launchWeek)
    var purchaseError: Error?
    var verifiedEntitlements: Set<String> = []
    var syncError: Error?
    private(set) var syncCallCount = 0

    func fetchProducts(for ids: [LiviiProductID]) async throws -> [LiviiStoreProduct] {
        if let fetchError { throw fetchError }
        return ids.compactMap { target in productsToReturn.first { $0.id == target } }
    }

    func purchase(_ productID: LiviiProductID) async throws -> LiviiPurchaseOutcome {
        if let purchaseError { throw purchaseError }
        return purchaseOutcome
    }

    func currentVerifiedEntitlementIDs() async -> Set<String> {
        verifiedEntitlements
    }

    func syncPurchases() async throws {
        syncCallCount += 1
        if let syncError { throw syncError }
    }

    func observeTransactionUpdates(
        _ onUpdate: @escaping @Sendable (Set<String>) -> Void
    ) -> Task<Void, Never> {
        _ = onUpdate
        return Task {}
    }
}

@MainActor
final class LiviiMonetizationTests: XCTestCase {
    private var suiteName: String = ""
    private var defaults: UserDefaults = .standard

    override func setUp() {
        super.setUp()
        suiteName = "com.livii.tests.monetization.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName) ?? .standard
        defaults.removePersistentDomain(forName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    func testLaunchPhaseDisplaysLaunchWeekAndSupporterWithDisplayPrices() async {
        let client = MockStoreKitClient()
        let store = LiviiEntitlementStore(userDefaults: defaults)
        let manager = LiviiStoreManager(client: client, persistence: store, activePhase: .launchWeek)

        await manager.loadProducts()

        XCTAssertEqual(manager.activePaywallProducts.map(\.id), [.launchWeek, .founderSupporter])
        XCTAssertEqual(manager.activePaywallProducts.map(\.displayPrice), ["$29.99", "$99.99"])

        manager.activePhase = .foundingWindow
        XCTAssertEqual(manager.activePaywallProducts.map(\.id), [.foundingLifetime, .founderSupporter])
        XCTAssertEqual(manager.activePaywallProducts.map(\.displayPrice), ["$49.99", "$99.99"])
    }

    func testVerifiedPurchaseUnlocksLifetimeAndPersistsOffline() async {
        let client = MockStoreKitClient()
        client.purchaseOutcome = .purchased(.launchWeek)
        let store = LiviiEntitlementStore(userDefaults: defaults)
        let manager = LiviiStoreManager(client: client, persistence: store)

        let outcome = await manager.purchase(.launchWeek)

        XCTAssertEqual(outcome, .purchased(.launchWeek))
        XCTAssertTrue(manager.hasLifetimeAccess)
        XCTAssertTrue(manager.purchasedProductIDs.contains(LiviiProductID.launchWeek.rawValue))
        XCTAssertNil(manager.errorMessage)

        // Simulate cold relaunch in Airplane Mode (network errors on fetch)
        let offlineClient = MockStoreKitClient()
        offlineClient.fetchError = URLError(.notConnectedToInternet)
        let relaunched = LiviiStoreManager(client: offlineClient, persistence: store)
        XCTAssertTrue(relaunched.hasLifetimeAccess)

        await relaunched.loadProducts()
        XCTAssertTrue(relaunched.isOffline)
        XCTAssertTrue(relaunched.hasLifetimeAccess)
        XCTAssertTrue(relaunched.canStartRealTurn())
    }

    func testUserCancelledAndUnverifiedPurchasesDoNotUnlock() async {
        let client = MockStoreKitClient()
        let store = LiviiEntitlementStore(userDefaults: defaults)
        let manager = LiviiStoreManager(client: client, persistence: store)

        client.purchaseOutcome = .userCancelled
        let cancelled = await manager.purchase(.founderSupporter)
        XCTAssertEqual(cancelled, .userCancelled)
        XCTAssertFalse(manager.hasLifetimeAccess)
        XCTAssertNil(manager.errorMessage)

        client.purchaseOutcome = .unverified("Invalid signature")
        let unverified = await manager.purchase(.founderSupporter)
        XCTAssertEqual(unverified, .unverified("Invalid signature"))
        XCTAssertFalse(manager.hasLifetimeAccess)
        XCTAssertNotNil(manager.errorMessage)
    }

    func testRestorePurchasesSyncsVerifiedEntitlementsAndHandlesOfflineGracefully() async {
        let client = MockStoreKitClient()
        client.verifiedEntitlements = [LiviiProductID.founderSupporter.rawValue]
        let store = LiviiEntitlementStore(userDefaults: defaults)
        let manager = LiviiStoreManager(client: client, persistence: store)

        let restored = await manager.restorePurchases()

        XCTAssertTrue(restored)
        XCTAssertEqual(client.syncCallCount, 1)
        XCTAssertTrue(manager.hasLifetimeAccess)
        XCTAssertTrue(store.loadEntitlement().hasLifetimeAccess)

        // Offline restore attempt must preserve already-unlocked lifetime access
        client.syncError = URLError(.notConnectedToInternet)
        let offlineRestore = await manager.restorePurchases()
        XCTAssertTrue(offlineRestore)
        XCTAssertTrue(manager.hasLifetimeAccess)
        XCTAssertTrue(manager.isOffline)
    }

    func testRestorePurchasesWithNoEntitlementsReportsCalmStatus() async {
        let client = MockStoreKitClient()
        client.verifiedEntitlements = []
        let store = LiviiEntitlementStore(userDefaults: defaults)
        let manager = LiviiStoreManager(client: client, persistence: store)

        let restored = await manager.restorePurchases()

        XCTAssertFalse(restored)
        XCTAssertFalse(manager.hasLifetimeAccess)
        XCTAssertNotNil(manager.statusMessage)
    }
}
