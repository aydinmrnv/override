import Foundation

/// A small table of data: a database table, or the rows a query returns. Cells are text, as
/// they are shown.
public struct DataTable: Codable, Hashable, Sendable {
    public static let maxColumns = 5
    public static let maxRows = 8

    /// The table's name, such as `orders`. Missing for a query result.
    public let name: String?
    public let columns: [String]
    public let rows: [[String]]

    public init(name: String? = nil, columns: [String], rows: [[String]]) {
        self.name = name
        self.columns = columns
        self.rows = rows
    }

    private enum CodingKeys: String, CodingKey { case name, columns, rows }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        name = try container.decodeIfPresent(String.self, forKey: .name)
        columns = try container.decode([String].self, forKey: .columns)
        rows = try container.decode([[String]].self, forKey: .rows)
        guard (1...Self.maxColumns).contains(columns.count), rows.count <= Self.maxRows,
              rows.allSatisfy({ $0.count == columns.count })
        else {
            throw DecodingError.dataCorruptedError(
                forKey: .rows, in: container,
                debugDescription: "a table has 1 to \(Self.maxColumns) columns, at most \(Self.maxRows) rows, and one cell per column"
            )
        }
    }
}

/// One tap of a teach card's worked example (docs/05-exercise-types.md, Teach Card): a sentence
/// or two, and at most one picture. A step without a picture keeps the one before it.
public struct TeachStep: Codable, Hashable, Sendable {
    /// A path with the part the text talks about marked, such as Browser, Server, Database.
    public struct Flow: Codable, Hashable, Sendable {
        public let items: [String]
        /// Zero-based index of the marked item. Nothing is marked when missing.
        public let active: Int?
        /// The last item leads back to the first.
        public let loop: Bool?

        public init(items: [String], active: Int? = nil, loop: Bool? = nil) {
            self.items = items
            self.active = active
            self.loop = loop
        }
    }

    /// Text someone writes, such as a prompt or a memory file, with a short label.
    public struct Note: Codable, Hashable, Sendable {
        public let label: String
        public let text: String

        public init(label: String, text: String) {
            self.label = label
            self.text = text
        }
    }

    public enum Visual: Hashable, Sendable {
        case code([String], highlighted: [Int])
        case table(DataTable, highlighted: [Int])
        case flow(Flow)
        case note(Note)
        case diagram(TeachDiagram)
        case sequence(TeachSequence)
        case chart(TeachChart, highlighted: [Int])
        case scene(TeachScene)
        case map(TeachMap)
    }

    public static let maxCodeLines = 8

    /// Sums up `text` in a few words, above it. The card's own title stays when missing.
    public let title: String?
    public let text: String
    public let code: [String]?
    public let table: DataTable?
    public let flow: Flow?
    public let note: Note?
    public let diagram: TeachDiagram?
    public let sequence: TeachSequence?
    public let chart: TeachChart?
    public let scene: TeachScene?
    public let map: TeachMap?
    /// Zero-based lines of `code`, rows of `table`, or bars, parts, or lines of `chart` to highlight.
    public let highlight: [Int]?

    public init(
        title: String? = nil, text: String, code: [String]? = nil, table: DataTable? = nil, flow: Flow? = nil,
        note: Note? = nil, diagram: TeachDiagram? = nil, sequence: TeachSequence? = nil,
        chart: TeachChart? = nil, scene: TeachScene? = nil, map: TeachMap? = nil, highlight: [Int]? = nil
    ) {
        self.title = title
        self.text = text
        self.code = code
        self.table = table
        self.flow = flow
        self.note = note
        self.diagram = diagram
        self.sequence = sequence
        self.chart = chart
        self.scene = scene
        self.map = map
        self.highlight = highlight
    }

    public var visual: Visual? {
        if let code { return .code(code, highlighted: highlight ?? []) }
        if let table { return .table(table, highlighted: highlight ?? []) }
        if let flow { return .flow(flow) }
        if let note { return .note(note) }
        if let diagram { return .diagram(diagram) }
        if let sequence { return .sequence(sequence) }
        if let scene { return .scene(scene) }
        if let map { return .map(map) }
        return chart.map { .chart($0, highlighted: highlight ?? []) }
    }

    /// What is wrong with this step, or `nil`.
    var problem: String? {
        if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return "a step has no text" }
        if let title, title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return "a step title is empty" }
        let pictures = [
            code != nil, table != nil, flow != nil, note != nil, diagram != nil, sequence != nil, chart != nil, scene != nil,
            map != nil,
        ].filter { $0 }.count
        if pictures > 1 { return "a step shows one picture at most" }
        if let code, !(1...Self.maxCodeLines).contains(code.count) { return "step code has 1 to \(Self.maxCodeLines) lines" }
        if let flow {
            if flow.items.count < 2 { return "a flow has at least 2 items" }
            if let active = flow.active, !flow.items.indices.contains(active) { return "active must point at a flow item" }
        }
        if let problem = diagram?.problem ?? sequence?.problem ?? chart?.problem ?? scene?.problem ?? map?.problem { return problem }
        let highlightable = code?.count ?? table?.rows.count ?? chart?.highlightable ?? 0
        if let highlight, !highlight.allSatisfy((0..<highlightable).contains) {
            return "highlight must point at a code line, a table row, or a bar, part, or line of a chart"
        }
        return nil
    }
}

extension TeachCardPayload {
    /// The title of the page at `step` (0 is the card itself).
    public func title(at step: Int) -> String {
        guard step > 0, step <= steps.count else { return title }
        return steps[step - 1].title ?? title
    }

    /// The picture on screen at `step` (0 is the card itself): the step's own, or the last one
    /// shown before it.
    public func visual(at step: Int) -> TeachStep.Visual? {
        for index in stride(from: min(step, steps.count), to: 0, by: -1) {
            if let visual = steps[index - 1].visual { return visual }
        }
        return code.map { .code($0, highlighted: highlightLine.map { [$0] } ?? []) }
    }
}
