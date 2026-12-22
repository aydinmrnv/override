import Foundation
import Models

/// Sample pictures for previews, UI tests, and unit tests.
nonisolated enum TeachPicturePreviewData {
    static let system = TeachDiagram(
        nodes: [
            .init(id: "phone", kind: NodeKind(rawValue: "client"), label: "Phones"),
            .init(id: "lb", kind: NodeKind(rawValue: "loadBalancer"), label: "Load balancer"),
            .init(id: "a", kind: NodeKind(rawValue: "server"), label: "Server A"),
            .init(id: "b", kind: NodeKind(rawValue: "server"), label: "Server B"),
            .init(id: "db", kind: NodeKind(rawValue: "database"), label: "Database", detail: "one copy of the data"),
        ],
        rows: [["phone"], ["lb"], ["a", "b"], ["db"]],
        links: [
            .init(from: "phone", to: "lb"), .init(from: "lb", to: "a"), .init(from: "lb", to: "b"),
            .init(from: "a", to: "db"), .init(from: "b", to: "db"),
        ],
        active: ["lb"]
    )

    static let request = TeachSequence(
        actors: ["Browser", "Server"],
        messages: [.init(from: 0, to: 1, text: "GET /notes/5"), .init(from: 1, to: 0, text: "200 OK, the note", dashed: true)],
        active: 1
    )

    static let login = TeachSequence(
        actors: ["Browser", "Server", "Database"],
        messages: [
            .init(from: 0, to: 1, text: "Log in as Ana"),
            .init(from: 1, to: 2, text: "Save session a3fWa"),
            .init(from: 1, to: 0, text: "Cookie: a3fWa", dashed: true),
        ],
        active: 2
    )

    static let bars = TeachChart(
        kind: .bar, title: "Rows read to find one customer", labels: ["Without an index", "With an index"],
        series: [.init(values: [2_000_000, 1])], basis: .example
    )

    static let parts = TeachChart(
        kind: .parts, title: "What fills the context window", unit: "%",
        labels: ["Your prompt", "Files it opened", "Command output", "The chat so far"],
        series: [.init(values: [5, 30, 45, 20])], basis: .example
    )

    static let lines = TeachChart(
        kind: .line, title: "Steps to finish", labels: ["10", "20", "30", "40"], xLabel: "Items in the list",
        series: [.init(name: "One loop", values: [10, 20, 30, 40]), .init(name: "A loop in a loop", values: [100, 400, 900, 1_600])],
        basis: .calculated, note: "n steps, and n times n steps"
    )

    static let loop = TeachStep.Flow(items: ["Read the code", "Make a change", "Run a check"], active: 0, loop: true)

    static let card = TeachCard(
        id: "tc_preview_0004",
        unitId: "s15",
        payload: TeachCardPayload(
            title: "Pictures",
            body: "Every kind of picture, one per step.",
            steps: [
                TeachStep(text: "A diagram.", diagram: system),
                TeachStep(text: "Messages.", sequence: login),
                TeachStep(text: "Bars.", chart: bars, highlight: [1]),
                TeachStep(text: "Parts.", chart: parts, highlight: [2]),
                TeachStep(text: "Lines.", chart: lines, highlight: [1]),
                TeachStep(text: "A loop.", flow: loop),
            ]
        )
    )
}
