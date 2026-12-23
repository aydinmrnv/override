import Foundation

/// The real things a story is about, and what moves between them (docs/05-exercise-types.md,
/// "Pictures"): a browser with the page the visitor sees, a server with the list it looks in,
/// a database with its rows. Several steps show the same scene, changed a little each time.
public struct TeachScene: Codable, Hashable, Sendable {
    /// One line of a list, such as a name and its address.
    public struct Item: Codable, Hashable, Sendable {
        public let label: String
        public let value: String?

        public init(label: String, value: String? = nil) {
            self.label = label
            self.value = value
        }
    }

    public struct Part: Codable, Hashable, Sendable, Identifiable {
        public let id: String
        public let kind: NodeKind
        public let label: String
        /// Makes this part a browser window, with this in its address bar.
        public let address: String?
        /// One thing that belongs to the part, set in code type: an IP address, a stored cookie.
        public let detail: String?
        public let text: String?
        public let items: [Item]?
        /// Zero-based index of the item the text talks about.
        public let marked: Int?
        /// A button on the page of a browser window.
        public let button: String?

        public init(
            id: String, kind: NodeKind, label: String, address: String? = nil, detail: String? = nil,
            text: String? = nil, items: [Item]? = nil, marked: Int? = nil, button: String? = nil
        ) {
            self.id = id
            self.kind = kind
            self.label = label
            self.address = address
            self.detail = detail
            self.text = text
            self.items = items
            self.marked = marked
            self.button = button
        }
    }

    public struct Message: Codable, Hashable, Sendable {
        public let from: String
        public let to: String
        /// What is said. Missing between two parts side by side, where only the arrow fits.
        public let text: String?
        /// Sent word for word, so set in code type.
        public let code: Bool?
        /// Not sent yet: it waits for something.
        public let held: Bool?

        public init(from: String, to: String, text: String? = nil, code: Bool? = nil, held: Bool? = nil) {
            self.from = from
            self.to = to
            self.text = text
            self.code = code
            self.held = held
        }
    }

    public static let maxItems = 4
    public static let maxMessages = 4

    public let parts: [Part]
    /// Top to bottom, one or two parts each.
    public let rows: [[String]]
    /// In the order they happen.
    public let messages: [Message]?
    /// Ids of the parts the text talks about.
    public let active: [String]?

    public init(parts: [Part], rows: [[String]], messages: [Message]? = nil, active: [String]? = nil) {
        self.parts = parts
        self.rows = rows
        self.messages = messages
        self.active = active
    }

    /// Between which places a message moves.
    public enum Route: Hashable, Sendable {
        /// Between the two parts of a row.
        case across(row: Int)
        /// Between a row and the next one, in one of two columns, or in the middle (`nil`).
        case down(row: Int, column: Int?)
    }

    /// Where `message` is drawn, or `nil` when its two parts are not next to each other.
    public func route(of message: Message) -> Route? {
        guard let from = place(of: message.from), let to = place(of: message.to), from != to else { return nil }
        if from.row == to.row { return .across(row: from.row) }
        guard abs(from.row - to.row) == 1 else { return nil }
        let columns = [from, to].filter { rows[$0.row].count > 1 }.map(\.column)
        guard Set(columns).count <= 1 else { return nil }
        return .down(row: min(from.row, to.row), column: columns.first)
    }

    private struct Place: Hashable {
        let row: Int
        let column: Int
    }

    private func place(of id: String) -> Place? {
        for (row, ids) in rows.enumerated() {
            if let column = ids.firstIndex(of: id) { return Place(row: row, column: column) }
        }
        return nil
    }

    /// What is wrong with this picture, or `nil`.
    var problem: String? {
        let ids = Set(parts.map(\.id))
        if !(2...4).contains(parts.count) || ids.count != parts.count { return "a scene has 2 to 4 parts with their own ids" }
        if rows.joined().sorted() != ids.sorted() || !rows.allSatisfy({ (1...2).contains($0.count) }) {
            return "scene rows place every part exactly once, 1 or 2 per row"
        }
        for part in parts {
            let count = part.items?.count ?? 0
            if count > Self.maxItems { return "a part lists at most \(Self.maxItems) items" }
            if let marked = part.marked, !(0..<count).contains(marked) { return "marked must point at an item" }
            if part.button != nil, part.address == nil { return "only a browser window has a button" }
        }
        let messages = messages ?? []
        if messages.count > Self.maxMessages { return "a scene has at most \(Self.maxMessages) messages" }
        for message in messages {
            switch route(of: message) {
            case nil: return "a message goes between two parts next to each other"
            case .across where message.text != nil: return "a message between parts side by side has no text"
            case .down where message.text == nil: return "a message between rows needs text"
            default: break
            }
        }
        if !(active ?? []).allSatisfy(ids.contains) { return "active must name parts of the scene" }
        return nil
    }
}
