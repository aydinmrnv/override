import Foundation

/// The language a code snippet is written in. Decides how `CodeTokenizer` highlights it
/// and how some symbols are spoken by VoiceOver.
public enum CodeLanguage: String, Sendable, CaseIterable, Codable {
    case javascript
    case html
    case css
    /// No highlighting (blanks still render). Used for languages without a tokenizer yet.
    case plainText
}

/// One highlighted run of a code line.
public struct CodeToken: Equatable, Sendable {
    public enum Kind: Equatable, Sendable {
        case plain
        case keyword
        case string
        case number
        case comment
        case function
        case punctuation
        /// A Fill the Blank slot, written `{{0}}` in authored code (docs/12-data-models.md).
        /// The payload is the zero-based blank index.
        case blank(Int)
    }

    public var kind: Kind
    public var text: String

    public init(_ kind: Kind, _ text: String) {
        self.kind = kind
        self.text = text
    }
}

/// Pure selection logic for `CodeBlock`'s tappable lines mode.
public enum CodeLineSelection {
    /// Returns the selection after the learner taps `line`.
    ///
    /// Single select: tapping a new line replaces the selection, tapping the selected line clears it.
    /// Multi select: tapping toggles the line.
    public static func toggling(_ line: Int, in selection: Set<Int>, allowsMultiple: Bool) -> Set<Int> {
        if allowsMultiple {
            var result = selection
            if result.contains(line) { result.remove(line) } else { result.insert(line) }
            return result
        }
        return selection == [line] ? [] : [line]
    }
}
