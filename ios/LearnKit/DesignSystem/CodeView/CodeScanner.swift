import Foundation

/// Character cursor over one line, collecting tokens. Adjacent tokens of the same
/// kind are merged (blanks never merge).
struct CodeScanner {
    let chars: [Character]
    var index = 0
    private(set) var tokens: [CodeToken] = []

    init(_ line: String) {
        chars = Array(line)
    }

    var isAtEnd: Bool { index >= chars.count }

    func peek(_ offset: Int = 0) -> Character? {
        let position = index + offset
        return position < chars.count ? chars[position] : nil
    }

    func hasPrefix(_ prefix: String) -> Bool {
        var position = index
        for character in prefix {
            guard position < chars.count, chars[position] == character else { return false }
            position += 1
        }
        return true
    }

    /// The next character at or after the cursor that is not whitespace.
    func nextNonWhitespace() -> Character? {
        var position = index
        while position < chars.count, chars[position].isWhitespace { position += 1 }
        return position < chars.count ? chars[position] : nil
    }

    mutating func advance(while predicate: (Character) -> Bool) {
        while let character = peek(), predicate(character) { index += 1 }
    }

    /// Emits the characters from `start` up to the cursor as one token.
    mutating func emit(_ kind: CodeToken.Kind, from start: Int) {
        let end = min(index, chars.count)
        guard end > start else { return }
        append(CodeToken(kind, String(chars[start..<end])))
    }

    mutating func append(_ token: CodeToken) {
        if case .blank = token.kind {
            tokens.append(token)
            return
        }
        if let last = tokens.last, last.kind == token.kind {
            tokens[tokens.count - 1].text += token.text
        } else {
            tokens.append(token)
        }
    }

    /// Consumes up to and including `marker`, emitting everything from `start` as `kind`.
    /// Returns false if the line ended first (the construct continues on the next line).
    mutating func consume(through marker: String, as kind: CodeToken.Kind, from start: Int) -> Bool {
        while !isAtEnd {
            if hasPrefix(marker) {
                index += marker.count
                emit(kind, from: start)
                return true
            }
            index += 1
        }
        emit(kind, from: start)
        return false
    }

    enum StringEnd { case closed, lineEnded, blank }

    /// Consumes a string body up to and including the closing `quote`, honoring
    /// backslash escapes. Stops early (before it) at a `{{n}}` blank inside the string.
    mutating func consumeStringBody(closing quote: Character) -> StringEnd {
        while let character = peek() {
            if character == "\\" {
                index = min(index + 2, chars.count)
                continue
            }
            if character == "{", isBlankAhead() { return .blank }
            index += 1
            if character == quote { return .closed }
        }
        return .lineEnded
    }

    /// Whether a valid `{{n}}` placeholder starts at the cursor.
    func isBlankAhead() -> Bool {
        var copy = self
        return copy.consumeBlank()
    }

    /// Consumes a `{{n}}` blank placeholder if one starts at the cursor.
    mutating func consumeBlank() -> Bool {
        guard hasPrefix("{{") else { return false }
        var position = index + 2
        var digits = ""
        while position < chars.count, chars[position].isASCIIDigit {
            digits.append(chars[position])
            position += 1
        }
        guard !digits.isEmpty, let number = Int(digits),
              position + 1 < chars.count, chars[position] == "}", chars[position + 1] == "}"
        else { return false }
        index = position + 2
        append(CodeToken(.blank(number), ""))
        return true
    }
}

extension Character {
    var isASCIIDigit: Bool { isASCII && isNumber }
    var isASCIIHexDigit: Bool { isASCII && isHexDigit }
}
