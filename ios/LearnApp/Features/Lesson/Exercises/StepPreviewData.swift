import Foundation
import Models

/// Preview and test items for Fill the Blank and Order the Steps. Real items come from content/
/// and pass pipeline verification.
enum StepPreviewData {
    private static func envelope<P: ExercisePayload>(
        _ id: String, _ language: ExerciseLanguage, _ explanation: String, _ payload: P
    ) -> ExerciseEnvelope<P> {
        ExerciseEnvelope(
            id: id,
            unitId: "u01",
            concepts: ["clear-prompts"],
            difficulty: 1,
            language: language,
            explanation: explanation,
            payload: payload
        )
    }

    static let fillBlankText: FillBlank = envelope(
        "fb_preview",
        .text,
        "Saying the format and the length gets an answer your team can read in seconds.",
        FillBlankPayload(
            prompt: "Fill in the blanks so the AI knows the format and the length.",
            text: "Summarize this report for my team {{0}}, {{1}}.",
            blanks: [
                .init(accepted: ["in 3 bullets"]),
                .init(accepted: ["under 60 words"]),
            ],
            wordBank: ["make it good", "in 3 bullets", "under 60 words", "as you see fit"]
        )
    )

    static let fillBlankCode: FillBlank = envelope(
        "fb_preview_code",
        .javascript,
        "Arrays start at index 0, so the last index is length minus 1.",
        FillBlankPayload(
            code: ["let total = 0;", "for (let i = 0; i {{0}} items.length; i++) {", "  total += items[i];", "}"],
            blanks: [.init(accepted: ["<"])],
            wordBank: ["<", "<=", ">", "=="]
        )
    )

    static let orderSteps: OrderSteps = envelope(
        "ord_preview",
        .text,
        "Check the claim before you use it: find the source, open it, and compare.",
        OrderStepsPayload(
            prompt: "Put these steps for checking an AI's citation in order.",
            items: ["Compare the quote with the page", "Ask the AI for its source", "Open the link yourself"],
            correctOrder: [1, 2, 0]
        )
    )
}
