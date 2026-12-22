import Foundation
import Models

/// Preview, test, and UI test items for the hands-on types. Real items come from content/ and
/// pass pipeline verification.
enum HandsOnPreviewData {
    private static func envelope<P: ExercisePayload>(_ id: String, _ explanation: String, _ payload: P) -> ExerciseEnvelope<P> {
        ExerciseEnvelope(
            id: id,
            unitId: "s01",
            concepts: ["system-design"],
            difficulty: 1,
            language: .text,
            explanation: explanation,
            payload: payload
        )
    }

    static let build: SystemDesign = envelope(
        "sd_preview_build",
        "A cache answers repeat reads from memory, so the database only does the work once.",
        SystemDesignPayload(
            mode: .build,
            prompt: "The product page is slow at noon. Finish the design so it stays fast.",
            facts: ["1,000 reads for every change", "One app server is at 95% CPU"],
            nodes: [
                .init(id: "phone", kind: NodeKind(rawValue: "client"), label: "Shopper"),
                .init(id: "front", label: "Spread the load", accepted: ["lb"], ifWrong: "All traffic still lands on one server."),
                .init(id: "app1", kind: NodeKind(rawValue: "server"), label: "App server 1"),
                .init(id: "app2", kind: NodeKind(rawValue: "server"), label: "App server 2"),
                .init(
                    id: "fast", label: "Check first", accepted: ["cache"], ifWrong: "Every read still hits the database.",
                    ifWrongBy: [.init(component: "queue", note: "A queue is for work that can wait. The shopper is waiting now.")]
                ),
                .init(id: "db", kind: NodeKind(rawValue: "database"), label: "Database"),
            ],
            rows: [["phone"], ["front"], ["app1", "app2"], ["fast", "db"]],
            links: [
                .init(from: "phone", to: "front"), .init(from: "front", to: "app1"), .init(from: "front", to: "app2"),
                .init(from: "app1", to: "fast"), .init(from: "app2", to: "fast"), .init(from: "fast", to: "db", dashed: true),
            ],
            components: [
                .init(id: "queue", kind: NodeKind(rawValue: "queue"), label: "Queue"),
                .init(id: "cache", kind: NodeKind(rawValue: "cache"), label: "Cache"),
                .init(id: "lb", kind: NodeKind(rawValue: "loadBalancer"), label: "Load balancer"),
            ],
            path: [
                .init(node: "phone", note: "Opens the product page"),
                .init(node: "front", note: "Picks the server with room"),
                .init(node: "app2", note: "Needs product 42"),
                .init(node: "fast", note: "Has product 42 in memory"),
            ]
        )
    )

    static let trace: SystemDesign = envelope(
        "sd_preview_trace",
        "The browser never talks to the database. The API sits between them and checks who is asking.",
        SystemDesignPayload(
            mode: .trace,
            prompt: "Someone taps Buy. Follow the request.",
            nodes: [
                .init(id: "phone", kind: NodeKind(rawValue: "client"), label: "Browser"),
                .init(id: "api", kind: NodeKind(rawValue: "server"), label: "API"),
                .init(id: "db", kind: NodeKind(rawValue: "database"), label: "Database"),
                .init(id: "logs", kind: NodeKind(rawValue: "storage"), label: "Old backups"),
            ],
            rows: [["phone"], ["api"], ["db", "logs"]],
            links: [.init(from: "phone", to: "api"), .init(from: "api", to: "db"), .init(from: "db", to: "logs", dashed: true)],
            path: [
                .init(node: "phone", note: "Sends POST /orders"),
                .init(node: "api", note: "Checks the user and the price"),
                .init(node: "db", note: "Saves the order"),
            ]
        )
    )

    static let find: SystemDesign = envelope(
        "sd_preview_find",
        "The servers have room to spare. The database is at its limit, so more servers would only make it worse.",
        SystemDesignPayload(
            mode: .find,
            prompt: "Pages take 6 seconds. Tap the bottleneck.",
            nodes: [
                .init(id: "lb", kind: NodeKind(rawValue: "loadBalancer"), label: "Load balancer", detail: "5% CPU"),
                .init(id: "a", kind: NodeKind(rawValue: "server"), label: "Server 1", detail: "20% CPU"),
                .init(id: "b", kind: NodeKind(rawValue: "server"), label: "Server 2", detail: "22% CPU"),
                .init(id: "db", kind: NodeKind(rawValue: "database"), label: "Database", detail: "99% CPU"),
            ],
            rows: [["lb"], ["a", "b"], ["db"]],
            links: [.init(from: "lb", to: "a"), .init(from: "lb", to: "b"), .init(from: "a", to: "db"), .init(from: "b", to: "db")],
            answerNodeIds: ["db"]
        )
    )

    static let pack: PackContext = envelope(
        "ctx_preview",
        "Give the AI the failing test, the code it runs, and the error. Everything else is noise.",
        PackContextPayload(
            prompt: "The login test fails. Pack what the AI needs to fix it.",
            unit: .tokens,
            budget: 8_000,
            items: [
                .init(id: "test", title: "login.test.ts", detail: "The failing test", cost: 1_200, keep: .must, why: "Says exactly what should happen."),
                .init(id: "code", title: "auth/session.ts", detail: "The code it runs", cost: 2_400, keep: .must, why: "The bug is most likely in here."),
                .init(id: "error", title: "The error output", cost: 600, keep: .must, why: "Points at the line that broke."),
                .init(id: "lock", title: "package-lock.json", detail: "Every installed package", cost: 7_000, keep: .cut, why: "Thousands of lines, nothing about login."),
                .init(id: "readme", title: "README.md", detail: "How to run the app", cost: 900, keep: .ok, why: "Harmless, but not needed here."),
            ]
        )
    )

    static let memory: PackContext = envelope(
        "ctx_preview_memory",
        "Keep what the AI can't work out from the code. Cut what it can read for itself.",
        PackContextPayload(
            prompt: "This CLAUDE.md is too long. Cut the lines that don't earn their place.",
            unit: .lines,
            budget: 3,
            startsFull: true,
            items: [
                .init(id: "l1", title: "Run one test: pnpm vitest run <file>", cost: 1, keep: .must, why: "The AI needs this to check its work."),
                .init(id: "l2", title: "src/ contains the source code", cost: 1, keep: .cut, why: "The AI can see that."),
                .init(id: "l3", title: "src/legacy/ is live, don't copy its patterns", cost: 1, keep: .must, why: "The code alone would mislead it."),
                .init(id: "l4", title: "Write clean code", cost: 1, keep: .cut, why: "Too vague to follow or check."),
            ]
        )
    )

    static let drive: DriveAgent = envelope(
        "drv_preview",
        "An agent says done when the work looks done. A check that passes or fails tells you both.",
        DriveAgentPayload(
            task: "You asked an agent to fix a coupon bug in the cart.",
            steps: [
                .init(
                    agent: [
                        .init(kind: .edits, text: "cart.ts  +4 -2"),
                        .init(kind: .says, text: "Fixed! The coupon now applies correctly."),
                    ],
                    choices: [
                        .init(text: "Great, merge it.", reply: "Nobody ran it. A $10 coupon now takes off $20."),
                        .init(text: "Run the cart tests and show me the output.", reply: "It runs them: 2 failed. Now it has something to fix."),
                    ],
                    answerIndex: 1
                ),
                .init(
                    agent: [
                        .init(kind: .runs, text: "pnpm vitest run cart.test.ts"),
                        .init(kind: .output, text: "2 failed, 14 passed"),
                    ],
                    choices: [
                        .init(text: "Fix the code, not the tests. Keep going until they pass.", reply: "16 passed. The coupon applies once."),
                        .init(text: "Delete the failing tests.", reply: "Green, and still broken."),
                    ],
                    answerIndex: 0
                ),
            ]
        )
    )

    static let query: RunQuery = envelope(
        "rq_preview",
        "WHERE keeps the rows that match. Here that is only Ana.",
        RunQueryPayload(
            prompt: "Show the names of customers in Oslo.",
            tables: [DataTable(name: "customers", columns: ["id", "name", "city"], rows: [["1", "Ana", "Oslo"], ["2", "Ben", "Rome"]])],
            query: ["SELECT {{0}}", "FROM customers", "WHERE {{1}};"],
            slots: [.init(options: ["name", "city"]), .init(options: ["city = 'Oslo'", "city = 'Rome'"])],
            answer: [0, 0],
            results: [
                .init(picks: [0, 0], columns: ["name"], rows: [["Ana"]]),
                .init(picks: [0, 1], columns: ["name"], rows: [["Ben"]]),
                .init(picks: [1, 0], columns: ["city"], rows: [["Oslo"]]),
                .init(picks: [1, 1], columns: ["city"], rows: [["Rome"]]),
            ]
        )
    )

    /// A lesson that holds only `item`.
    static func lesson(with item: LessonItem) -> Lesson {
        let ref: LessonExerciseRef = switch item {
        case .teachCard(let card): .teachCard(id: card.id)
        case .exercise(let exercise): .staticExercise(id: exercise.id)
        case .live(let step): .staticExercise(id: step.id)
        }
        return Lesson(
            id: "preview", unitId: "s01", title: "Preview", step: .learnByHand,
            estimatedMinutes: 1, exercises: [ref]
        )
    }

    /// `exercise(named:)`, "teach" for a worked example card, or any item by its content id.
    static func item(named name: String) -> LessonItem? {
        if name == "teach" { return .teachCard(TeachCardPreviewData.workedExample) }
        if let exercise = exercise(named: name) { return .exercise(exercise) }
        let content = ContentLibrary.bundled()
        return content.exercises[name].map(LessonItem.exercise) ?? content.teachCards[name].map(LessonItem.teachCard)
    }

    /// Items the UI tests open on their own with `-UITestExercise <name>`.
    static func exercise(named name: String) -> Exercise? {
        switch name {
        case "build": .systemDesign(build)
        case "trace": .systemDesign(trace)
        case "find": .systemDesign(find)
        case "pack": .packContext(pack)
        case "memory": .packContext(memory)
        case "drive": .driveAgent(drive)
        case "query": .runQuery(query)
        case "buildPrompt": .buildThePrompt(PromptingPreviewData.buildThePrompt)
        case "pickPrompt": .pickBetterPrompt(PromptingPreviewData.pickBetterPrompt)
        case "tapLine": .tapTheLine(ExercisePreviewData.tapTheLine)
        case "fill": .fillBlank(StepPreviewData.fillBlankText)
        case "order": .orderSteps(StepPreviewData.orderSteps)
        case "fillCode": .fillBlank(StepPreviewData.fillBlankCode)
        case "codeReview": .codeReview(ExercisePreviewData.codeReview)
        case "hallucination": .spotHallucination(PromptingPreviewData.spotHallucination)
        default: nil
        }
    }
}
