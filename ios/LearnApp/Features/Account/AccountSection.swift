import DesignSystem
import SwiftUI

/// Settings, Account rows (docs/19-screens.md, Settings): status, Sign in with Apple for
/// guests, Sign out for signed-in learners, and Delete account or Reset progress.
struct AccountSection: View {
    @Environment(AuthService.self) private var auth: AuthService?
    /// Owned by `ProfileView`, which presents it with `accountPresentations`.
    @Binding var presented: Presented
    @Environment(ProgressSyncQueue.self) private var progressSync: ProgressSyncQueue?
    @Environment(NetworkMonitor.self) private var network: NetworkMonitor?

    /// What the account rows can open.
    struct Presented {
        var signIn = false
        var signOut: SignOutPrompt?
        /// True while queued progress uploads and the session ends.
        var isSigningOut = false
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
                    Button {
                        presented.signOut = .first(
                            hasPending: progressSync?.pending.isEmpty == false,
                            isOnline: network?.isOnline ?? true
                        )
                    } label: {
                        HStack {
                            Text("Sign out", comment: "Settings button.")
                            Spacer()
                            if presented.isSigningOut { ProgressView() }
                        }
                    }
                    .disabled(presented.isSigningOut)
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

/// Which sign out dialog to show (docs/19-screens.md, S39).
enum SignOutPrompt: Equatable {
    /// Progress is on the account, or will be uploaded before the session ends.
    case saved
    /// Queued progress can't be uploaded: signing out loses it.
    case unsynced

    /// The dialog for a tap on "Sign out". Offline with queued progress warns right away.
    static func first(hasPending: Bool, isOnline: Bool) -> SignOutPrompt {
        hasPending && !isOnline ? .unsynced : .saved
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
                isPresented: Binding(
                    get: { presented.signOut != nil },
                    set: { if !$0 { presented.signOut = nil } }
                ),
                titleVisibility: .visible,
                presenting: presented.signOut
            ) { prompt in
                Button(role: .destructive) {
                    Task { await signOut(confirmed: prompt) }
                } label: {
                    Text("Sign out", comment: "Confirms sign out.")
                }
                Button(role: .cancel) {} label: { Text("Cancel", comment: "Generic cancel button.") }
            } message: { prompt in
                switch prompt {
                case .saved:
                    Text(
                        "Your progress is saved to your account. Sign back in any time to pick up where you left off.",
                        comment: "Sign out dialog message."
                    )
                case .unsynced:
                    Text(
                        "You have progress that hasn't synced yet. Sign out anyway and lose it?",
                        comment: "Sign out dialog message when queued progress couldn't upload, for example offline."
                    )
                }
            }
    }

    private func signOut(confirmed prompt: SignOutPrompt) async {
        presented.isSigningOut = true
        defer { presented.isSigningOut = false }
        // Upload what is still queued, so it is on the account as promised. If that fails, ask
        // again with the truth instead of dropping it.
        let isSaved = await progressSync?.uploadEverything() ?? true
        if !isSaved, prompt == .saved {
            presented.signOut = .unsynced
            return
        }
        await auth?.signOut()
        // The device record stays: the server has no download yet (#212), so signing back in
        // finds the same path.
        LocalData.wipe(onboarding: onboarding, hearts: hearts, progress: nil, sync: progressSync)
    }
}
