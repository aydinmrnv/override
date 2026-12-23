import DesignSystem
import Models
import SwiftUI

/// Profile tab (docs/19-screens.md, S38 and S39): stats, Sparks, and the plan, then settings.
struct ProfileView: View {
    @AppStorage(Haptics.enabledKey) private var hapticsEnabled = Haptics.enabledByDefault
    @AppStorage(Analytics.enabledKey) private var shareAnalytics = Analytics.enabledByDefault
    @State private var plan = PlanSection.Presented()
    @State private var account = AccountSection.Presented()
    @State private var showsSparkStore = false
    @State private var showsLessonPlan = false
    @Environment(OnboardingStore.self) private var onboarding: OnboardingStore?

    var body: some View {
        NavigationStack {
            List {
                OfflineBanner(message: Text("You're offline. Signing in, restoring, and buying need a connection."))
                    // The list rounds the row more than the card, so keep the card's corners inside.
                    .listRowInsets(EdgeInsets(top: Spacing.xs, leading: 0, bottom: Spacing.xs, trailing: 0))
                    .listRowBackground(Color.clear)
                ProgressOverviewSection { account.signIn = true }
                SparksSection { showsSparkStore = true }
                PlanSection(presented: $plan)
                LearningSection(showsPlan: $showsLessonPlan)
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
            .announcesOffline("You're offline. Signing in, restoring, and buying need a connection.")
            .navigationTitle("Profile")
            .sheet(isPresented: $showsSparkStore) { SparkStoreView() }
            .sheet(isPresented: $showsLessonPlan) {
                PlanSetupView(lessonsPerDay: onboarding?.answers.dailyGoal.lessons ?? DailyGoal.default.lessons)
            }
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
