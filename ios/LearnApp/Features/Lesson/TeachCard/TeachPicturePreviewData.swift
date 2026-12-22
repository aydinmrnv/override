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

    static let lostAnswer = TeachSequence(
        actors: ["App", "Payment service"],
        messages: [
            .init(from: 0, to: 1, text: "charge $40"),
            .init(from: 1, to: 0, text: "paid (this gets lost)", dashed: true, lost: true),
            .init(from: 0, to: 1, text: "charge $40"),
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

    static let lookup = TeachScene(
        parts: [
            .init(id: "browser", kind: NodeKind(rawValue: "client"), label: "Browser", address: "shop.com"),
            .init(
                id: "dns", kind: NodeKind(rawValue: "dns"), label: "DNS",
                items: [
                    .init(label: "news.com", value: "198.51.100.20"),
                    .init(label: "shop.com", value: "203.0.113.7"),
                    .init(label: "taxi.com", value: "192.0.2.44"),
                ],
                marked: 1
            ),
            .init(id: "server", kind: NodeKind(rawValue: "server"), label: "Web server", detail: "203.0.113.7"),
            .init(
                id: "db", kind: NodeKind(rawValue: "database"), label: "Database",
                items: [.init(label: "Blue mug", value: "$12"), .init(label: "Green mug", value: "$14"), .init(label: "Red mug", value: "$15")]
            ),
        ],
        rows: [["browser", "dns"], ["server", "db"]],
        messages: [.init(from: "browser", to: "dns"), .init(from: "dns", to: "browser")],
        active: ["dns"]
    )

    static let waiting = TeachScene(
        parts: [
            .init(id: "browser", kind: NodeKind(rawValue: "client"), label: "Browser", address: "shop.com", text: "Your order", button: "Cancel order 5"),
            .init(id: "server", kind: NodeKind(rawValue: "server"), label: "Order server"),
        ],
        rows: [["browser"], ["server"]],
        messages: [
            .init(from: "browser", to: "server", text: "DELETE /orders/5", code: true, held: true),
            .init(from: "browser", to: "server", text: "May shop.com delete orders?"),
            .init(from: "server", to: "browser", text: "Yes"),
        ],
        active: ["browser"]
    )

    static let distance = TeachMap(
        places: [.init(name: "Paris", latitude: 48.86, longitude: 2.35), .init(name: "Sydney", latitude: -33.87, longitude: 151.21)],
        trip: .init(from: 0, to: 1), active: 1
    )

    static let copies = TeachMap(
        places: [
            .init(name: "Paris", latitude: 48.86, longitude: 2.35), .init(name: "Sydney", latitude: -33.87, longitude: 151.21),
            .init(name: "Tokyo", latitude: 35.68, longitude: 139.69), .init(name: "New York", latitude: 40.71, longitude: -74.01),
        ],
        active: 1
    )

    static let card = TeachCard(
        id: "tc_preview_0004",
        unitId: "s15",
        payload: TeachCardPayload(
            title: "Pictures",
            body: "Every kind of picture, one per step.",
            steps: [
                TeachStep(text: "The load balancer sits in front of two servers.", diagram: system),
                TeachStep(text: "The server answers with a cookie.", sequence: login),
                TeachStep(text: "With an index, the database reads one row.", chart: bars, highlight: [1]),
                TeachStep(text: "Command output takes the most space.", chart: parts, highlight: [2]),
                TeachStep(text: "A loop in a loop grows much faster.", chart: lines, highlight: [1]),
                TeachStep(text: "After the check, start again.", flow: loop),
                TeachStep(text: "DNS knows the address of shop.com.", scene: lookup),
                TeachStep(text: "The browser asks first, and the request waits.", scene: waiting),
                TeachStep(text: "The photos travel from Paris to Sydney.", map: distance),
            ]
        )
    )
}
