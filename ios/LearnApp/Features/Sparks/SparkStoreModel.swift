import Foundation
import Observation

/// State for the Spark store (docs/19-screens.md S41): loading packs, buying one, and
/// waiting for the backend to credit it.
///
/// After a purchase the backend credits the pack when RevenueCat's webhook arrives, so the
/// model polls `GET /sparks` every 2 seconds, up to 30 seconds, until the balance rises.
@Observable
final class SparkStoreModel {
    enum Phase: Equatable {
        case loading
        case failed
        case ready
    }

    enum Delivery: Equatable {
        case idle
        /// "Adding your Sparks..."
        case adding
        /// The balance rose to this.
        case added(balance: Int)
        /// Not credited within 30 seconds: "on the way".
        case delayed
    }

    enum Alert: Equatable {
        case failed
        case pending
    }

    static let pollInterval: Duration = .seconds(2)
    static let pollAttempts = 15

    private(set) var phase: Phase = .loading
    private(set) var packs: [SparkPack] = []
    private(set) var purchasingID: String?
    private(set) var delivery: Delivery = .idle
    var alert: Alert?

    @ObservationIgnored private let seller: any SparkPackSeller
    @ObservationIgnored private let sparks: SparksStore?
    @ObservationIgnored private let sleep: (Duration) async -> Void

    init(
        seller: any SparkPackSeller,
        sparks: SparksStore?,
        sleep: @escaping (Duration) async -> Void = { try? await Task.sleep(for: $0) }
    ) {
        self.seller = seller
        self.sparks = sparks
        self.sleep = sleep
    }

    var isPurchasing: Bool { purchasingID != nil }

    func load() async {
        phase = .loading
        do {
            packs = try await seller.loadPacks()
            phase = .ready
        } catch {
            phase = .failed
        }
    }

    func buy(_ pack: SparkPack) async {
        guard purchasingID == nil else { return }
        purchasingID = pack.id
        defer { purchasingID = nil }
        // The balance to beat, read fresh so a stale cache can't end the wait early.
        let before = await sparks?.syncBalance() ?? sparks?.balance ?? 0
        let result: SparkPackPurchaseResult
        do {
            result = try await seller.buy(pack.id)
        } catch {
            alert = .failed
            return
        }
        switch result {
        case .cancelled:
            return
        case .pending:
            alert = .pending
            return
        case .purchased:
            await waitForCredit(above: before)
        }
    }

    private func waitForCredit(above before: Int) async {
        delivery = .adding
        guard let sparks else {
            delivery = .delayed
            return
        }
        for _ in 0..<Self.pollAttempts {
            await sleep(Self.pollInterval)
            if let balance = await sparks.syncBalance(), balance > before {
                delivery = .added(balance: balance)
                return
            }
        }
        delivery = .delayed
    }
}
