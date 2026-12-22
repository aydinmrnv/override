import Foundation

/// A Run the Query item.
public typealias RunQuery = ExerciseEnvelope<RunQueryPayload>

/// `runQuery` payload (docs/05-exercise-types.md, Run the Query): small tables, a query with
/// parts to choose, and the rows each combination returns. The pipeline runs every combination
/// on a real database, so the app needs no SQL engine.
public struct RunQueryPayload: ExercisePayload {
    public static let exerciseType = ExerciseType.runQuery

    /// A part of the query the learner chooses.
    public struct Slot: Codable, Hashable, Sendable {
        public let options: [String]

        public init(options: [String]) {
            self.options = options
        }
    }

    /// What one combination of options returns: rows, or the database's error.
    public struct Result: Codable, Hashable, Sendable {
        /// One option index per slot.
        public let picks: [Int]
        public let columns: [String]?
        public let rows: [[String]]?
        public let error: String?

        public init(picks: [Int], columns: [String]? = nil, rows: [[String]]? = nil, error: String? = nil) {
            self.picks = picks
            self.columns = columns
            self.rows = rows
            self.error = error
        }

        public var table: DataTable? {
            guard let columns, let rows else { return nil }
            return DataTable(columns: columns, rows: rows)
        }
    }

    /// A piece of a query line: fixed text, or the slot at this index.
    public enum Piece: Hashable, Sendable {
        case text(String)
        case slot(Int)
    }

    public let prompt: String
    public let tables: [DataTable]
    /// Lines of SQL. `{{0}}` is the first slot. At most one slot per line.
    public let query: [String]
    public let slots: [Slot]
    /// The right option index for each slot.
    public let answer: [Int]
    public let results: [Result]

    public init(prompt: String, tables: [DataTable], query: [String], slots: [Slot], answer: [Int], results: [Result]) {
        self.prompt = prompt
        self.tables = tables
        self.query = query
        self.slots = slots
        self.answer = answer
        self.results = results
    }

    /// What the query returns, once every slot has a pick.
    public func result(for picks: [Int?]) -> Result? {
        let chosen = picks.compactMap { $0 }
        guard chosen.count == slots.count else { return nil }
        return results.first { $0.picks == chosen }
    }

    /// The finished query, one string per line.
    public func sql(picks: [Int]) -> [String] {
        query.map { line in
            Self.pieces(of: line).map { piece in
                switch piece {
                case .text(let text): text
                case .slot(let slot): option(slot, picks) ?? ""
                }
            }.joined()
        }
    }

    private func option(_ slot: Int, _ picks: [Int]) -> String? {
        guard slots.indices.contains(slot), picks.indices.contains(slot),
              slots[slot].options.indices.contains(picks[slot]) else { return nil }
        return slots[slot].options[picks[slot]]
    }

    /// Splits a line at its placeholders.
    public static func pieces(of line: String) -> [Piece] {
        var pieces: [Piece] = []
        var rest = Substring(line)
        while let open = rest.range(of: "{{"), let close = rest.range(of: "}}"), open.upperBound <= close.lowerBound,
              let slot = Int(rest[open.upperBound..<close.lowerBound]) {
            if open.lowerBound > rest.startIndex { pieces.append(.text(String(rest[..<open.lowerBound]))) }
            pieces.append(.slot(slot))
            rest = rest[close.upperBound...]
        }
        if !rest.isEmpty { pieces.append(.text(String(rest))) }
        return pieces
    }
}
