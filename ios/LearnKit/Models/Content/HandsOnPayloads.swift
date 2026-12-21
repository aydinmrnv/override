import Foundation

// Payloads for the hands-on types (docs/05-exercise-types.md, "Hands-on types"). The pipeline
// validates every item, so decoding stays lenient and grading treats a key that points nowhere
// as wrong, never a crash.

/// A System Design item.
public typealias SystemDesign = ExerciseEnvelope<SystemDesignPayload>
/// A Pack the Context item.
public typealias PackContext = ExerciseEnvelope<PackContextPayload>
/// A Drive the Agent item.
public typealias DriveAgent = ExerciseEnvelope<DriveAgentPayload>

/// What a box in a system diagram is. A struct, so a kind this build doesn't know still decodes.
public struct NodeKind: RawRepresentable, Codable, Hashable, Sendable {
    public let rawValue: String

    public init(rawValue: String) {
        self.rawValue = rawValue
    }

    public init(from decoder: any Decoder) throws {
        rawValue = try decoder.singleValueContainer().decode(String.self)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
}

/// `systemDesign` payload: one architecture diagram, three ways to play it.
public struct SystemDesignPayload: ExercisePayload {
    public static let exerciseType = ExerciseType.systemDesign

    public enum Mode: String, Codable, Hashable, Sendable {
        /// Put components into the empty slots, then watch a request run through.
        case build
        /// Tap the boxes in the order a request visits them.
        case trace
        /// Tap the box that answers the question.
        case find
    }

    public struct WrongNote: Codable, Hashable, Sendable {
        public let component: String
        public let note: String

        public init(component: String, note: String) {
            self.component = component
            self.note = note
        }
    }

    public struct Node: Codable, Hashable, Sendable, Identifiable {
        public let id: String
        public let kind: NodeKind?
        public let label: String
        /// Small second line, such as "98% CPU".
        public let detail: String?
        /// Component ids that are right here. Set only on empty slots.
        public let accepted: [String]?
        /// What happens in the run when a wrong component sits here.
        public let ifWrong: String?
        /// Sharper notes for particular wrong components.
        public let ifWrongBy: [WrongNote]?

        public init(
            id: String,
            kind: NodeKind? = nil,
            label: String,
            detail: String? = nil,
            accepted: [String]? = nil,
            ifWrong: String? = nil,
            ifWrongBy: [WrongNote]? = nil
        ) {
            self.id = id
            self.kind = kind
            self.label = label
            self.detail = detail
            self.accepted = accepted
            self.ifWrong = ifWrong
            self.ifWrongBy = ifWrongBy
        }

        public var isSlot: Bool { accepted != nil }

        /// What goes wrong with `component` in this slot.
        public func consequence(of component: String?) -> String? {
            ifWrongBy?.first { $0.component == component }?.note ?? ifWrong
        }
    }

    public struct Link: Codable, Hashable, Sendable {
        public let from: String
        public let to: String
        public let dashed: Bool?

        public init(from: String, to: String, dashed: Bool? = nil) {
            self.from = from
            self.to = to
            self.dashed = dashed
        }
    }

    public struct Component: Codable, Hashable, Sendable, Identifiable {
        public let id: String
        public let kind: NodeKind
        public let label: String

        public init(id: String, kind: NodeKind, label: String) {
            self.id = id
            self.kind = kind
            self.label = label
        }
    }

    /// One stop of a request.
    public struct Stop: Codable, Hashable, Sendable {
        public let node: String
        public let note: String

        public init(node: String, note: String) {
            self.node = node
            self.note = note
        }
    }

    public let mode: Mode
    public let prompt: String
    public let facts: [String]?
    public let nodes: [Node]
    /// Top to bottom, left to right.
    public let rows: [[String]]
    public let links: [Link]
    public let components: [Component]?
    /// The request, stop by stop: the run in `build`, the answer in `trace`.
    public let path: [Stop]?
    public let answerNodeIds: [String]?

    public init(
        mode: Mode,
        prompt: String,
        facts: [String]? = nil,
        nodes: [Node],
        rows: [[String]],
        links: [Link],
        components: [Component]? = nil,
        path: [Stop]? = nil,
        answerNodeIds: [String]? = nil
    ) {
        self.mode = mode
        self.prompt = prompt
        self.facts = facts
        self.nodes = nodes
        self.rows = rows
        self.links = links
        self.components = components
        self.path = path
        self.answerNodeIds = answerNodeIds
    }

    public var slots: [Node] { nodes.filter(\.isSlot) }
    public func node(id: String) -> Node? { nodes.first { $0.id == id } }
    public func component(id: String) -> Component? { components?.first { $0.id == id } }
}

/// `packContext` payload: choose what goes into the AI's context, or stays in a memory file,
/// within a budget.
public struct PackContextPayload: ExercisePayload {
    public static let exerciseType = ExerciseType.packContext

    public enum Unit: String, Codable, Hashable, Sendable {
        case tokens, lines
    }

    public enum Keep: String, Codable, Hashable, Sendable {
        /// Needed for the task.
        case must
        /// Fine either way.
        case ok
        /// Hurts more than it helps.
        case cut
    }

    public struct Item: Codable, Hashable, Sendable, Identifiable {
        public let id: String
        public let title: String
        public let detail: String?
        public let cost: Int
        public let keep: Keep
        /// Shown after checking.
        public let why: String

        public init(id: String, title: String, detail: String? = nil, cost: Int, keep: Keep, why: String) {
            self.id = id
            self.title = title
            self.detail = detail
            self.cost = cost
            self.keep = keep
            self.why = why
        }
    }

    public let prompt: String
    public let unit: Unit
    public let budget: Int
    /// Memory files start full and get trimmed. Context starts empty.
    public let startsFull: Bool?
    public let items: [Item]

    public init(prompt: String, unit: Unit, budget: Int, startsFull: Bool? = nil, items: [Item]) {
        self.prompt = prompt
        self.unit = unit
        self.budget = budget
        self.startsFull = startsFull
        self.items = items
    }

    /// What the chosen items cost together.
    public func cost(of ids: Set<String>) -> Int {
        items.filter { ids.contains($0.id) }.reduce(0) { $0 + $1.cost }
    }
}

/// `driveAgent` payload: a scripted coding session where the learner makes the calls.
public struct DriveAgentPayload: ExercisePayload {
    public static let exerciseType = ExerciseType.driveAgent

    public struct Event: Codable, Hashable, Sendable {
        public enum Kind: String, Codable, Hashable, Sendable {
            case says, runs, edits, output
        }

        public let kind: Kind
        public let text: String

        public init(kind: Kind, text: String) {
            self.kind = kind
            self.text = text
        }
    }

    public struct Choice: Codable, Hashable, Sendable {
        public let text: String
        /// What happens next when the learner picks this.
        public let reply: String

        public init(text: String, reply: String) {
            self.text = text
            self.reply = reply
        }
    }

    public struct Step: Codable, Hashable, Sendable {
        public let agent: [Event]
        public let question: String?
        public let choices: [Choice]
        public let answerIndex: Int

        public init(agent: [Event], question: String? = nil, choices: [Choice], answerIndex: Int) {
            self.agent = agent
            self.question = question
            self.choices = choices
            self.answerIndex = answerIndex
        }
    }

    public let task: String
    public let steps: [Step]

    public init(task: String, steps: [Step]) {
        self.task = task
        self.steps = steps
    }
}
