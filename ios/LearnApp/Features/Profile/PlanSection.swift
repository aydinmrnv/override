import Brand
import DesignSystem
import Models
import StoreKit
import SwiftUI

/// Profile plan card and purchase rows (docs/19-screens.md, Profile and Settings).
struct PlanSection: View {
    @Environment(PurchaseService.self) private var purchases

    /// Owned by `ProfileView`, which presents it with `planPresentations`.
    @Binding var presented: Presented
    @State private var isRestoring = false

    /// What the plan rows can open.
    struct Presented {
        var paywall = false
        var manage = false
        var restoreMessage: LocalizedStringKey?
    }

    var body: some View {
        Section {
            planCard
            if purchases.entitlement.plan == .subscription {
                Button("Manage subscription") { presented.manage = true }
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
                PrimaryButton("See plans") { presented.paywall = true }
            case .subscription:
                Text("\(Brand.appName) \(Brand.paidPlanName)")
                    .font(LearnFont.headline)
                    .foregroundStyle(LearnColor.textPrimary)
                if let term = entitlement.term {
                    termText(term)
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
        // Cancelling or resubscribing in the system sheet changes "Renews" and "Ends".
        .onChange(of: presented.manage) { _, isOpen in
            if !isOpen { Task { await purchases.refresh(ignoringCache: true) } }
        }
    }

    private func termText(_ term: Entitlement.Term) -> Text {
        switch term {
        case .trialEnds(let date): Text("Free trial ends \(date, format: .dateTime.month().day())")
        case .renews(let date): Text("Renews \(date, format: .dateTime.month().day().year())")
        case .ends(let date): Text("Ends \(date, format: .dateTime.month().day().year())")
        }
    }

    private func restore() async {
        isRestoring = true
        defer { isRestoring = false }
        do {
            let isPaid = try await purchases.restore()
            presented.restoreMessage = isPaid ? "Purchases restored." : "No purchases found for this Apple ID."
        } catch {
            presented.restoreMessage = "Purchases couldn't be restored. Check your connection and try again."
        }
    }
}

extension View {
    /// Presents what `PlanSection` opens. Attach it to the List, never to a Section or a row:
    /// SwiftUI applies a Section's modifiers to every row, and the paywall then closes itself.
    func planPresentations(_ presented: Binding<PlanSection.Presented>) -> some View {
        fullScreenCover(isPresented: presented.paywall) {
            PaywallScreen(trigger: .profile)
        }
        .manageSubscriptionsSheet(isPresented: presented.manage)
        .alert(
            presented.wrappedValue.restoreMessage ?? "",
            isPresented: Binding(
                get: { presented.wrappedValue.restoreMessage != nil },
                set: { if !$0 { presented.wrappedValue.restoreMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) {}
        }
    }
}
