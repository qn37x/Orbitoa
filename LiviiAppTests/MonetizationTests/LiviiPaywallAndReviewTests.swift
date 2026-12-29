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

private final class MutableClock: @unchecked Sendable {
    var now: Date

    init(_ start: Date) {
        self.now = start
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

    func testSevenDayUnlimitedTrialThenPaywallAndLimitedModeUntilUnlocked() async {
        let start = Date(timeIntervalSince1970: 1_770_000_000)
        let clock = MutableClock(start)
        let store = LiviiEntitlementStore(userDefaults: defaults)
        let client = StubStoreClient()
        let storeManager = LiviiStoreManager(
            client: client,
            persistence: store,
            nowProvider: { clock.now }
        )
        storeManager.startFreeTrialIfNeeded()
        let viewModel = AICompanionViewModel(storeManager: storeManager)

        XCTAssertTrue(storeManager.isInFreeTrial)
        XCTAssertFalse(storeManager.hasTrialExpired)
        XCTAssertFalse(storeManager.isLimitedModeActive)
        XCTAssertEqual(storeManager.trialDaysRemaining, 7)

        // Unlimited turns during the 7-day free trial (more than 4 turns allowed)
        for turn in 1...6 {
            viewModel.draftText = "Plan task \(turn)"
            viewModel.sendDraft(existingTasks: [])
            XCTAssertFalse(viewModel.isShowingPaywall, "Turn \(turn) should stay unlimited during 7-day trial")
        }
        XCTAssertFalse(storeManager.requiresPaywallForNextTurn)

        // Advance clock past 7 days: trial expires, limited mode activates, paywall triggers
        clock.now = start.addingTimeInterval(7 * 24 * 60 * 60 + 60)
        XCTAssertFalse(storeManager.isInFreeTrial)
        XCTAssertTrue(storeManager.hasTrialExpired)
        XCTAssertTrue(storeManager.isLimitedModeActive)
        XCTAssertTrue(storeManager.requiresPaywallForNextTurn)
        XCTAssertTrue(storeManager.shouldAutoPresentExpiredPaywall)
        XCTAssertEqual(storeManager.trialDaysRemaining, 0)

        let messageCountBeforeExpiredTurn = viewModel.messages.count
        viewModel.draftText = "Turn after 7-day trial expired"
        viewModel.sendDraft(existingTasks: [])

        XCTAssertTrue(viewModel.isShowingPaywall)
        XCTAssertEqual(viewModel.messages.count, messageCountBeforeExpiredTurn)

        // Purchasing Lifetime unlocks immediately
        _ = await storeManager.purchase(.launchWeek)
        viewModel.isShowingPaywall = false
        XCTAssertFalse(storeManager.isLimitedModeActive)
        XCTAssertTrue(storeManager.hasFullAccess)

        viewModel.draftText = "Turn after lifetime unlock"
        viewModel.sendDraft(existingTasks: [])

        XCTAssertFalse(viewModel.isShowingPaywall)
        XCTAssertGreaterThan(viewModel.messages.count, messageCountBeforeExpiredTurn)
    }

    func testExpiredTrialAutoPresentsPaywallOnceAndAllowsLimitedModeAfterDismiss() {
        let start = Date(timeIntervalSince1970: 1_770_000_000)
        let clock = MutableClock(start)
        let store = LiviiEntitlementStore(userDefaults: defaults)
        let storeManager = LiviiStoreManager(
            client: StubStoreClient(),
            persistence: store,
            nowProvider: { clock.now }
        )
        let coordinator = LiviiRootCoordinator(storeManager: storeManager)
        coordinator.completeOnboardingFlow()

        XCTAssertFalse(coordinator.isShowingPaywall)
        coordinator.evaluateTrialPaywallIfNeeded()
        XCTAssertFalse(coordinator.isShowingPaywall)

        // Move past 7 days -> paywall auto-presents once
        clock.now = start.addingTimeInterval(7 * 24 * 60 * 60 + 1)
        coordinator.evaluateTrialPaywallIfNeeded()
        XCTAssertTrue(coordinator.isShowingPaywall)
        XCTAssertTrue(storeManager.hasShownTrialExpiredPaywall)

        // Dismissing lets the user continue in limited mode without re-prompting on next activation
        coordinator.isShowingPaywall = false
        coordinator.evaluateTrialPaywallIfNeeded()
        XCTAssertFalse(coordinator.isShowingPaywall)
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
