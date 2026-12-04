import DesignSystem
import Grading
import Models
import SwiftUI

/// Temporary (M2): plays the bundled sample lesson in order with a simple result banner.
/// Replaced by the real lesson runner in M3. Only reachable in Debug builds.
struct SampleLessonDebugView: View {
    static let lessonId = "u01-l01"

    @Environment(\.dismiss) private var dismiss

    private let lesson: Lesson?
    private let exercises: [Exercise]

    @State private var index = 0
    @State private var result: AnswerResult?
    @State private var correctCount = 0

    init(library: ContentLibrary = .bundled()) {
        let lesson = library.lessons[Self.lessonId]
        self.lesson = lesson
        self.exercises = lesson.map(library.playableExercises(in:)) ?? []
    }

    var body: some View {
        NavigationStack {
            content
                .background(LearnColor.background)
                .navigationTitle(navigationTitle)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Close", systemImage: "xmark") { dismiss() }
                    }
                }
        }
    }

    @ViewBuilder
    private var content: some View {
        if exercises.isEmpty {
            PlaceholderContent(
                systemImage: "exclamationmark.triangle",
                title: Text("No sample lesson"),
                message: Text("The bundled sample lesson could not be loaded.")
            )
            .padding(Spacing.screen)
        } else if index < exercises.count {
            exerciseView(exercises[index])
                .id(exercises[index].id)
                .safeAreaInset(edge: .bottom) {
                    if let result {
                        DebugResultBanner(result: result, onContinue: next)
                    }
                }
        } else {
            finished
        }
    }

    @ViewBuilder
    private func exerciseView(_ exercise: Exercise) -> some View {
        switch exercise {
        case .predictOutput(let item):
            PredictOutputExerciseView(item: item, onAnswer: record)
        case .tapTheLine(let item):
            TapTheLineExerciseView(item: item, onAnswer: record)
        }
    }

    private var finished: some View {
        VStack(spacing: Spacing.md) {
            PlaceholderContent(
                systemImage: "checkmark.seal",
                title: Text("Sample lesson done"),
                message: Text("\(correctCount) of \(exercises.count) correct")
            )
            PrimaryButton("Play again", action: restart)
        }
        .padding(Spacing.screen)
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private var navigationTitle: Text {
        guard index < exercises.count, !exercises.isEmpty else { return Text(verbatim: lesson?.title ?? "") }
        return Text("Exercise \(index + 1) of \(exercises.count)")
    }

    private func record(_ answer: AnswerResult) {
        result = answer
        if answer.isCorrect { correctCount += 1 }
    }

    private func next() {
        result = nil
        index += 1
    }

    private func restart() {
        result = nil
        correctCount = 0
        index = 0
    }
}

#Preview("Light") { SampleLessonDebugView(library: DebugPreviewLibrary.sample) }

#Preview("Dark") { SampleLessonDebugView(library: DebugPreviewLibrary.sample).preferredColorScheme(.dark) }

#Preview("Largest Dynamic Type") {
    SampleLessonDebugView(library: DebugPreviewLibrary.sample).dynamicTypeSize(.accessibility5)
}

/// Previews read the app's bundled content.
private enum DebugPreviewLibrary {
    static var sample: ContentLibrary { .bundled() }
}
