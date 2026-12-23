import Brand
import DesignSystem
import Models
import SwiftUI

/// A Daily Catch run (docs/19-screens.md, S35), presented as a full-screen cover. Timed mode
/// starts the clock when the puzzle first appears (leaving does not reset it), saves the result
/// once, and gives 20 XP for a catch. Archive mode (S37) is untimed and saves nothing. Review
/// mode opens on the result of a day already played, and changes nothing.
struct DailyBugPlayView: View {
    enum Mode { case timed, archive, review }

    static let solveXP = 20

    let slot: DailyCatchSlot
    let puzzle: DailyCatchPuzzle
    let mode: Mode

    @Environment(DailyCatchStore.self) private var store: DailyCatchStore?
    @Environment(ProgressStore.self) private var progress: ProgressStore?
    @Environment(\.dismiss) private var dismiss

    @State private var round: DailyCatchRound
    @State private var startedAt = Date()
    @State private var xpEarned = 0
    @State private var confirmingClose = false

    init(slot: DailyCatchSlot, puzzle: DailyCatchPuzzle, mode: Mode = .timed) {
        self.slot = slot
        self.puzzle = puzzle
        self.mode = mode
        _round = State(initialValue: DailyCatchRound(kind: puzzle.kind, answers: puzzle.answers))
    }

    private var isOver: Bool { mode == .review || round.outcome != .playing }

    var body: some View {
        NavigationStack {
            ScrollView {
                if isOver {
                    result
                } else {
                    DailyCatchBoard(puzzle: puzzle, round: round, onTap: tap)
                }
            }
            // A new scroll view for the result, so it opens at its top.
            .id(isOver)
            .safeAreaInset(edge: .bottom) {
                if isOver { resultButtons }
            }
            .background(LearnColor.background)
            // Beside the timer, not under it: the question is there.
            .overlay(alignment: .topTrailing) {
                if mode == .timed {
                    DailyCatchPenalty(wrongTaps: round.wrongTaps.count)
                        .padding(.trailing, Spacing.screen)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .fieldNavigationBar(isOver ? LearnColor.hero : LearnColor.stage)
        }
        .interactiveDismissDisabled()
        .onAppear(perform: start)
        // An alert, not a confirmation dialog: iOS draws a dialog here without its cancel button.
        .alert(Text("Leave the \(Brand.dailyPuzzleName)?"), isPresented: $confirmingClose) {
            Button("Keep playing", role: .cancel) {}
            Button("Leave", role: .destructive) { dismiss() }
        } message: {
            Text("Your time keeps running.")
        }
        .haptic(.success, trigger: round.outcome != .playing && round.outcome != .missed)
        .haptic(.error, trigger: round.wrongTaps.count)
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            CloseButton {
                if isOver || mode != .timed { dismiss() } else { confirmingClose = true }
            }
        }
        ToolbarItem(placement: .principal) {
            // The result's headline gives the time, so the clock leaves with the puzzle.
            if mode != .timed {
                Text("#\(slot.number)")
                    .font(LearnFont.headline)
                    .foregroundStyle(LearnColor.textOnHero)
            } else if !isOver {
                timer
            }
        }
    }

    /// "0:14", monospaced. Not announced every second: VoiceOver reads it on focus only.
    private var timer: some View {
        TimelineView(.periodic(from: startedAt, by: 1)) { context in
            let ms = displayedMs(at: context.date)
            // Not a Label: a toolbar draws only its icon.
            HStack(spacing: Spacing.xxs) {
                Image(systemName: "stopwatch")
                Text(verbatim: DailyCatchFormat.clock(ms: ms)).monospacedDigit()
            }
            .fixedSize()
            .font(LearnFont.headline)
            .foregroundStyle(LearnColor.textOnHero)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Timer"))
            .accessibilityValue(Text(verbatim: DailyCatchFormat.time(ms: ms)))
        }
    }

    private var result: some View {
        DailyBugResultView(
            puzzle: puzzle,
            outcome: outcome,
            isOffline: store?.isOffline ?? true,
            xpEarned: xpEarned,
            isCelebrating: mode != .review && round.outcome != .missed
        )
    }

    private var resultButtons: some View {
        DailyBugResultButtons(number: slot.number, outcome: outcome) { dismiss() }
    }

    /// What the result says. The saved result wins when the day was already played; an archive
    /// run is untimed, so it has no time to show.
    private var outcome: DailyBugOutcome {
        if mode != .archive, let saved = store?.result(for: slot.day) {
            if saved.solved, let time = saved.timeMs { return .caught(timeMs: time, topPercent: saved.topPercent) }
            return .gotAway
        }
        guard case .solved(let time) = round.outcome else { return .gotAway }
        return mode == .archive ? .caughtUntimed : .caught(timeMs: time, topPercent: nil)
    }

    private func displayedMs(at date: Date) -> Int {
        round.displayedMs(elapsedMs: Int(date.timeIntervalSince(startedAt) * 1_000))
    }

    /// Starts the clock, or picks up the run the learner left earlier today.
    private func start() {
        guard mode == .timed, !isOver else { return }
        let resumed = store?.attempt(for: slot) != nil
        if let attempt = store?.beginAttempt(slot) {
            startedAt = attempt.startedAt
            round = DailyCatchRound(kind: puzzle.kind, answers: puzzle.answers, wrongTaps: attempt.wrongTaps)
        } else {
            startedAt = Date()
        }
        let message = resumed ? String(localized: "Your time keeps running.") : String(localized: "Timer started")
        AccessibilityNotification.Announcement(message).post()
    }

    private func tap(_ id: String) {
        let outcome = round.tap(id, elapsedMs: Int(Date().timeIntervalSince(startedAt) * 1_000))
        switch outcome {
        case .wrong:
            if mode == .timed { store?.saveWrongTaps(round.wrongTaps, for: slot) }
            let wrong = mode == .timed ? String(localized: "Not that one. 5 seconds added.") : String(localized: "Not that one.")
            let message = wrong + " " + String(localized: "\(round.triesLeft) tries left")
            AccessibilityNotification.Announcement(message).post()
        case .solved(let time):
            finish(solved: true, timeMs: time)
        case .missed:
            finish(solved: false, timeMs: nil)
        case .ignored:
            break
        }
    }

    private func finish(solved: Bool, timeMs: Int?) {
        guard mode == .timed, let store else { return }
        let saved = store.record(slot, solved: solved, timeMs: timeMs)
        // The first result of the day stands; XP only for a catch, once.
        if saved.solved, progress?.recordBonusXP(Self.solveXP, reason: ProgressStore.XPReason.dailyBug, refId: slot.day.description) == true {
            xpEarned = Self.solveXP
        }
    }
}

#Preview("Hallucination") {
    DailyBugPlayView(
        slot: DailyCatchSlot(day: LocalDay(year: 2026, month: 12, day: 18), number: 18, kind: .hallucination, itemId: "x"),
        puzzle: .hallucination(PromptingPreviewData.spotHallucination)
    )
}

#Preview("Prompt, dark, largest type") {
    DailyBugPlayView(
        slot: DailyCatchSlot(day: LocalDay(year: 2026, month: 12, day: 19), number: 19, kind: .prompt, itemId: "y"),
        puzzle: .prompt(PromptingPreviewData.pickBetterPrompt)
    )
    .preferredColorScheme(.dark)
    .dynamicTypeSize(.accessibility5)
}
