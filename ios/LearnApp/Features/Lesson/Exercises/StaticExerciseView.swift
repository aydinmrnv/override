import Grading
import Models
import SwiftUI

/// The view for any static exercise, picked by type. Used by the lesson runner and by live
/// steps for their saved version.
struct StaticExerciseView: View {
    let exercise: Exercise
    let onAnswer: (AnswerResult) -> Void

    var body: some View {
        switch exercise {
        case .predictOutput(let item):
            PredictOutputExerciseView(item: item, onAnswer: onAnswer)
        case .tapTheLine(let item):
            TapTheLineExerciseView(item: item, onAnswer: onAnswer)
        case .multipleChoice(let item):
            MultipleChoiceExerciseView(item: item, onAnswer: onAnswer)
        case .fillBlank(let item):
            FillBlankExerciseView(item: item, onAnswer: onAnswer)
        case .orderSteps(let item):
            OrderStepsExerciseView(item: item, onAnswer: onAnswer)
        case .tapThePart(let item):
            TapThePartExerciseView(item: item, onAnswer: onAnswer)
        case .pickBetterPrompt(let item):
            PickBetterPromptExerciseView(item: item, onAnswer: onAnswer)
        case .buildThePrompt(let item):
            BuildThePromptExerciseView(item: item, onAnswer: onAnswer)
        case .predictAISays(let item):
            PredictAISaysExerciseView(item: item, onAnswer: onAnswer)
        case .spotHallucination(let item):
            SpotHallucinationExerciseView(item: item, onAnswer: onAnswer)
        case .codeReview(let item):
            CodeReviewExerciseView(item: item, onAnswer: onAnswer)
        case .systemDesign(let item):
            SystemDesignExerciseView(item: item, onAnswer: onAnswer)
        case .packContext(let item):
            PackContextExerciseView(item: item, onAnswer: onAnswer)
        case .driveAgent(let item):
            DriveAgentExerciseView(item: item, onAnswer: onAnswer)
        case .runQuery(let item):
            RunQueryExerciseView(item: item, onAnswer: onAnswer)
        }
    }
}
