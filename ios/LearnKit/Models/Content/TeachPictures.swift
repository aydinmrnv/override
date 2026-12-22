import Foundation

// The drawn pictures of a teach card's worked example (docs/05-exercise-types.md, "Pictures").
// Each one is data. The app draws it, so it follows dark mode, text size, and VoiceOver.

/// Boxes joined by arrows: a system, a tree, a graph, a set of tables.
public struct TeachDiagram: Codable, Hashable, Sendable {
    public let nodes: [SystemDesignPayload.Node]
    /// Top to bottom, left to right.
    public let rows: [[String]]
    public let links: [SystemDesignPayload.Link]
    /// Ids of the boxes the text talks about.
    public let active: [String]?

    public init(
        nodes: [SystemDesignPayload.Node], rows: [[String]], links: [SystemDesignPayload.Link], active: [String]? = nil
    ) {
        self.nodes = nodes
        self.rows = rows
        self.links = links
        self.active = active
    }

    /// What is wrong with this picture, or `nil`.
    var problem: String? {
        let ids = Set(nodes.map(\.id))
        if nodes.count < 2 || ids.count != nodes.count { return "a diagram has at least 2 nodes with their own ids" }
        if rows.joined().sorted() != ids.sorted() { return "diagram rows place every node exactly once" }
        if !links.allSatisfy({ $0.from != $0.to && ids.contains($0.from) && ids.contains($0.to) }) {
            return "diagram links join two different nodes"
        }
        if !(active ?? []).allSatisfy(ids.contains) { return "active must name diagram nodes" }
        return nil
    }
}

/// Who says what to whom, from top to bottom: a request and its response, two agents, two users
/// writing at the same time.
public struct TeachSequence: Codable, Hashable, Sendable {
    public struct Message: Codable, Hashable, Sendable {
        /// Zero-based indices of `actors`.
        public let from: Int
        public let to: Int
        public let text: String
        /// An answer.
        public let dashed: Bool?
        /// Never arrives: the arrow stops halfway at a cross. The text says so too.
        public let lost: Bool?

        public init(from: Int, to: Int, text: String, dashed: Bool? = nil, lost: Bool? = nil) {
            self.from = from
            self.to = to
            self.text = text
            self.dashed = dashed
            self.lost = lost
        }
    }

    public let actors: [String]
    public let messages: [Message]
    /// Zero-based index of the message the text talks about.
    public let active: Int?

    public init(actors: [String], messages: [Message], active: Int? = nil) {
        self.actors = actors
        self.messages = messages
        self.active = active
    }

    var problem: String? {
        if !(2...3).contains(actors.count) { return "a sequence has 2 or 3 actors" }
        if messages.isEmpty { return "a sequence has at least 1 message" }
        if !messages.allSatisfy({ $0.from != $0.to && actors.indices.contains($0.from) && actors.indices.contains($0.to) }) {
            return "a message goes from one actor to another"
        }
        if let active, !messages.indices.contains(active) { return "active must point at a message" }
        return nil
    }
}

/// Numbers as a picture. `basis` says where the numbers come from, and the app always shows it.
public struct TeachChart: Codable, Hashable, Sendable {
    public enum Kind: String, Codable, Hashable, Sendable {
        /// Compare amounts.
        case bar
        /// How an amount grows or changes.
        case line
        /// How a whole splits up.
        case parts
    }

    public enum Basis: String, Codable, Hashable, Sendable {
        /// Published numbers. `source` links to them.
        case source
        /// Worked out from a rule. `note` says how.
        case calculated
        /// Made up to show the idea.
        case example
    }

    public struct Series: Codable, Hashable, Sendable {
        /// Needed when a chart has two series.
        public let name: String?
        public let values: [Double]

        public init(name: String? = nil, values: [Double]) {
            self.name = name
            self.values = values
        }
    }

    public let kind: Kind
    public let title: String
    /// Shown with every value, such as `ms`, `%`, or `$`.
    public let unit: String?
    /// One per bar or part, or the points along the bottom of a line chart.
    public let labels: [String]
    /// What the labels of a line chart count, such as `Items`.
    public let xLabel: String?
    /// One series for bars and parts, one or two for lines.
    public let series: [Series]
    public let basis: Basis
    public let source: BasedOn?
    public let note: String?

    public init(
        kind: Kind, title: String, unit: String? = nil, labels: [String], xLabel: String? = nil,
        series: [Series], basis: Basis, source: BasedOn? = nil, note: String? = nil
    ) {
        self.kind = kind
        self.title = title
        self.unit = unit
        self.labels = labels
        self.xLabel = xLabel
        self.series = series
        self.basis = basis
        self.source = source
        self.note = note
    }

    /// How many things `highlight` can point at: bars, parts, or lines.
    var highlightable: Int { kind == .line ? series.count : labels.count }

    var problem: String? {
        if labels.count < 2 || series.isEmpty { return "a chart has at least 2 labels and a series" }
        if series.count > (kind == .line ? 2 : 1) { return "a line chart has 1 or 2 series, other charts 1" }
        if !series.allSatisfy({ $0.values.count == labels.count && $0.values.allSatisfy { $0 >= 0 } }) {
            return "a series has one value per label, never below 0"
        }
        if !series.contains(where: { $0.values.contains { $0 > 0 } }) { return "a chart has a value above 0" }
        if basis == .source, source == nil { return "a chart with published numbers names its source" }
        if basis == .calculated, note == nil { return "a calculated chart says how" }
        return nil
    }

    /// A value with its unit: `$40`, `12%`, `4x`, `1,200 ms`. From a billion on
    /// it is in words (`164.1 billion`): long rows of zeros are hard to read and don't fit.
    public func text(for value: Double) -> String {
        let number = switch value {
        case 1e12...: "\((value / 1e12).formatted(.number.precision(.fractionLength(0...1)))) trillion"
        case 1e9...: "\((value / 1e9).formatted(.number.precision(.fractionLength(0...1)))) billion"
        default: value.formatted()
        }
        return switch unit {
        case nil: number
        case "$": "$\(number)"
        case "%", "x": "\(number)\(unit ?? "")"
        case let unit?: "\(number) \(unit)"
        }
    }
}
