import Foundation
import RevenueCat
import StoreKit

/// A Spark pack as the store shows it (docs/19-screens.md S41).
nonisolated struct SparkPack: Identifiable, Equatable, Sendable {
    /// The product id.
    let id: String
    let sparks: Int
    /// The localized price, from the App Store.
    let displayPrice: String
}

nonisolated enum SparkPackPurchaseResult: Equatable, Sendable {
    case purchased
    case cancelled
    /// Ask to Buy: the purchase waits for approval.
    case pending
}

/// Loads and buys Spark packs. The app never credits Sparks: the backend does, from
/// RevenueCat's webhook. Tests pass a stub.
nonisolated protocol SparkPackSeller: Sendable {
    func loadPacks() async throws -> [SparkPack]
    func buy(_ productID: String) async throws -> SparkPackPurchaseResult
}

nonisolated enum SparkPackError: Error, Equatable {
    case noProducts
    case unknownProduct
}

/// Through RevenueCat when it is configured (so the webhook sees the purchase), plain
/// StoreKit otherwise (local testing with `Products.storekit`: nothing is credited then).
nonisolated struct StoreSparkPackSeller: SparkPackSeller {
    let usesRevenueCat: Bool

    func loadPacks() async throws -> [SparkPack] {
        let packs: [SparkPack]
        if usesRevenueCat {
            let products = await Purchases.shared.products(StoreCatalog.sparkPackIDs)
            packs = products.compactMap { product in
                StoreCatalog.sparks(forPack: product.productIdentifier).map {
                    SparkPack(id: product.productIdentifier, sparks: $0, displayPrice: product.localizedPriceString)
                }
            }
        } else {
            let products = try await Product.products(for: StoreCatalog.sparkPackIDs)
            packs = products.compactMap { product in
                StoreCatalog.sparks(forPack: product.id).map {
                    SparkPack(id: product.id, sparks: $0, displayPrice: product.displayPrice)
                }
            }
        }
        guard !packs.isEmpty else { throw SparkPackError.noProducts }
        return packs.sorted { $0.sparks < $1.sparks }
    }

    func buy(_ productID: String) async throws -> SparkPackPurchaseResult {
        if usesRevenueCat {
            guard let product = await Purchases.shared.products([productID]).first else {
                throw SparkPackError.unknownProduct
            }
            do {
                let result = try await Purchases.shared.purchase(product: product)
                return result.userCancelled ? .cancelled : .purchased
            } catch let error as RevenueCat.ErrorCode where error == .paymentPendingError {
                return .pending
            } catch let error as RevenueCat.ErrorCode where error == .purchaseCancelledError {
                return .cancelled
            }
        }
        guard let product = try await Product.products(for: [productID]).first else {
            throw SparkPackError.unknownProduct
        }
        switch try await product.purchase() {
        case .success(let verification):
            if case .verified(let transaction) = verification {
                await transaction.finish()
                return .purchased
            }
            throw SparkPackError.unknownProduct
        case .userCancelled:
            return .cancelled
        case .pending:
            return .pending
        @unknown default:
            return .cancelled
        }
    }
}
