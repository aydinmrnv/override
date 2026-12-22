import AuthenticationServices
import Brand
import DesignSystem
import Models
import StoreKit
import SwiftUI

/// S45. Delete account (signed in) or Reset progress (guest) (docs/19-screens.md).
/// Signed-in learners confirm with Apple again so the server can revoke the Apple token.
struct DeleteAccountView: View {
    @Environment(AuthService.self) private var auth: AuthService?
    @Environment(OnboardingStore.self) private var onboarding: OnboardingStore?
    @Environment(HeartsStore.self) private var hearts: HeartsStore?
    @Environment(ProgressStore.self) private var progress: ProgressStore?
    @Environment(ProgressSyncQueue.self) private var progressSync: ProgressSyncQueue?
    @Environment(DailyCatchStore.self) private var dailyCatch: DailyCatchStore?
    @Environment(PurchaseService.self) private var purchases: PurchaseService?
    @Environment(NetworkMonitor.self) private var network: NetworkMonitor?
    @Environment(\.openURL) private var openURL
    @Environment(\.authorizationController) private var authorizationController
    @Environment(\.analytics) private var analytics
    @State private var confirms = false
    @State private var isDeleting = false
    @State private var failed = false
    @State private var managesSubscription = false

    private var isSignedIn: Bool { auth?.isSignedIn == true }
    /// Deleting an account needs the server; a guest reset is about this device.
    private var needsConnection: Bool { isSignedIn && network?.isOnline == false }
    private let supportURL = AppConfig.load()?.supportURL

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.md) {
                bodyText
                    .font(LearnFont.body)
                    .foregroundStyle(LearnColor.textSecondary)
                if isSignedIn { purchaseNote }
                Button(role: .destructive) { confirms = true } label: {
                    if isSignedIn {
                        Text("Delete my account", comment: "Destructive button on S45, signed in.")
                    } else {
                        Text("Reset progress", comment: "Destructive button on S45, guest.")
                    }
                }
                .buttonStyle(.learnPrimary)
                .disabled(needsConnection)
                .accessibilityHint(
                    isSignedIn
                        ? Text("Deletes your account permanently", comment: "VoiceOver hint for Delete my account.")
                        : Text("Deletes your progress on this device", comment: "VoiceOver hint for Reset progress.")
                )
                if needsConnection {
                    Text("Connect to delete your account.", comment: "S45 caption under the disabled button while offline.")
                        .font(LearnFont.footnote)
                        .foregroundStyle(LearnColor.textSecondary)
                }
            }
            .padding(Spacing.screen)
        }
        .background(LearnColor.background)
        .navigationTitle(isSignedIn ? Text("Delete account", comment: "S45 title, signed in.")
            : Text("Reset progress", comment: "S45 title, guest."))
        .navigationBarTitleDisplayMode(.inline)
        .disabled(isDeleting)
        .manageSubscriptionsSheet(isPresented: $managesSubscription)
        .overlay {
            if isDeleting {
                ZStack {
                    LearnColor.background.opacity(Opacity.pressed).ignoresSafeArea()
                    ProgressView {
                        Text("Deleting...", comment: "Shown while the account is deleted.")
                    }
                }
            }
        }
        .alert(
            isSignedIn
                ? Text("Delete your account?", comment: "S45 confirmation title, signed in.")
                : Text("Reset your progress?", comment: "S45 confirmation title, guest."),
            isPresented: $confirms
        ) {
            Button(role: .destructive) {
                Task { await delete() }
            } label: {
                if isSignedIn {
                    Text("Delete", comment: "Confirms account deletion.")
                } else {
                    Text("Reset", comment: "Confirms the guest reset on S45.")
                }
            }
            Button(role: .cancel) {} label: { Text("Cancel", comment: "Generic cancel button.") }
        } message: {
            Text("This can't be undone.", comment: "S45 confirmation message.")
        }
        .alert(
            Text("We couldn't delete your account. Try again, or contact support.", comment: "S45 error."),
            isPresented: $failed
        ) {
            if let supportURL {
                Button { openURL(supportURL) } label: {
                    Text("Contact support", comment: "S45 error alert button. Opens the support page.")
                }
            }
            Button(role: .cancel) {} label: { Text("OK", comment: "Dismisses an alert.") }
        }
    }

    /// Deleting the account doesn't touch purchases, which belong to the Apple ID.
    @ViewBuilder
    private var purchaseNote: some View {
        switch purchases?.entitlement.plan ?? .free {
        case .free:
            EmptyView()
        case .subscription:
            Text(
                "Deleting your account doesn't cancel your subscription. Cancel it first in Manage subscription.",
                comment: "S45 note for signed-in subscribers, above the Manage subscription button."
            )
            .font(LearnFont.body)
            .foregroundStyle(LearnColor.textPrimary)
            SecondaryButton("Manage subscription") { managesSubscription = true }
        case .lifetime:
            Text(
                "Your lifetime purchase stays with your Apple ID. Use Restore purchases on a new account to get it back.",
                comment: "S45 note for signed-in lifetime owners."
            )
            .font(LearnFont.body)
            .foregroundStyle(LearnColor.textPrimary)
        }
    }

    private var bodyText: Text {
        if isSignedIn {
            Text(
                "This deletes your progress, streak, XP, \(Brand.currencyName), and \(Brand.dailyPuzzleName) history. It can't be undone.",
                comment: "S45 body, signed in. Arguments: Brand.currencyName, Brand.dailyPuzzleName."
            )
        } else {
            Text(
                "This deletes everything on this device and starts you fresh. It can't be undone.",
                comment: "S45 body, guest."
            )
        }
    }

    private func delete() async {
        guard let auth else { return }
        if !isSignedIn {
            isDeleting = true
            await auth.resetGuest()
            LocalData.wipe(onboarding: onboarding, hearts: hearts, progress: progress, sync: progressSync, dailyCatch: dailyCatch)
            // Starting over also starts a new anonymous analytics id.
            analytics.resetInstallId()
            isDeleting = false
            return
        }
        let code: String?
        do {
            code = try await SignInModel.requestCredential(using: authorizationController).0.authorizationCode
        } catch {
            // Closing the Apple sheet cancels the deletion; anything else is an error.
            if !error.isAppleSignInCancel { failed = true }
            return
        }
        isDeleting = true
        do {
            try await auth.deleteAccount(appleAuthorizationCode: code)
            analytics.track(.accountDeleted)
            await analytics.flush()
            analytics.resetInstallId()
            LocalData.wipe(onboarding: onboarding, hearts: hearts, progress: progress, sync: progressSync, dailyCatch: dailyCatch)
            onboarding?.accountWasDeleted = true
        } catch {
            failed = true
        }
        isDeleting = false
    }
}

#Preview("Light") { NavigationStack { DeleteAccountView() } }

#Preview("Dark") { NavigationStack { DeleteAccountView() }.preferredColorScheme(.dark) }

#Preview("Largest Dynamic Type") {
    NavigationStack { DeleteAccountView() }.dynamicTypeSize(.accessibility5)
}
