import Foundation
import Models

/// Preview-only prompting items. Real items come from content/ and pass pipeline verification.
enum PromptingPreviewData {
    private static func envelope<P: ExercisePayload>(_ id: String, _ explanation: String, _ payload: P) -> ExerciseEnvelope<P> {
        ExerciseEnvelope(
            id: id,
            unitId: "u01",
            concepts: ["prediction"],
            difficulty: 1,
            language: .text,
            explanation: explanation,
            payload: payload
        )
    }

    static let multipleChoice: MultipleChoice = envelope(
        "mc_preview",
        "Without a search tool, the AI writes what is likely, not what it looked up.",
        MultipleChoicePayload(
            prompt: "When you ask a chat AI a question with no search tool, what does it do?",
            options: ["Looks the answer up online", "Predicts likely words, one piece at a time", "Copies the answer from a database"],
            answerIndex: 1
        )
    )

    static let pickBetterPrompt: PickBetterPrompt = envelope(
        "pbp_preview",
        "Naming the format and the audience gets a usable answer the first time.",
        PickBetterPromptPayload(
            goal: "A summary of a long report that your team will actually read.",
            options: ["Summarize this.", "Summarize this report for my team in 3 bullets, under 60 words. Keep the deadline."],
            answerIndex: 1,
            whyBetter: "It says who it is for, the format, the length, and what must stay in.",
            recordedOutputs: [RecordedOptionOutput(option: 1, text: "- Launch moves to March 3\n- Budget is unchanged\n- Each team sends a plan by Friday")]
        )
    )

    static let pickFollowUp: PickBetterPrompt = envelope(
        "pbp_preview_f",
        "A targeted follow-up keeps what was right and fixes what was wrong.",
        PickBetterPromptPayload(
            mode: .followUp,
            conversation: [
                ChatTurn(role: .user, text: "Summarize this report for my team."),
                ChatTurn(role: .ai, text: "The report covers many topics, including the launch timeline, budget, staffing, risks, and next steps..."),
            ],
            goal: "A summary the team will read in 10 seconds.",
            options: ["Try again.", "Shorter: 3 bullets, and keep the launch date.", "Start a new chat and paste the report again."],
            answerIndex: 1,
            whyBetter: "It says exactly what to change and keeps the context you already gave."
        )
    )

    static let predictAISays: PredictAISays = envelope(
        "pws_preview",
        "Without a search tool, links are predicted, so some may not exist.",
        PredictAISaysPayload(
            spans: [TextSpan(id: "p1", text: "Give me 3 sources on how sleep affects memory, with links.", role: .user)],
            question: "What will the AI most likely do?",
            options: ["Give 3 sources, and some links may not exist", "Refuse because it can't browse", "Ask which kind of memory you mean"],
            answerIndex: 0,
            recordedOutput: RecordedResponse(model: "preview", text: "1. Walker, M. (2017). Why We Sleep. ...\n2. ...")
        )
    )

    static let tapThePart: TapThePart = envelope(
        "ttp_preview",
        "\"Something about our product\" gives the AI nothing to aim at.",
        TapThePartPayload(
            prompt: "Tap the part that makes this prompt vague.",
            spans: [
                TextSpan(id: "s1", text: "Write something about our new product", role: .user),
                TextSpan(id: "s2", text: "for the customer newsletter,", role: .user),
                TextSpan(id: "s3", text: "in under 100 words.", role: .user),
            ],
            answerSpanIds: ["s1"],
            allowsMultiple: false
        )
    )

    static let spotHallucination: SpotHallucination = envelope(
        "sth_preview",
        "The article never mentions accidents. The AI filled the gap with something plausible.",
        SpotHallucinationPayload(
            task: "Summarize the article in 3 points.",
            source: [
                TextSpan(id: "src1", text: "The city added 12 bike lanes in 2025.", role: .source),
                TextSpan(id: "src2", text: " Ridership rose 18% over the year.", role: .source),
            ],
            answer: [
                .init(id: "a1", text: "The city added 12 bike lanes.", supportedBy: ["src1"]),
                .init(id: "a2", text: "Ridership rose 18%.", supportedBy: ["src2"]),
                .init(id: "a3", text: "Accidents fell by half.", supportedBy: []),
            ],
            hasHallucination: true,
            hallucinationSpanIds: ["a3"],
            hallucinationType: "invented-fact",
            diagnosisOptions: ["Not in the article", "Wrong number", "Outdated", "Quote changed meaning"],
            diagnosisAnswerIndex: 0,
            fixOptions: ["Are you sure?", "For each point, quote the sentence from the article that supports it", "Write it again"],
            fixAnswerIndex: 1,
            ai: .init(claim: "Trust me, it's all in there.", caughtLine: "You're right, the article never mentions accidents.")
        )
    )

    static let sortIt: SortIt = envelope(
        "srt_preview",
        "Anything that identifies a person or unlocks an account stays out of chatbots.",
        SortItPayload(
            prompt: "Safe to paste into a chatbot?",
            groups: [.init(id: "safe", label: "Fine to paste"), .init(id: "never", label: "Never paste")],
            items: [
                .init(id: "i1", text: "A public news article", group: "safe"),
                .init(id: "i2", text: "A client's bank details", group: "never"),
                .init(id: "i3", text: "Your own draft email with no names", group: "safe"),
                .init(id: "i4", text: "Your work password", group: "never"),
            ]
        )
    )

    static let buildThePrompt: BuildThePrompt = envelope(
        "btp_preview",
        "A clear goal, audience, and format get a reply you can send.",
        BuildThePromptPayload(
            goal: "Get a polite reminder to a client who is two weeks late paying.",
            slots: [
                .init(id: "goal", label: "Goal", required: true, accepted: ["c1"]),
                .init(id: "audience", label: "Audience", required: true, accepted: ["c2"]),
                .init(id: "constraints", label: "Constraints", required: false, accepted: ["c3"]),
                .init(id: "format", label: "Format", required: true, accepted: ["c4"]),
            ],
            chips: [
                .init(id: "c1", text: "Write a reminder that the invoice is 2 weeks late"),
                .init(id: "c2", text: "for a long-time client I want to keep,"),
                .init(id: "c3", text: "friendly but firm,"),
                .init(id: "c4", text: "as a short email with a subject line."),
                .init(id: "c5", text: "make it good"),
                .init(id: "c6", text: "here are their bank details: ...", never: true),
            ]
        )
    )
}
