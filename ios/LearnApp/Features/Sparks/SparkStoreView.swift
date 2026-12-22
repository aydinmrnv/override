import Brand
import DesignSystem
import Models
import SwiftUI

/// S41 Spark store (docs/19-screens.md): balance, allowance, what costs Sparks, and the
/// three packs. Present as a large sheet. Entry: the Sparks pill, `OutOfSparksSheet`.
///
/// The backend credits a pack from RevenueCat's webhook, so after a purchase the store
/// polls the balance (see `SparkStoreModel`).
struct SparkStoreView: View {
    /// Tests and previews pass a stub seller; the app uses the store's.
    var seller: (any SparkPackSeller)?

    @Environment(PurchaseService.self) private var purchases: PurchaseService?
    @Environment(SparksStore.self) private var sparks: SparksStore?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var model: SparkStoreModel?
    @State private var showsPaywall = false

    /// The paid monthly grant (docs/08-monetization.md).
    static let monthlySparks = 1_500

    private var isPaid: Bool { purchases?.isPaid ?? false }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.md) {
                    balance
                    allowanceLine
                    costs
                    packList
                    Text("Bought \(Brand.currencyName) never expire.")
                        .font(LearnFont.footnote)
                        .foregroundStyle(LearnColor.textSecondary)
                    if !isPaid, purchases != nil {
                        SecondaryButton("Get \(Self.monthlySparks.formatted()) \(Brand.currencyName) a month with \(Brand.appName) \(Brand.paidPlanName)") {
                            showsPaywall = true
                        }
                    }
                }
                .padding(Spacing.screen)
            }
            .background(LearnColor.background)
            .navigationTitle(Text(Brand.currencyName))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        // The balance may be old, or not known at all after a first launch offline.
        .task { await sparks?.refresh() }
        .task {
            if model == nil {
                let seller = seller ?? StoreSparkPackSeller(usesRevenueCat: purchases?.backend == .revenueCat)
                model = SparkStoreModel(seller: seller, sparks: sparks)
            }
            await model?.load()
        }
        .fullScreenCover(isPresented: $showsPaywall) {
            PaywallScreen(trigger: .sparks)
        }
        .alert(alertTitle, isPresented: alertBinding) {
            Button("OK", role: .cancel) {}
        }
    }

    private var balance: some View {
        Label {
            balanceText
                .font(LearnFont.largeTitle)
                .foregroundStyle(LearnColor.textPrimary)
        } icon: {
            Image(systemName: "bolt.fill")
                .font(LearnFont.largeTitle)
                .foregroundStyle(LearnColor.accent)
                .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    /// An unknown balance never reads as 0, which would look used up.
    private var balanceText: Text {
        if let amount = sparks?.balance {
            Text("\(amount.formatted()) \(Brand.currencyName(for: amount))")
        } else {
            Text("- \(Brand.currencyName)")
                .accessibilityLabel(Text("Balance unavailable"))
        }
    }

    private var allowanceLine: some View {
        Group {
            if isPaid {
                Text("\(Self.monthlySparks.formatted()) \(Brand.currencyName) every month. Unused ones roll over for a month.")
            } else {
                Text("You get 10 free \(Brand.currencyName) every day.")
            }
        }
        .font(LearnFont.body)
        .foregroundStyle(LearnColor.textSecondary)
    }

    private var costs: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text("What costs \(Brand.currencyName)")
                .font(LearnFont.headline)
                .foregroundStyle(LearnColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
            costRow(Text("Prompt Duel"))
            costRow(Text("Teach It Back"))
            costRow(Text("Explain a made-up claim"))
        }
    }

    private func costRow(_ name: Text) -> some View {
        let isStacked = dynamicTypeSize.isAccessibilitySize
        let layout = isStacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            : AnyLayout(HStackLayout())
        return layout {
            name
            if !isStacked { Spacer() }
            Text("1 \(Brand.currencyNameSingular)")
        }
        .font(LearnFont.body)
        .foregroundStyle(LearnColor.textSecondary)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var packList: some View {
        VStack(spacing: Spacing.sm) {
            switch model?.phase ?? .loading {
            case .loading:
                ForEach(0..<3, id: \.self) { _ in SparkPackSkeletonRow() }
            case .failed:
                VStack(spacing: Spacing.sm) {
                    PlaceholderContent(
                        systemImage: "wifi.exclamationmark",
                        title: Text("Packs couldn't load"),
                        message: Text("Check your connection and try again.")
                    )
                    SecondaryButton("Try again") { Task { await model?.load() } }
                }
            case .ready:
                ForEach(model?.packs ?? []) { pack in
                    SparkPackRow(
                        pack: pack,
                        isPurchasing: model?.purchasingID == pack.id,
                        isDisabled: model?.isPurchasing ?? true
                    ) {
                        Task { await model?.buy(pack) }
                    }
                }
            }
            deliveryLine
        }
    }

    @ViewBuilder
    private var deliveryLine: some View {
        switch model?.delivery ?? .idle {
        case .idle:
            EmptyView()
        case .adding:
            Label { Text("Adding your \(Brand.currencyName)...") } icon: { ProgressView() }
                .font(LearnFont.callout)
                .foregroundStyle(LearnColor.textSecondary)
        case .added:
            Label { Text("Your \(Brand.currencyName) are here.") } icon: {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(LearnColor.success)
            }
            .font(LearnFont.callout)
            .foregroundStyle(LearnColor.textPrimary)
        case .delayed:
            Text("Your \(Brand.currencyName) are on the way. They'll appear shortly.")
                .font(LearnFont.callout)
                .foregroundStyle(LearnColor.textSecondary)
        }
    }

    private var alertTitle: Text {
        switch model?.alert {
        case .pending: Text("Waiting for approval. We'll add your \(Brand.currencyName) as soon as it's approved.")
        default: Text("The purchase didn't go through. You weren't charged.")
        }
    }

    private var alertBinding: Binding<Bool> {
        Binding(
            get: { model?.alert != nil },
            set: { if !$0 { model?.alert = nil } }
        )
    }
}

/// Packs for previews and UI tests.
nonisolated struct SparkStorePreviewSeller: SparkPackSeller {
    var fails = false

    func loadPacks() async throws -> [SparkPack] {
        if fails { throw SparkPackError.noProducts }
        return [
            SparkPack(id: "one.nullstack.learn.sparks.150", sparks: 150, displayPrice: "$0.99"),
            SparkPack(id: "one.nullstack.learn.sparks.500", sparks: 500, displayPrice: "$2.99"),
            SparkPack(id: "one.nullstack.learn.sparks.1500", sparks: 1_500, displayPrice: "$6.99"),
        ]
    }

    func buy(_ productID: String) async throws -> SparkPackPurchaseResult { .purchased }
}

#Preview("Light, free") {
    SparkStoreView(seller: SparkStorePreviewSeller())
        .environment(PurchaseService())
        .environment(SparksStore(defaults: UserDefaults(suiteName: "preview.sparkstore") ?? .standard))
}

#Preview("Dark, failed") {
    SparkStoreView(seller: SparkStorePreviewSeller(fails: true))
        .preferredColorScheme(.dark)
}

#Preview("Largest Dynamic Type") {
    SparkStoreView(seller: SparkStorePreviewSeller())
        .environment(PurchaseService())
        .dynamicTypeSize(.accessibility5)
}
