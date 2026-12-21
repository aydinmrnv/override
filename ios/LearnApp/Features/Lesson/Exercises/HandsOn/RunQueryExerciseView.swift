import DesignSystem
import Grading
import Models
import SwiftUI

/// Run the Query (docs/05-exercise-types.md): choose the parts of a SQL query and see the rows
/// it returns right away. Trying costs nothing, only Check is graded.
struct RunQueryExerciseView: ExerciseView {
    private let item: RunQuery
    private let onAnswer: (AnswerResult) -> Void

    @State private var picks: [Int?]
    @State private var result: AnswerResult?

    init(item: RunQuery, onAnswer: @escaping (AnswerResult) -> Void) {
        self.item = item
        self.onAnswer = onAnswer
        _picks = State(initialValue: Array(repeating: nil, count: item.payload.slots.count))
    }

    private var payload: RunQueryPayload { item.payload }
    private var output: RunQueryPayload.Result? { payload.result(for: picks) }

    var body: some View {
        ExerciseScaffold(
            prompt: Text(verbatim: payload.prompt),
            canCheck: output != nil,
            isAnswered: result != nil,
            onCheck: check
        ) {
            ForEach(payload.tables, id: \.self) { DataTableView(table: $0) }
        } answer: {
            query
            returned
        }
        .haptic(.selection, trigger: picks)
        .haptic(.success, trigger: result?.isCorrect == true)
        .haptic(.error, trigger: result?.isCorrect == false)
    }

    // MARK: Query

    private var query: some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            Text("Your query")
                .font(LearnFont.footnote.weight(.semibold))
                .foregroundStyle(LearnColor.textSecondary)
                .accessibilityAddTraits(.isHeader)
            ForEach(payload.query.indices, id: \.self) { index in
                let pieces = RunQueryPayload.pieces(of: payload.query[index])
                // Side by side when it fits, stacked at large text sizes.
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: 0) { line(pieces) }
                    VStack(alignment: .leading, spacing: Spacing.xxs) { line(pieces) }
                }
            }
        }
        .padding(Spacing.card)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(LearnColor.codeBackground, in: RoundedRectangle(cornerRadius: Radius.medium, style: .continuous))
        .disabled(result != nil)
    }

    private func line(_ pieces: [RunQueryPayload.Piece]) -> some View {
        ForEach(pieces, id: \.self) { piece in
            switch piece {
            case .text(let text):
                Text(verbatim: text)
                    .font(LearnFont.code)
                    .foregroundStyle(LearnColor.textPrimary)
            case .slot(let slot):
                if payload.slots.indices.contains(slot) { picker(slot) }
            }
        }
    }

    private func picker(_ slot: Int) -> some View {
        let options = payload.slots[slot].options
        let pick = picks[slot].map { options[$0] }
        return Menu {
            ForEach(options.indices, id: \.self) { index in
                Button { picks[slot] = index } label: { Text(verbatim: options[index]) }
            }
        } label: {
            HStack(spacing: Spacing.xxs) {
                if let name = iconName(of: slot) {
                    Image(systemName: name)
                }
                if let pick {
                    Text(verbatim: pick)
                        .multilineTextAlignment(.leading)
                } else {
                    Text("Choose")
                }
                Image(systemName: "chevron.up.chevron.down")
                    .font(LearnFont.footnote)
            }
            .font(LearnFont.code.weight(.semibold))
            .foregroundStyle(LearnColor.accent)
            .frame(minHeight: Size.minTouchTarget)
        }
        .accessibilityLabel(Text("Query part \(slot + 1)"))
        .accessibilityValue(value(of: slot, pick: pick))
    }

    private func isRight(_ slot: Int) -> Bool {
        payload.answer.indices.contains(slot) && picks[slot] == payload.answer[slot]
    }

    private func iconName(of slot: Int) -> String? {
        guard result != nil else { return nil }
        return isRight(slot) ? "checkmark.circle.fill" : "xmark.circle.fill"
    }

    private func value(of slot: Int, pick: String?) -> Text {
        guard let pick else { return Text("Not chosen") }
        guard result != nil else { return Text(verbatim: pick) }
        return isRight(slot) ? Text("\(pick), correct") : Text("\(pick), incorrect")
    }

    // MARK: Rows

    private var returned: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text("Rows it returns")
                .font(LearnFont.footnote.weight(.semibold))
                .foregroundStyle(LearnColor.textSecondary)
                .accessibilityAddTraits(.isHeader)
            if let table = output?.table {
                DataTableView(table: table)
            } else if let error = output?.error {
                Label { Text(verbatim: error) } icon: { Image(systemName: "exclamationmark.triangle.fill") }
                    .font(LearnFont.callout)
                    .foregroundStyle(LearnColor.error)
            } else {
                Text("Choose every part to see the rows.")
                    .font(LearnFont.callout)
                    .foregroundStyle(LearnColor.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func check() {
        guard result == nil, output != nil else { return }
        let graded = grade(item, picks: picks.compactMap { $0 })
        result = graded
        onAnswer(graded)
    }
}

#Preview("Run the query") {
    RunQueryExerciseView(item: HandsOnPreviewData.query) { _ in }
}

#Preview("Dark") {
    RunQueryExerciseView(item: HandsOnPreviewData.query) { _ in }
        .preferredColorScheme(.dark)
}

#Preview("Largest type") {
    RunQueryExerciseView(item: HandsOnPreviewData.query) { _ in }
        .dynamicTypeSize(.accessibility5)
}
