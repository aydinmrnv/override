import DesignSystem
import Models
import SwiftUI

/// Profile tab: streak, XP, stats, Sparks, settings, subscription. Plan, settings, and account for now.
struct ProfileView: View {
    @AppStorage(Haptics.enabledKey) private var hapticsEnabled = Haptics.enabledByDefault

    var body: some View {
        NavigationStack {
            List {
                PlanSection()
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
                AccountSection()
                #if DEBUG
                TesterToolsSection()
                #endif
            }
            .scrollContentBackground(.hidden)
            .background(LearnColor.background)
            .navigationTitle("Profile")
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

#Preview("Largest Dynamic Type") { ProfileView().environment(PurchaseService()).dynamicTypeSize(.accessibility5) }
