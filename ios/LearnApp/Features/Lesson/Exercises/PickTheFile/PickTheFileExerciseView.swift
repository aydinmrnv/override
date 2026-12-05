import DesignSystem
import Grading
import Models
import SwiftUI

/// Pick the File (docs/05-exercise-types.md, Pick the File): a goal card, then a small
/// project tree with every folder expanded. Tap a file to select it, tap again to clear.
/// With one correct file it is single-select; with more, the prompt says how many and
/// Check waits for exactly that many.
struct PickTheFileExerciseView: ExerciseView {
    private let item: PickTheFile
    private let onAnswer: (AnswerResult) -> Void

    @State private var selection: Set<Int> = []
    @State private var result: AnswerResult?

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(item: PickTheFile, onAnswer: @escaping (AnswerResult) -> Void) {
        self.item = item
        self.onAnswer = onAnswer
    }

    private var payload: PickTheFilePayload { item.payload }
    private var neededCount: Int { payload.answerFiles.count }

    var body: some View {
        ExerciseScaffold(
            prompt: prompt,
            canCheck: selection.count == neededCount,
            isAnswered: result != nil,
            onCheck: check
        ) {
            goalCard
        } answer: {
            tree
        }
        .haptic(.success, trigger: result?.isCorrect == true)
        .haptic(.error, trigger: result?.isCorrect == false)
    }

    private var prompt: Text {
        if payload.allowsMultipleSelection {
            Text("Tap the \(neededCount) files this change needs.", comment: "Pick the File: prompt when more than one file is correct. The value is how many (2 or 3).")
        } else {
            Text("Tap the file this change needs.", comment: "Pick the File: prompt when one file is correct.")
        }
    }

    private var goalCard: some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            Text("Goal", comment: "Pick the File: small label above the change the learner wants to make.")
                .font(LearnFont.footnote.weight(.semibold))
                .foregroundStyle(LearnColor.textSecondary)
            Text(verbatim: payload.goal)
                .font(LearnFont.body)
                .foregroundStyle(LearnColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(Spacing.card)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(LearnColor.surface, in: RoundedRectangle(cornerRadius: Radius.medium, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    // MARK: - Tree

    /// One indent step per folder level, smaller at accessibility text sizes so deep files
    /// keep room for their names.
    private var indent: CGFloat {
        dynamicTypeSize.isAccessibilitySize ? Spacing.xs : Spacing.sm
    }

    private var tree: some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            ForEach(payload.treeRows) { row in
                Group {
                    switch row.kind {
                    case .folder:
                        ProjectTreeFolderRow(name: row.name)
                    case .file(let index):
                        ProjectTreeFileRow(name: row.name, status: status(of: index)) { tap(index) }
                            .accessibilityLabel(accessibilityLabel(of: row, index: index))
                            .accessibilityAddTraits(selection.contains(index) && result == nil ? .isSelected : [])
                    }
                }
                .padding(.leading, CGFloat(row.depth) * indent)
            }
        }
    }

    private func status(of index: Int) -> ProjectTreeFileRow.Status {
        guard let result, case .files = result.correctAnswer else {
            return selection.contains(index) ? .selected : .idle
        }
        // Grading decides what is right; the view only marks it.
        if payload.answerFiles.contains(index) { return .correct }
        return wrongPicks(item, selectedFiles: selection).contains(index) ? .wrong : .idle
    }

    private func accessibilityLabel(of row: ProjectTreeRow, index: Int) -> Text {
        let folders = row.folders.isEmpty ? payload.rootLabel : row.folders.joined(separator: ", ")
        let base = String(localized: "\(row.name), file, in \(folders)", comment: "Pick the File: VoiceOver label of a file. The first value is the file name, the second its folders, for example src, components.")
        switch status(of: index) {
        case .correct:
            return Text("\(base), correct file", comment: "Pick the File: VoiceOver label of a correct file after checking.")
        case .wrong:
            return Text("\(base), wrong pick", comment: "Pick the File: VoiceOver label of a wrongly picked file after checking.")
        case .idle, .selected:
            return Text(verbatim: base)
        }
    }

    // MARK: - Actions

    private func tap(_ index: Int) {
        guard result == nil else { return }
        if selection.contains(index) {
            selection.remove(index)
        } else if payload.allowsMultipleSelection {
            selection.insert(index)
        } else {
            selection = [index]
        }
    }

    private func check() {
        guard selection.count == neededCount, result == nil else { return }
        let graded = grade(item, selectedFiles: selection)
        result = graded
        onAnswer(graded)
    }
}

#Preview("Light") {
    PickTheFileExerciseView(item: ExercisePreviewData.pickTheFile) { _ in }
}

#Preview("Dark") {
    PickTheFileExerciseView(item: ExercisePreviewData.pickTheFile) { _ in }
        .preferredColorScheme(.dark)
}

#Preview("Largest Dynamic Type") {
    PickTheFileExerciseView(item: ExercisePreviewData.pickTheFile) { _ in }
        .dynamicTypeSize(.accessibility5)
}

#Preview("Two files") {
    PickTheFileExerciseView(item: ExercisePreviewData.pickTheFileTwoFiles) { _ in }
}
