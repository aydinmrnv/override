import Brand
import DesignSystem
import Models
import SwiftUI

/// Daily tab (docs/19-screens.md, S34): today's Daily Catch (`Brand.dailyPuzzleName`), then
/// past puzzles (the archive is paid). Leagues and friends come in V1.1.
struct DailyBugView: View {
    @Environment(DailyCatchStore.self) private var store: DailyCatchStore?
    @Environment(PurchaseService.self) private var purchases: PurchaseService?
    @AppStorage("dailyCatch.streakNoteSeen") private var streakNoteSeen = false

    @State private var run: DailyCatchRun?
    @State private var showPaywall = false
    @State private var showStreakNote = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.md) {
                    if store?.isOffline == true, store?.api != nil {
                        OfflineNote()
                    }
                    today
                    if showStreakNote {
                        Text("The \(Brand.dailyPuzzleName) doesn't count toward your streak. Lessons do.")
                            .font(LearnFont.footnote)
                            .foregroundStyle(LearnColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    DailyBugPastSection(isPaid: purchases?.isPaid ?? false, onLocked: { showPaywall = true }) { slot in
                        run = DailyCatchRun(slot: slot, mode: .archive)
                    }
                }
                .padding(.horizontal, Spacing.screen)
                .padding(.vertical, Spacing.sm)
            }
            .background(LearnColor.background)
            .navigationTitle("Daily")
            .refreshable { await store?.refresh() }
            .navigationDestination(for: DailyBugArchiveRoute.self) { _ in
                DailyBugArchiveView { slot in run = DailyCatchRun(slot: slot, mode: .archive) }
            }
        }
        // A widget or notification asked to play: open today's run unless it is done.
        .onChange(of: store?.playRequested ?? false, initial: true) { _, requested in
            guard requested, let store else { return }
            store.playRequested = false
            if let slot = store.today, store.result(for: slot.day) == nil, DailyCatchPuzzle(slot: slot) != nil {
                run = DailyCatchRun(slot: slot, mode: .timed)
            }
        }
        .onAppear {
            // The streak note shows on the first visit only.
            showStreakNote = !streakNoteSeen
            streakNoteSeen = true
        }
        .fullScreenCover(item: $run) { run in
            if let puzzle = DailyCatchPuzzle(slot: run.slot) {
                DailyBugPlayView(slot: run.slot, puzzle: puzzle, mode: run.mode)
            }
        }
        .fullScreenCover(isPresented: $showPaywall) {
            PaywallScreen(trigger: .archive)
        }
    }

    @ViewBuilder private var today: some View {
        if let store, let slot = store.today, DailyCatchPuzzle(slot: slot) != nil {
            DailyBugTodayCard(
                slot: slot,
                result: store.result(for: slot.day),
                isOffline: store.isOffline,
                nextPuzzle: store.nextPuzzleDate,
                isStarted: store.attempt(for: slot) != nil
            ) {
                run = DailyCatchRun(slot: slot, mode: .timed)
            } onReview: {
                run = DailyCatchRun(slot: slot, mode: .review)
            }
        } else {
            ErrorStateCard(
                title: Text("Today's puzzle didn't load."),
                message: Text("Check your connection and try again.")
            ) {
                Task { await store?.refresh() }
            }
        }
    }
}

/// Pushes the full archive.
struct DailyBugArchiveRoute: Hashable {}

/// "You're offline. Lessons still work." (S51, compact).
private struct OfflineNote: View {
    var body: some View {
        Label("You're offline. Lessons still work.", systemImage: "wifi.slash")
            .font(LearnFont.footnote)
            .foregroundStyle(LearnColor.textSecondary)
    }
}

/// A full-area failure with a retry (S52).
struct ErrorStateCard: View {
    let title: Text
    let message: Text
    let retry: () -> Void

    var body: some View {
        VStack(spacing: Spacing.sm) {
            Image(systemName: "exclamationmark.triangle")
                .font(LearnFont.largeTitle)
                .foregroundStyle(LearnColor.textTertiary)
                .accessibilityHidden(true)
            title
                .font(LearnFont.headline)
                .foregroundStyle(LearnColor.textPrimary)
            message
                .font(LearnFont.body)
                .foregroundStyle(LearnColor.textSecondary)
            SecondaryButton("Try again", action: retry)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(Spacing.card)
        .background(LearnColor.surface, in: RoundedRectangle(cornerRadius: Radius.large, style: .continuous))
    }
}

#Preview("Light") {
    DailyBugView()
        .environment(DailyCatchStore(defaults: UserDefaults()))
        .environment(PurchaseService())
}

#Preview("Dark") {
    DailyBugView()
        .environment(DailyCatchStore(defaults: UserDefaults()))
        .environment(PurchaseService())
        .preferredColorScheme(.dark)
}

#Preview("Largest Dynamic Type") {
    DailyBugView()
        .environment(DailyCatchStore(defaults: UserDefaults()))
        .environment(PurchaseService())
        .dynamicTypeSize(.accessibility5)
}
