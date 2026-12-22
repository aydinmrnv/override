import DesignSystem
import Models
import SwiftUI

/// Profile tab: streak, XP, stats, Sparks, settings, subscription. Plan, settings, and account for now.
struct ProfileView: View {
    @AppStorage(Haptics.enabledKey) private var hapticsEnabled = Haptics.enabledByDefault
    @AppStorage(Analytics.enabledKey) private var shareAnalytics = Analytics.enabledByDefault
    @State private var plan = PlanSection.Presented()
    @State private var account = AccountSection.Presented()

    var body: some View {
        NavigationStack {
            List {
                OfflineBanner(message: Text("You're offline. Signing in, restoring, and buying need a connection."))
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                PlanSection(presented: $plan)
                Section {
                    Toggle(isOn: $hapticsEnabled) {
                        VStack(alignment: .leading, spacing: Spacing.xxs) {
                            Text("Haptics")
                                .font(LearnFont.body)
                                .foregroundStyle(LearnColor.textPrimary)
                            Text("Vibrations for answers and taps.")
                                .font(LearnFont.footnote)
                                .foregroundStyle(LearnColor.textSecondary)
                        }
                    }
                    .haptic(.selection, trigger: hapticsEnabled)
                } header: {
                    Text("Settings")
                }
                .listRowBackground(LearnColor.surface)
                Section {
                    Toggle(isOn: $shareAnalytics) {
                        VStack(alignment: .leading, spacing: Spacing.xxs) {
                            Text("Share anonymous usage data")
                                .font(LearnFont.body)
                                .foregroundStyle(LearnColor.textPrimary)
                            Text("Which screens and lessons get used, with a random id. Never your name, email, or anything you type.")
                                .font(LearnFont.footnote)
                                .foregroundStyle(LearnColor.textSecondary)
                        }
                    }
                    .haptic(.selection, trigger: shareAnalytics)
                } header: {
                    Text("Privacy")
                }
                .listRowBackground(LearnColor.surface)
                ReminderSettingsSection()
                AccountSection(presented: $account)
                AboutSection()
                #if DEBUG
                TesterToolsSection()
                #endif
            }
            .scrollContentBackground(.hidden)
            .background(LearnColor.background)
            .navigationTitle("Profile")
            .planPresentations($plan)
            .accountPresentations($account)
        }
    }
}

#Preview("Light, free") { ProfileView().environment(PurchaseService()) }

#Preview("Dark, trial") {
    ProfileView()
        .environment(PurchaseService(entitlement: Entitlement(
            plan: .subscription,
            productID: StoreCatalog.Product.annual.rawValue,
            expiresAt: .now.addingTimeInterval(12 * 24 * 60 * 60),
            isTrial: true
        )))
        .preferredColorScheme(.dark)
}

#Preview("Light, cancelled") {
    ProfileView()
        .environment(PurchaseService(entitlement: Entitlement(
            plan: .subscription,
            productID: StoreCatalog.Product.monthly.rawValue,
            expiresAt: .now.addingTimeInterval(12 * 24 * 60 * 60),
            willRenew: false
        )))
}

#Preview("Largest Dynamic Type") { ProfileView().environment(PurchaseService()).dynamicTypeSize(.accessibility5) }
