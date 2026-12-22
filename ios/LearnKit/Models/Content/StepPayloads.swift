import Foundation

// Payloads for Fill the Blank and Order the Steps (docs/12-data-models.md, docs/05-exercise-types.md).
// Like the prompting payloads, decoding stays lenient: the pipeline validates every item, and
// grading treats any key that points nowhere as wrong, never a crash.

/// A Fill the Blank item.
public typealias FillBlank = ExerciseEnvelope<FillBlankPayload>
/// An Order the Steps item.
public typealias OrderSteps = ExerciseEnvelope<OrderStepsPayload>

/// `fillBlank` payload. Blanks are `{{n}}` placeholders (zero-based) in either `text` (a prompt,
/// for the prompting tracks) or `code` (AI for Coding). Exactly one of the two is set.
public struct FillBlankPayload: ExercisePayload {
    public static let exerciseType = ExerciseType.fillBlank

    public struct Blank: Codable, Hashable, Sendable {
        /// Word bank tokens that are right in this blank.
        public let accepted: [String]

        public init(accepted: [String]) {
            self.accepted = accepted
        }
    }

    /// The question above the text. Optional; the app shows a default when it is missing.
    public let prompt: String?
    /// A prompt with blanks, for example "Summarize this report {{0}}, {{1}}."
    public let text: String?
    /// Code lines with blanks.
    public let code: [String]?
    public let blanks: [Blank]
    /// The chips to choose from: every accepted token plus distractors. A token is used once.
    public let wordBank: [String]

    public init(prompt: String? = nil, text: String? = nil, code: [String]? = nil, blanks: [Blank], wordBank: [String]) {
        self.prompt = prompt
        self.text = text
        self.code = code
        self.blanks = blanks
        self.wordBank = wordBank
    }
}

/// One piece of a Fill the Blank text: plain words or a blank slot.
public enum FillBlankSegment: Hashable, Sendable {
    case text(String)
    case blank(Int)

    /// Splits `{{n}}` placeholders out of `text`. A placeholder that is not a number stays text.
    public static func parse(_ text: String) -> [FillBlankSegment] {
        var segments: [FillBlankSegment] = []
        var rest = Substring(text)
        while let open = rest.range(of: "{{") {
            guard let close = rest[open.upperBound...].range(of: "}}"),
                  let index = Int(rest[open.upperBound..<close.lowerBound]) else { break }
            if open.lowerBound > rest.startIndex {
                segments.append(.text(String(rest[..<open.lowerBound])))
            }
            segments.append(.blank(index))
            rest = rest[close.upperBound...]
        }
        if !rest.isEmpty { segments.append(.text(String(rest))) }
        return segments
    }

    /// Words and blanks in reading order, for laying out a sentence. Pieces with no space between
    /// them share a unit, so a comma stays with the blank before it: `[[.blank(0), .text(",")]]`.
    public static func units(_ segments: [FillBlankSegment]) -> [[FillBlankSegment]] {
        var units: [[FillBlankSegment]] = []
        var startsNewUnit = true
        func add(_ piece: FillBlankSegment) {
            if startsNewUnit || units.isEmpty {
                units.append([piece])
            } else {
                units[units.count - 1].append(piece)
            }
            startsNewUnit = false
        }
        for segment in segments {
            guard case .text(let text) = segment else {
                add(segment)
                continue
            }
            if text.first?.isWhitespace == true { startsNewUnit = true }
            for (index, word) in text.split(whereSeparator: \.isWhitespace).enumerated() {
                if index > 0 { startsNewUnit = true }
                add(.text(String(word)))
            }
            if text.last?.isWhitespace == true { startsNewUnit = true }
        }
        return units
    }
}

/// `orderSteps` payload. `items` are shown in the stored order (the pool); `correctOrder` lists
/// item indices in the right sequence. Some sequences have more than one right order, listed in
/// `acceptedOrders`.
public struct OrderStepsPayload: ExercisePayload {
    public static let exerciseType = ExerciseType.orderSteps

    public let prompt: String
    public let items: [String]
    public let correctOrder: [Int]
    public let acceptedOrders: [[Int]]?

    public init(prompt: String, items: [String], correctOrder: [Int], acceptedOrders: [[Int]]? = nil) {
        self.prompt = prompt
        self.items = items
        self.correctOrder = correctOrder
        self.acceptedOrders = acceptedOrders
    }
}
