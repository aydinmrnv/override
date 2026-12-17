import DesignSystem
import Grading
import Models
import SwiftUI

/// S2. The first puzzle: catch the claim the AI made up, within 60 seconds of opening the app
/// (docs/19-screens.md). No hearts, no XP shown. Grading lives in `Grading`.
struct FirstPuzzleView: View {
    @State private var session: FirstPuzzleSession
    let progress: Double
    /// Called once with whether the learner caught it.
    let onFinish: (_ solved: Bool) -> Void

    @AccessibilityFocusState private var resultFocused: Bool

    init(puzzle: FirstPuzzle, progress: Double, onFinish: @escaping (_ solved: Bool) -> Void) {
        _session = State(initialValue: FirstPuzzleSession(puzzle: puzzle))
        self.progress = progress
        self.onFinish = onFinish
    }

    var body: some View {
        OnboardingScaffold(progress: progress) {
            FirstPuzzleSourceCard(session: session)
            FirstPuzzleAIHeader(claim: session.puzzle.ai.claim)
            Text("Tap the claim that isn't in the source.", comment: "First puzzle instruction.")
                .font(LearnFont.prompt)
                .foregroundStyle(LearnColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
            claims
        } footer: {
            footer
        }
        .haptic(.selection, trigger: session.selection)
        .haptic(session.solved ? .success : .error, trigger: session.checks)
        .onChange(of: session.checks) { announceResult() }
    }

    private var claims: some View {
        VStack(spacing: Spacing.xs) {
            ForEach(session.puzzle.answer) { claim in
                OptionCard(claim.text, status: session.status(ofClaim: claim.id)) {
                    session.toggle(claimId: claim.id)
                }
                .disabled(!session.isAnswering)
            }
            AllSupportedButton(isSelected: session.selection == .allSupported) {
                session.toggleAllSupported()
            }
            .disabled(!session.isAnswering)
        }
    }

    @ViewBuilder
    private var footer: some View {
        if let result = session.result {
            FirstPuzzleResultPanel(
                isCorrect: result.isCorrect,
                explanation: result.explanation,
                caughtLine: result.isCorrect ? session.puzzle.ai.caughtLine : nil
            )
            .accessibilityFocused($resultFocused)
            if session.canContinue {
                PrimaryButton("Continue") { onFinish(session.solved) }
            } else {
                PrimaryButton("Try again") { session.tryAgain() }
            }
        } else {
            PrimaryButton("Check") { session.check() }
                .disabled(!session.canCheck)
        }
    }

    private func announceResult() {
        guard let result = session.result else { return }
        let title = String(localized: FirstPuzzleResultPanel.title(isCorrect: result.isCorrect))
        AccessibilityNotification.Announcement("\(title) \(result.explanation)").post()
        resultFocused = true
    }
}

/// "All supported": the answer when nothing is made up. Present on every item, even though
/// the onboarding item always has one made-up claim.
private struct AllSupportedButton: View {
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label {
                Text("All supported", comment: "First puzzle: answer that every claim is in the source.")
            } icon: {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
            }
            .font(LearnFont.button)
            .frame(maxWidth: .infinity, minHeight: Size.minTouchTarget)
        }
        .foregroundStyle(LearnColor.accent)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

#Preview("Light") {
    NavigationStack { FirstPuzzleView(puzzle: .preview, progress: 0.2) { _ in } }
}

#Preview("Dark") {
    NavigationStack { FirstPuzzleView(puzzle: .preview, progress: 0.2) { _ in } }
        .preferredColorScheme(.dark)
}

#Preview("Largest Dynamic Type") {
    NavigationStack { FirstPuzzleView(puzzle: .preview, progress: 0.2) { _ in } }
        .dynamicTypeSize(.accessibility5)
}
