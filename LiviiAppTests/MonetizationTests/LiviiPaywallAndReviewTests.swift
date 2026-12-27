import Foundation
import SwiftData
import XCTest

@testable import LiviiApp

private final class StubStoreClient: LiviiStoreKitClient, @unchecked Sendable {
    var outcome: LiviiPurchaseOutcome = .purchased(.launchWeek)

    func fetchProducts(for ids: [LiviiProductID]) async throws -> [LiviiStoreProduct] {
        _ = ids
        return []
    }

    func purchase(_ productID: LiviiProductID) async throws -> LiviiPurchaseOutcome {
        _ = productID
        return outcome
    }

    func currentVerifiedEntitlementIDs() async -> Set<String> { [] }
    func syncPurchases() async throws {}
    func observeTransactionUpdates(_ onUpdate: @escaping @Sendable (Set<String>) -> Void) -> Task<Void, Never> {
        _ = onUpdate
        return Task {}
    }
}

@MainActor
private final class SpyReviewRequester: LiviiReviewRequester {
    private(set) var requestCount = 0

    func requestReview() {
        requestCount += 1
    }
}

@MainActor
final class LiviiPaywallAndReviewTests: XCTestCase {
    private var suiteName: String = ""
    private var defaults: UserDefaults = .standard

    override func setUp() {
        super.setUp()
        suiteName = "com.livii.tests.paywall.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName) ?? .standard
        defaults.removePersistentDomain(forName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    func testFourFreeRealTurnsAllowedThenFifthOpensPaywallUntilUnlocked() async {
        let store = LiviiEntitlementStore(userDefaults: defaults)
        let client = StubStoreClient()
        let storeManager = LiviiStoreManager(client: client, persistence: store)
        let viewModel = AICompanionViewModel(storeManager: storeManager)

        for turn in 1...4 {
            viewModel.draftText = "Plan task \(turn)"
            viewModel.sendDraft(existingTasks: [])
            XCTAssertFalse(viewModel.isShowingPaywall, "Turn \(turn) should stay free")
            XCTAssertEqual(storeManager.freeTurnsUsed, turn)
        }

        XCTAssertEqual(storeManager.remainingFreeTurns, 0)
        XCTAssertTrue(storeManager.requiresPaywallForNextTurn)

        let messageCountBeforeFifth = viewModel.messages.count
        viewModel.draftText = "Fifth turn should open paywall"
        viewModel.sendDraft(existingTasks: [])

        XCTAssertTrue(viewModel.isShowingPaywall)
        XCTAssertEqual(viewModel.messages.count, messageCountBeforeFifth)

        // Purchasing unlocks turn 5 immediately
        _ = await storeManager.purchase(.launchWeek)
        viewModel.isShowingPaywall = false
        viewModel.draftText = "Fifth turn after lifetime unlock"
        viewModel.sendDraft(existingTasks: [])

        XCTAssertFalse(viewModel.isShowingPaywall)
        XCTAssertGreaterThan(viewModel.messages.count, messageCountBeforeFifth)
    }

    func testFirstCompletedActionPlanTriggersReviewStrictlyOnce() throws {
        let store = LiviiEntitlementStore(userDefaults: defaults)
        let spy = SpyReviewRequester()
        let reviewManager = LiviiReviewPromptManager(persistence: store, requester: spy)
        let viewModel = AICompanionViewModel(reviewPromptManager: reviewManager)

        let container = try LiviiModelContainerFactory.makeContainer(inMemory: true)
        let context = ModelContext(container)

        viewModel.draftText = "Plan my deep work morning and email follow-up"
        viewModel.sendDraft(existingTasks: [])

        guard let planMessage = viewModel.messages.last(where: { !$0.proposals.isEmpty }) else {
            XCTFail("Expected proposed action plan tasks")
            return
        }

        let added = viewModel.acceptAllProposals(in: planMessage.id, in: context)
        XCTAssertGreaterThan(added, 0)
        XCTAssertEqual(spy.requestCount, 1)
        XCTAssertTrue(reviewManager.hasRequestedFirstPlanReview)

        // Second plan completion must NOT re-trigger review
        viewModel.draftText = "Plan afternoon workout and groceries"
        viewModel.sendDraft(existingTasks: [])
        if let secondMessage = viewModel.messages.last(where: { !$0.proposals.isEmpty }) {
            _ = viewModel.acceptAllProposals(in: secondMessage.id, in: context)
        }
        XCTAssertEqual(spy.requestCount, 1)

        // Persisted flag prevents re-triggering on future app launches
        let relaunchedSpy = SpyReviewRequester()
        let relaunchedReview = LiviiReviewPromptManager(persistence: store, requester: relaunchedSpy)
        XCTAssertFalse(relaunchedReview.recordCompletedActionPlan())
        XCTAssertEqual(relaunchedSpy.requestCount, 0)
    }

    func testPaywallViewAndProductMetadataNeverMentionGemma() {
        let allStrings = LiviiProductID.allCases.flatMap {
            [$0.badgeTitle, $0.fallbackTitle, $0.subtitle]
        }
        for text in allStrings {
            XCTAssertFalse(text.localizedCaseInsensitiveContains("gemma"))
            XCTAssertFalse(text.contains("$"))
        }
    }
}
