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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(puzzle: FirstPuzzle, progress: Double, onFinish: @escaping (_ solved: Bool) -> Void) {
        _session = State(initialValue: FirstPuzzleSession(puzzle: puzzle))
        self.progress = progress
        self.onFinish = onFinish
    }

    var body: some View {
        OnboardingScaffold(
            progress: progress,
            // Tight, so all the claims fit on the smallest iPhone.
            spacing: Spacing.sm,
            footerTint: resultScrolls ? nil : resultTint,
            scrollTarget: scrollTarget
        ) {
            FirstPuzzleSourceCard(session: session)
            FirstPuzzleAIHeader(claim: session.puzzle.ai.claim)
            // Says how many claims there are, because the last ones are below the fold on small iPhones.
            Text("One of these \(session.puzzle.answer.count) claims isn't in the source. Tap it.", comment: "First puzzle instruction. The argument is the number of claims, 3 or 4.")
                .font(LearnFont.prompt)
                .foregroundStyle(LearnColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
            claims
            if resultScrolls, let result = session.result {
                resultPanel(result)
                    .padding(.horizontal, Spacing.screen)
                    .padding(.vertical, Spacing.card)
                    .resultBannerSurface(tint: resultTint)
                    // Full width, past the page's margins.
                    .padding(.horizontal, -Spacing.screen)
                    .id(FirstPuzzleResultPanel.scrollId)
            }
        } footer: {
            footer
        }
        .animation(resultAnimation, value: session.result)
        .haptic(.selection, trigger: session.selection)
        .haptic(session.solved ? .success : .error, trigger: session.checks)
        .onChange(of: session.checks) { announceResult() }
    }

    /// At accessibility text sizes the result is too tall to pin, so it scrolls with the claims.
    private var resultScrolls: Bool { dynamicTypeSize.isAccessibilitySize }

    /// None where the result scrolls: the claims above it change height, and the scroll to it would
    /// aim at where it is while they still move, which leaves it out of view.
    private var resultAnimation: Animation? {
        if resultScrolls { return nil }
        return reduceMotion ? .easeInOut(duration: Motion.quick) : .spring(duration: Motion.quick * 2)
    }

    private var resultTint: Color? {
        session.result.map { FirstPuzzleResultPanel.tint(isCorrect: $0.isCorrect) }
    }

    /// After a check: the made-up claim, kept above the banner, or the result where it scrolls.
    private var scrollTarget: OnboardingScrollTarget? {
        guard let result = session.result else { return nil }
        if resultScrolls { return OnboardingScrollTarget(id: FirstPuzzleResultPanel.scrollId, anchor: .top) }
        return result.hallucinationIds.first.map { OnboardingScrollTarget(id: $0) }
    }

    private func resultPanel(_ result: FirstPuzzleResult) -> some View {
        FirstPuzzleResultPanel(
            isCorrect: result.isCorrect,
            explanation: result.explanation,
            caughtLine: result.isCorrect ? session.puzzle.ai.caughtLine : nil
        )
        .accessibilityFocused($resultFocused)
    }

    private var claims: some View {
        VStack(spacing: Spacing.xs) {
            ForEach(session.puzzle.answer) { claim in
                OptionCard(claim.text, status: session.status(ofClaim: claim.id)) {
                    session.toggle(claimId: claim.id)
                }
                .disabled(!session.isAnswering)
                .id(claim.id)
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
            if !resultScrolls {
                resultPanel(result)
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
            }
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
