import Foundation
import StoreKit

/// Abstraction over StoreKit 2 enabling deterministic unit tests without external dependencies.
public protocol LiviiStoreKitClient: Sendable {
    func fetchProducts(for ids: [LiviiProductID]) async throws -> [LiviiStoreProduct]
    func purchase(_ productID: LiviiProductID) async throws -> LiviiPurchaseOutcome
    func currentVerifiedEntitlementIDs() async -> Set<String>
    func syncPurchases() async throws
    func observeTransactionUpdates(
        _ onUpdate: @escaping @Sendable (Set<String>) -> Void
    ) -> Task<Void, Never>
}

/// Production StoreKit 2 client handling product loading, JWS verification, restore, and updates.
public final class LiveStoreKitClient: LiviiStoreKitClient, @unchecked Sendable {
    private let validProductIDs: Set<String>

    public init(validProductIDs: Set<String> = Set(LiviiProductID.allCases.map(\.rawValue))) {
        self.validProductIDs = validProductIDs
    }

    public func fetchProducts(for ids: [LiviiProductID]) async throws -> [LiviiStoreProduct] {
        let rawIDs = ids.map(\.rawValue)
        let storeProducts = try await Product.products(for: rawIDs)
        let mapped: [LiviiStoreProduct] = storeProducts.compactMap { product in
            guard let id = LiviiProductID(rawValue: product.id) else { return nil }
            return LiviiStoreProduct(
                id: id,
                displayName: product.displayName,
                description: product.description,
                displayPrice: product.displayPrice,
                price: product.price
            )
        }
        return ids.compactMap { targetID in
            mapped.first { $0.id == targetID }
        }
    }

    public func purchase(_ productID: LiviiProductID) async throws -> LiviiPurchaseOutcome {
        let products = try await Product.products(for: [productID.rawValue])
        guard let product = products.first else {
            return .failed("This option isn't available right now. Please try again shortly.")
        }

        let result = try await product.purchase()
        switch result {
        case .success(let verification):
            return await handleVerification(verification, fallbackProductID: productID)
        case .userCancelled:
            return .userCancelled
        case .pending:
            return .pending
        @unknown default:
            return .failed("Purchase could not be completed. Please try again.")
        }
    }

    public func currentVerifiedEntitlementIDs() async -> Set<String> {
        var unlocked: Set<String> = []
        for await entitlement in Transaction.currentEntitlements {
            guard case .verified(let transaction) = entitlement else { continue }
            guard transaction.revocationDate == nil else { continue }
            if validProductIDs.contains(transaction.productID) {
                unlocked.insert(transaction.productID)
            }
        }
        return unlocked
    }

    public func syncPurchases() async throws {
        try await AppStore.sync()
    }

    public func observeTransactionUpdates(
        _ onUpdate: @escaping @Sendable (Set<String>) -> Void
    ) -> Task<Void, Never> {
        Task.detached(priority: .utility) { [weak self] in
            for await update in Transaction.updates {
                guard let self else { break }
                if case .verified(let transaction) = update {
                    await transaction.finish()
                    let current = await self.currentVerifiedEntitlementIDs()
                    onUpdate(current)
                }
            }
        }
    }

    private func handleVerification(
        _ verification: VerificationResult<Transaction>,
        fallbackProductID: LiviiProductID
    ) async -> LiviiPurchaseOutcome {
        switch verification {
        case .verified(let transaction):
            await transaction.finish()
            let resolvedID = LiviiProductID(rawValue: transaction.productID) ?? fallbackProductID
            return .purchased(resolvedID)
        case .unverified(_, let error):
            return .unverified(error.localizedDescription)
        }
    }
}
