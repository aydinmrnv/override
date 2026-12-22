import DesignSystem
import Grading
import Models
import SwiftUI

/// Code Review (docs/19-screens.md, S23, AI for Coding only): the AI opened a pull request.
/// The learner approves it, or picks Bug, Security issue, or Overcomplicated and taps the
/// problem line. Verdict and line must both match (one result, one heart at most).
struct CodeReviewExerciseView: ExerciseView {
    private typealias Verdict = CodeReviewPayload.Verdict

    private let item: CodeReview
    private let onAnswer: (AnswerResult) -> Void

    @State private var verdict: Verdict?
    @State private var selection: Set<Int> = []
    @State private var result: AnswerResult?
    @State private var showsFullDescription = false
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(item: CodeReview, onAnswer: @escaping (AnswerResult) -> Void) {
        self.item = item
        self.onAnswer = onAnswer
    }

    private var payload: CodeReviewPayload { item.payload }
    /// Descriptions longer than this (in characters) start collapsed with "Show more".
    private static let longDescription = 120

    /// Cut to 3 lines only where "Show more" is offered. At accessibility sizes even a short
    /// description passes 3 lines, so it always shows in full there.
    private var isDescriptionCut: Bool {
        !showsFullDescription && !dynamicTypeSize.isAccessibilitySize && payload.prDescription.count > Self.longDescription
    }

    private var canCheck: Bool {
        guard let verdict else { return false }
        return !verdict.needsLine || !selection.isEmpty
    }

    var body: some View {
        ExerciseScaffold(
            prompt: Text("Review the AI's pull request."),
            canCheck: canCheck,
            isAnswered: result != nil,
            onCheck: check
        ) {
            prCard
            if verdict?.needsLine == true, result == nil {
                Text("Tap the problem line.")
                    .font(LearnFont.callout.weight(.semibold))
                    .foregroundStyle(LearnColor.textPrimary)
            }
            CodeBlock(payload.code, language: item.language.codeLanguage, mode: codeMode, rowMinHeight: Size.minTouchTarget)
        } answer: {
            verdictGrid
        }
        .haptic(.selection, trigger: verdict)
        .haptic(.selection, trigger: selection)
        .haptic(.success, trigger: result?.isCorrect == true)
        .haptic(.error, trigger: result?.isCorrect == false)
        .onChange(of: verdict) { _, newValue in
            if newValue?.needsLine != true { selection = [] }
            if newValue?.needsLine == true {
                AccessibilityNotification.Announcement(String(localized: "Now tap the problem line")).post()
            }
        }
    }

    // MARK: PR card

    private var prCard: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            AIOutputHeader(.code)
            Text(verbatim: payload.prTitle)
                .font(LearnFont.headline)
                .foregroundStyle(LearnColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text("What the AI says it does")
                .font(LearnFont.footnote.weight(.semibold))
                .foregroundStyle(LearnColor.textSecondary)
            Text(verbatim: payload.prDescription)
                .font(LearnFont.body)
                .foregroundStyle(LearnColor.textPrimary)
                .lineLimit(isDescriptionCut ? 3 : nil)
                .fixedSize(horizontal: false, vertical: true)
            if isDescriptionCut {
                Button("Show more") { showsFullDescription = true }
                    .font(LearnFont.callout)
                    .foregroundStyle(LearnColor.accent)
                    .frame(minHeight: Size.minTouchTarget)
            }
            if let fileName = payload.fileName {
                Text("File: \(fileName)", comment: "Code Review: the name of the file the AI changed.")
                    .font(LearnFont.codeLineNumber)
                    .foregroundStyle(LearnColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(Spacing.card)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(LearnColor.surface, in: RoundedRectangle(cornerRadius: Radius.medium, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Radius.medium, style: .continuous)
                .strokeBorder(LearnColor.textTertiary, style: StrokeStyle(lineWidth: Size.borderWidth, dash: [Spacing.xxs, Spacing.xxs]))
        )
    }

    // MARK: Code

    private var codeMode: CodeBlock.Mode {
        if let result {
            guard !result.isCorrect || payload.verdict.needsLine else { return .readOnly }
            let correct = payload.problemLines.map(LineHighlight.fixed)
            let wrong = selection.subtracting(payload.problemLines).sorted().map(LineHighlight.bug)
            return .highlight(correct + wrong)
        }
        // Read-only until a verdict that needs a line is chosen.
        guard verdict?.needsLine == true else { return .readOnly }
        return .tappableLines(selection: $selection, allowsMultiple: payload.problemLines.count > 1)
    }

    // MARK: Verdicts

    /// Two columns, or one at accessibility sizes. Not a lazy grid, which can call its closures
    /// off the main thread and crash (issue #361).
    private var verdictGrid: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(spacing: Spacing.xs) {
                    ForEach(Verdict.allCases, id: \.self) { verdictCard($0) }
                }
            } else {
                Grid(horizontalSpacing: Spacing.xs, verticalSpacing: Spacing.xs) {
                    GridRow {
                        verdictCard(.approve)
                        verdictCard(.bug)
                    }
                    GridRow {
                        verdictCard(.security)
                        verdictCard(.overcomplicated)
                    }
                }
            }
        }
        .disabled(result != nil)
    }

    private func verdictCard(_ option: Verdict) -> some View {
        OptionCard(label(for: option), status: status(for: option)) {
            verdict = option
        }
    }

    private func label(for verdict: Verdict) -> String {
        switch verdict {
        case .approve: String(localized: "Approve")
        case .bug: String(localized: "Bug")
        case .security: String(localized: "Security issue")
        case .overcomplicated: String(localized: "Overcomplicated")
        }
    }

    private func status(for option: Verdict) -> OptionCard.Status {
        guard result != nil else { return option == verdict ? .selected : .idle }
        if option == payload.verdict { return .correct }
        return option == verdict ? .incorrect : .idle
    }

    private func check() {
        guard canCheck, let verdict, result == nil else { return }
        let graded = grade(item, verdict: verdict, selectedLines: verdict.needsLine ? selection : [])
        result = graded
        onAnswer(graded)
    }
}

#Preview("Light") {
    CodeReviewExerciseView(item: ExercisePreviewData.codeReview) { _ in }
}

#Preview("Dark") {
    CodeReviewExerciseView(item: ExercisePreviewData.codeReview) { _ in }
        .preferredColorScheme(.dark)
}

#Preview("Largest Dynamic Type") {
    CodeReviewExerciseView(item: ExercisePreviewData.codeReview) { _ in }
        .dynamicTypeSize(.accessibility5)
}
