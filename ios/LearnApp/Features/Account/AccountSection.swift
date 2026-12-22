import DesignSystem
import SwiftUI

/// Settings, Account rows (docs/19-screens.md, Settings): status, Sign in with Apple for
/// guests, Sign out for signed-in learners, and Delete account or Reset progress.
struct AccountSection: View {
    @Environment(AuthService.self) private var auth: AuthService?
    /// Owned by `ProfileView`, which presents it with `accountPresentations`.
    @Binding var presented: Presented

    /// What the account rows can open.
    struct Presented {
        var signIn = false
        var signOut = false
    }

    var body: some View {
        if let auth, auth.isAvailable {
            Section {
                LabeledContent {
                    Group {
                        if auth.isSignedIn {
                            Text("Signed in with Apple", comment: "Account status in Settings.")
                        } else {
                            Text("Guest", comment: "Account status in Settings: not signed in.")
                        }
                    }
                    .foregroundStyle(LearnColor.textSecondary)
                } label: {
                    Text("Account", comment: "Settings row label for the account status.")
                        .foregroundStyle(LearnColor.textPrimary)
                }
                if auth.isSignedIn {
                    Button { presented.signOut = true } label: {
                        Text("Sign out", comment: "Settings button.")
                    }
                } else {
                    Button { presented.signIn = true } label: {
                        Text("Sign in with Apple", comment: "Settings button for guests. Opens the sign in prompt.")
                    }
                }
                NavigationLink {
                    DeleteAccountView()
                } label: {
                    Group {
                        if auth.isSignedIn {
                            Text("Delete account", comment: "Settings row that opens account deletion.")
                        } else {
                            Text("Reset progress", comment: "Settings row that opens the guest reset.")
                        }
                    }
                    .foregroundStyle(LearnColor.error)
                }
            } header: {
                Text("Account", comment: "Settings section header.")
            }
            .listRowBackground(LearnColor.surface)
        }
    }
}

extension View {
    /// Presents what `AccountSection` opens. Attach it to the List, never to a Section or a row:
    /// SwiftUI applies a Section's modifiers to every row, and the sheet then never stays open.
    func accountPresentations(_ presented: Binding<AccountSection.Presented>) -> some View {
        modifier(AccountPresentations(presented: presented))
    }
}

private struct AccountPresentations: ViewModifier {
    @Binding var presented: AccountSection.Presented
    @Environment(AuthService.self) private var auth: AuthService?
    @Environment(OnboardingStore.self) private var onboarding: OnboardingStore?
    @Environment(HeartsStore.self) private var hearts: HeartsStore?
    @Environment(ProgressSyncQueue.self) private var progressSync: ProgressSyncQueue?

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $presented.signIn) { SignInPromptView() }
            .confirmationDialog(
                Text("Sign out?", comment: "Sign out dialog title."),
                isPresented: $presented.signOut,
                titleVisibility: .visible
            ) {
                Button(role: .destructive) {
                    Task { await signOut() }
                } label: {
                    Text("Sign out", comment: "Confirms sign out.")
                }
                Button(role: .cancel) {} label: { Text("Cancel", comment: "Generic cancel button.") }
            } message: {
                Text(
                    "Your progress is saved to your account. Sign back in any time to pick up where you left off.",
                    comment: "Sign out dialog message."
                )
            }
    }

    private func signOut() async {
        // Upload what is still queued, so it is on the account as promised.
        await progressSync?.flush()
        await auth?.signOut()
        // The device record stays: the server has no download yet (#212), so signing back in
        // finds the same path.
        LocalData.wipe(onboarding: onboarding, hearts: hearts, progress: nil, sync: progressSync)
    }
}
