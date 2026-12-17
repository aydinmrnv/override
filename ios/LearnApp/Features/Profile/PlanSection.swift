import Brand
import DesignSystem
import Models
import StoreKit
import SwiftUI

/// Profile plan card and purchase rows (docs/19-screens.md, Profile and Settings).
struct PlanSection: View {
    @Environment(PurchaseService.self) private var purchases

    @State private var showPaywall = false
    @State private var showManage = false
    @State private var isRestoring = false
    @State private var restoreMessage: LocalizedStringKey?

    var body: some View {
        Section {
            planCard
            if purchases.entitlement.plan == .subscription {
                Button("Manage subscription") { showManage = true }
                    .frame(minHeight: Size.minTouchTarget)
            }
            Button {
                Task { await restore() }
            } label: {
                HStack {
                    Text("Restore purchases")
                    Spacer()
                    if isRestoring { ProgressView() }
                }
            }
            .disabled(isRestoring)
            .frame(minHeight: Size.minTouchTarget)
        } header: {
            Text(verbatim: Brand.paidPlanName)
        }
        .listRowBackground(LearnColor.surface)
        .fullScreenCover(isPresented: $showPaywall) {
            PaywallScreen(trigger: .profile)
        }
        .manageSubscriptionsSheet(isPresented: $showManage)
        .alert(
            restoreMessage ?? "",
            isPresented: Binding(
                get: { restoreMessage != nil },
                set: { if !$0 { restoreMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) {}
        }
    }

    @ViewBuilder
    private var planCard: some View {
        let entitlement = purchases.entitlement
        VStack(alignment: .leading, spacing: Spacing.xs) {
            switch entitlement.plan {
            case .free:
                Text("\(Brand.appName) \(Brand.paidPlanName): unlimited hearts, more \(Brand.currencyName), boss levels.")
                    .font(LearnFont.body)
                    .foregroundStyle(LearnColor.textPrimary)
                PrimaryButton("See plans") { showPaywall = true }
            case .subscription:
                Text("\(Brand.appName) \(Brand.paidPlanName)")
                    .font(LearnFont.headline)
                    .foregroundStyle(LearnColor.textPrimary)
                if let expiresAt = entitlement.expiresAt {
                    Group {
                        if entitlement.isTrial {
                            Text("Free trial ends \(expiresAt, format: .dateTime.month().day())")
                        } else {
                            Text("Renews \(expiresAt, format: .dateTime.month().day().year())")
                        }
                    }
                    .font(LearnFont.footnote)
                    .foregroundStyle(LearnColor.textSecondary)
                }
            case .lifetime:
                Text("\(Brand.appName) \(Brand.paidPlanName)")
                    .font(LearnFont.headline)
                    .foregroundStyle(LearnColor.textPrimary)
                Text("Lifetime")
                    .font(LearnFont.footnote)
                    .foregroundStyle(LearnColor.textSecondary)
            }
        }
        .padding(.vertical, Spacing.xs)
    }

    private func restore() async {
        isRestoring = true
        defer { isRestoring = false }
        do {
            let isPaid = try await purchases.restore()
            restoreMessage = isPaid ? "Purchases restored." : "No purchases found for this Apple ID."
        } catch {
            restoreMessage = "Purchases couldn't be restored. Check your connection and try again."
        }
    }
}
