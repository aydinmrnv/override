import Foundation
import Models
import Testing
@testable import LearnApp

private let allowance = SparkAllowance(kind: .daily, amount: 10, period: "2026-12-20", claimed: true)

private func freshDefaults() -> UserDefaults {
    let name = "sparkstore.tests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: name)!
    defaults.removePersistentDomain(forName: name)
    return defaults
}

/// Returns the balances in order, then repeats the last one.
nonisolated private final class ScriptedSparksAPI: SparksAPI, @unchecked Sendable {
    private var balances: [Int]
    private(set) var fetches = 0

    init(balances: [Int]) {
        self.balances = balances
    }

    func fetchSparks() async throws -> SparksSummary {
        fetches += 1
        let balance = balances.count > 1 ? balances.removeFirst() : balances[0]
        return SparksSummary(balance: balance, allowance: allowance)
    }

    func claimDaily() async throws -> SparkClaim {
        throw URLError(.notConnectedToInternet)
    }
}

nonisolated private final class StubSeller: SparkPackSeller, @unchecked Sendable {
    var packs: [SparkPack]?
    var result: Result<SparkPackPurchaseResult, SparkPackError> = .success(.purchased)
    private(set) var bought: [String] = []

    init(packs: [SparkPack]?) {
        self.packs = packs
    }

    func loadPacks() async throws -> [SparkPack] {
        guard let packs else { throw SparkPackError.noProducts }
        return packs
    }

    func buy(_ productID: String) async throws -> SparkPackPurchaseResult {
        bought.append(productID)
        return try result.get()
    }
}

private let pack500 = SparkPack(id: "one.nullstack.learn.sparks.500", sparks: 500, displayPrice: "$2.99")

@MainActor
struct SparkStoreModelTests {
    private func model(
        seller: StubSeller,
        balances: [Int]
    ) -> (SparkStoreModel, ScriptedSparksAPI) {
        let api = ScriptedSparksAPI(balances: balances)
        let sparks = SparksStore(defaults: freshDefaults(), api: api)
        return (SparkStoreModel(seller: seller, sparks: sparks, sleep: { _ in }), api)
    }

    @Test func loadsPacks() async {
        let (model, _) = model(seller: StubSeller(packs: [pack500]), balances: [0])
        await model.load()
        #expect(model.phase == .ready)
        #expect(model.packs == [pack500])
    }

    @Test func failedLoadShowsRetry() async {
        let (model, _) = model(seller: StubSeller(packs: nil), balances: [0])
        await model.load()
        #expect(model.phase == .failed)
    }

    @Test func purchaseWaitsUntilTheBalanceRises() async {
        let seller = StubSeller(packs: [pack500])
        // Baseline 20, then the webhook lands on the third poll.
        let (model, api) = model(seller: seller, balances: [20, 20, 20, 520])
        await model.buy(pack500)
        #expect(seller.bought == [pack500.id])
        #expect(model.delivery == .added(balance: 520))
        #expect(api.fetches == 4)
        #expect(!model.isPurchasing)
    }

    @Test func slowWebhookEndsAsOnTheWay() async {
        let (model, api) = model(seller: StubSeller(packs: [pack500]), balances: [20])
        await model.buy(pack500)
        #expect(model.delivery == .delayed)
        #expect(api.fetches == 1 + SparkStoreModel.pollAttempts)
    }

    @Test func cancelledPurchaseDoesNothing() async {
        let seller = StubSeller(packs: [pack500])
        seller.result = .success(.cancelled)
        let (model, _) = model(seller: seller, balances: [20])
        await model.buy(pack500)
        #expect(model.delivery == .idle)
        #expect(model.alert == nil)
    }

    @Test func pendingPurchaseShowsTheApprovalAlert() async {
        let seller = StubSeller(packs: [pack500])
        seller.result = .success(.pending)
        let (model, _) = model(seller: seller, balances: [20])
        await model.buy(pack500)
        #expect(model.alert == .pending)
        #expect(model.delivery == .idle)
    }

    @Test func failedPurchaseShowsTheFailureAlert() async {
        let seller = StubSeller(packs: [pack500])
        seller.result = .failure(.unknownProduct)
        let (model, _) = model(seller: seller, balances: [20])
        await model.buy(pack500)
        #expect(model.alert == .failed)
    }

    @Test func packSizesMatchTheCatalog() {
        #expect(StoreCatalog.sparks(forPack: "one.nullstack.learn.sparks.150") == 150)
        #expect(StoreCatalog.sparks(forPack: "one.nullstack.learn.sparks.500") == 500)
        #expect(StoreCatalog.sparks(forPack: "one.nullstack.learn.sparks.1500") == 1_500)
        #expect(StoreCatalog.sparks(forPack: "one.nullstack.learn.pro.annual") == nil)
        #expect(StoreCatalog.sparkPackIDs.count == 3)
    }
}
