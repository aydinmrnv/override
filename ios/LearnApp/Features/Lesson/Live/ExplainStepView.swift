import DesignSystem
import Grading
import Models
import SwiftUI

/// The live Explain step of Spot the Hallucination (docs/19-screens.md, S22): one sentence on
/// why the claim is wrong, graded by `/ai/explain-bug` against the item's stored explanation
/// and rubric (tier C). Same result card as Teach It Back. Never costs a heart and adds no XP
/// of its own.
struct ExplainStepView: View {
    let item: RubricItem
    let stepId: String
    let cost: Int
    let grade: (String) async throws(LiveAIFailure) -> RubricResponse
    let onResult: (RubricResponse, AnswerResult, Int) -> Void
    let onFailure: (LiveAIFailure) -> Void
    let onContinue: () -> Void

    var body: some View {
        TeachItBackView(
            item: item,
            stepId: stepId,
            cost: cost,
            grade: grade,
            onResult: onResult,
            onFailure: onFailure,
            onContinue: onContinue,
            sendTitle: "Send to the AI",
            xp: { _ in 0 }
        )
    }
}

#Preview("Light") {
    ExplainStepView(
        item: LivePreviewData.explain,
        stepId: "live.explain.preview",
        cost: 1,
        grade: LivePreviewData.grade(.partial),
        onResult: { _, _, _ in },
        onFailure: { _ in },
        onContinue: {}
    )
}

#Preview("Dark, largest type") {
    ExplainStepView(
        item: LivePreviewData.explain,
        stepId: "live.explain.preview",
        cost: 1,
        grade: LivePreviewData.grade(.fail),
        onResult: { _, _, _ in },
        onFailure: { _ in },
        onContinue: {}
    )
    .preferredColorScheme(.dark)
    .dynamicTypeSize(.accessibility5)
}
