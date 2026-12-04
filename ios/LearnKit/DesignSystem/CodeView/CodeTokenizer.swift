import Foundation

/// A small, dependency-free syntax highlighter for JavaScript, HTML, and CSS
/// (docs/10-ios-app.md, CodeView). It is deliberately simple: keywords, strings,
/// numbers, comments, functions, and punctuation. It never decides correctness.
///
/// Tokenize whole snippets with `tokenize(lines:)` so constructs that span lines
/// (block comments, template literals, open HTML tags, CSS blocks) stay highlighted.
public struct CodeTokenizer: Sendable {
    public let language: CodeLanguage

    public init(language: CodeLanguage) {
        self.language = language
    }

    /// Tokenizes a snippet line by line, carrying state across lines.
    public func tokenize(lines: [String]) -> [[CodeToken]] {
        var state = State()
        return lines.map { tokenize($0, state: &state) }
    }

    /// Tokenizes a single line with no state from earlier lines.
    public func tokenize(line: String) -> [CodeToken] {
        var state = State()
        return tokenize(line, state: &state)
    }

    /// State that carries from one line to the next.
    struct State {
        /// The marker that closes an unfinished block comment (`*/` or `-->`).
        var openCommentEnd: String?
        /// Inside a string interrupted by a blank or (for template literals) a line end.
        var openQuote: Character?
        /// CSS brace depth (0 means selectors, above 0 means declarations).
        var cssDepth = 0
        /// Inside an HTML tag whose `>` is on a later line.
        var htmlInTag = false
    }

    private func tokenize(_ line: String, state: inout State) -> [CodeToken] {
        var scanner = CodeScanner(line)
        while !scanner.isAtEnd {
            if let end = state.openCommentEnd {
                if scanner.consume(through: end, as: .comment, from: scanner.index) {
                    state.openCommentEnd = nil
                }
                continue
            }
            if scanner.consumeBlank() { continue }
            if let quote = state.openQuote {
                let start = scanner.index
                state.openQuote = continueString(&scanner, quote: quote, from: start)
                continue
            }
            switch language {
            case .javascript: scanJavaScript(&scanner, state: &state)
            case .html: scanHTML(&scanner, state: &state)
            case .css: scanCSS(&scanner, state: &state)
            case .plainText: scanPlain(&scanner)
            }
        }
        return scanner.tokens
    }

    // MARK: - Shared

    private func scanPlain(_ scanner: inout CodeScanner) {
        let start = scanner.index
        scanner.index += 1
        while !scanner.isAtEnd, !scanner.hasPrefix("{{") { scanner.index += 1 }
        scanner.emit(.plain, from: start)
    }

    private func scanWhitespace(_ scanner: inout CodeScanner) -> Bool {
        guard scanner.peek()?.isWhitespace == true else { return false }
        let start = scanner.index
        scanner.advance { $0.isWhitespace }
        scanner.emit(.plain, from: start)
        return true
    }

    /// Opens a block comment at the cursor (`/*` or `<!--`) and records it if unfinished.
    private func scanBlockComment(_ scanner: inout CodeScanner, open: String, close: String, state: inout State) -> Bool {
        guard scanner.hasPrefix(open) else { return false }
        let start = scanner.index
        scanner.index += open.count
        if !scanner.consume(through: close, as: .comment, from: start) {
            state.openCommentEnd = close
        }
        return true
    }

    /// A quoted string starting at the cursor. Returns the quote to carry to the
    /// next scan if the string is still open (interrupted by a blank, or a template
    /// literal that continues on the next line).
    private func scanQuoted(_ scanner: inout CodeScanner) -> Character? {
        guard let quote = scanner.peek() else { return nil }
        let start = scanner.index
        scanner.index += 1
        return continueString(&scanner, quote: quote, from: start)
    }

    private func continueString(_ scanner: inout CodeScanner, quote: Character, from start: Int) -> Character? {
        let end = scanner.consumeStringBody(closing: quote)
        scanner.emit(.string, from: start)
        switch end {
        case .closed: return nil
        case .blank: return quote
        case .lineEnded: return quote == "`" ? quote : nil
        }
    }

    private func emitPunctuation(_ scanner: inout CodeScanner) {
        let start = scanner.index
        scanner.index += 1
        scanner.emit(.punctuation, from: start)
    }
}

// MARK: - JavaScript

extension CodeTokenizer {
    static let javaScriptKeywords: Set<String> = [
        "async", "await", "break", "case", "catch", "class", "const", "continue", "debugger",
        "default", "delete", "do", "else", "export", "extends", "false", "finally", "for",
        "from", "function", "if", "import", "in", "instanceof", "let", "new", "null", "of",
        "return", "static", "super", "switch", "this", "throw", "true", "try", "typeof",
        "undefined", "var", "void", "while", "with", "yield",
    ]

    private func scanJavaScript(_ scanner: inout CodeScanner, state: inout State) {
        guard let character = scanner.peek() else { return }
        if scanWhitespace(&scanner) { return }
        if scanner.hasPrefix("//") {
            let start = scanner.index
            scanner.index = scanner.chars.count
            scanner.emit(.comment, from: start)
            return
        }
        if scanBlockComment(&scanner, open: "/*", close: "*/", state: &state) { return }
        switch character {
        case "\"", "'", "`":
            state.openQuote = scanQuoted(&scanner)
        default:
            if character.isASCIIDigit || (character == "." && scanner.peek(1)?.isASCIIDigit == true) {
                scanJavaScriptNumber(&scanner)
            } else if character.isLetter || character == "_" || character == "$" {
                scanJavaScriptIdentifier(&scanner)
            } else {
                emitPunctuation(&scanner)
            }
        }
    }

    private func scanJavaScriptNumber(_ scanner: inout CodeScanner) {
        let start = scanner.index
        if scanner.peek() == "0", let prefix = scanner.peek(1), "xXbBoO".contains(prefix) {
            scanner.index += 2
            scanner.advance { $0.isASCIIHexDigit || $0 == "_" }
        } else {
            scanner.advance { $0.isASCIIDigit || $0 == "_" || $0 == "." }
            if let exponent = scanner.peek(), exponent == "e" || exponent == "E" {
                let sign = scanner.peek(1)
                if sign?.isASCIIDigit == true {
                    scanner.index += 1
                } else if (sign == "+" || sign == "-"), scanner.peek(2)?.isASCIIDigit == true {
                    scanner.index += 2
                }
                scanner.advance { $0.isASCIIDigit }
            }
        }
        if scanner.peek() == "n" { scanner.index += 1 }  // BigInt suffix
        scanner.emit(.number, from: start)
    }

    private func scanJavaScriptIdentifier(_ scanner: inout CodeScanner) {
        let start = scanner.index
        scanner.advance { $0.isLetter || $0.isASCIIDigit || $0 == "_" || $0 == "$" }
        let word = String(scanner.chars[start..<scanner.index])
        let kind: CodeToken.Kind
        if Self.javaScriptKeywords.contains(word) {
            kind = .keyword
        } else if scanner.nextNonWhitespace() == "(" {
            kind = .function
        } else {
            kind = .plain
        }
        scanner.emit(kind, from: start)
    }
}

// MARK: - HTML

extension CodeTokenizer {
    private func scanHTML(_ scanner: inout CodeScanner, state: inout State) {
        guard let character = scanner.peek() else { return }
        if state.htmlInTag {
            scanHTMLInsideTag(&scanner, state: &state)
            return
        }
        if scanBlockComment(&scanner, open: "<!--", close: "-->", state: &state) { return }
        if character == "<", let next = scanner.peek(1), next.isLetter || next == "/" || next == "!" {
            let start = scanner.index
            scanner.index += (next == "/" || next == "!") ? 2 : 1
            scanner.emit(.punctuation, from: start)
            let nameStart = scanner.index
            scanner.advance { $0.isLetter || $0.isASCIIDigit || $0 == "-" }
            scanner.emit(.keyword, from: nameStart)
            state.htmlInTag = true
            return
        }
        // Text content up to the next tag or blank.
        let start = scanner.index
        scanner.index += 1
        while !scanner.isAtEnd, scanner.peek() != "<", !scanner.hasPrefix("{{") { scanner.index += 1 }
        scanner.emit(.plain, from: start)
    }

    private func scanHTMLInsideTag(_ scanner: inout CodeScanner, state: inout State) {
        guard let character = scanner.peek() else { return }
        if scanWhitespace(&scanner) { return }
        if scanner.hasPrefix("/>") {
            let start = scanner.index
            scanner.index += 2
            scanner.emit(.punctuation, from: start)
            state.htmlInTag = false
            return
        }
        switch character {
        case ">":
            emitPunctuation(&scanner)
            state.htmlInTag = false
        case "\"", "'":
            state.openQuote = scanQuoted(&scanner)
        default:
            let isNameCharacter: (Character) -> Bool = {
                !$0.isWhitespace && !"\"'=<>/{".contains($0)
            }
            guard isNameCharacter(character) else {
                emitPunctuation(&scanner)
                return
            }
            let followsEquals = scanner.tokens.last?.kind == .punctuation
                && scanner.tokens.last?.text.hasSuffix("=") == true
            let start = scanner.index
            scanner.advance(while: isNameCharacter)
            // An unquoted attribute value reads as a string, an attribute name as a function.
            scanner.emit(followsEquals ? .string : .function, from: start)
        }
    }
}

// MARK: - CSS

extension CodeTokenizer {
    private static func isCSSNameCharacter(_ character: Character) -> Bool {
        character.isLetter || character.isASCIIDigit || character == "-" || character == "_"
    }

    private func scanCSS(_ scanner: inout CodeScanner, state: inout State) {
        guard let character = scanner.peek() else { return }
        if scanWhitespace(&scanner) { return }
        if scanBlockComment(&scanner, open: "/*", close: "*/", state: &state) { return }
        switch character {
        case "\"", "'":
            state.openQuote = scanQuoted(&scanner)
        case "{":
            state.cssDepth += 1
            emitPunctuation(&scanner)
        case "}":
            state.cssDepth = max(0, state.cssDepth - 1)
            emitPunctuation(&scanner)
        case "@" where scanner.peek(1)?.isLetter == true:
            let start = scanner.index
            scanner.index += 1
            scanner.advance(while: Self.isCSSNameCharacter)
            scanner.emit(.keyword, from: start)
        default:
            if state.cssDepth == 0 {
                scanCSSSelector(&scanner)
            } else {
                scanCSSDeclaration(&scanner)
            }
        }
    }

    /// Selectors (`p`, `.card`, `#main`, `a:hover`) read as keywords.
    private func scanCSSSelector(_ scanner: inout CodeScanner) {
        guard let character = scanner.peek() else { return }
        let startsName = Self.isCSSNameCharacter(character)
            || (".#:".contains(character) && scanner.peek(1).map { Self.isCSSNameCharacter($0) || $0 == ":" } == true)
        guard startsName else {
            emitPunctuation(&scanner)
            return
        }
        let start = scanner.index
        scanner.advance { Self.isCSSNameCharacter($0) || ".#:".contains($0) }
        scanner.emit(.keyword, from: start)
    }

    /// Inside braces: properties read as functions, numbers and colors as numbers.
    private func scanCSSDeclaration(_ scanner: inout CodeScanner) {
        guard let character = scanner.peek() else { return }
        let start = scanner.index
        let next = scanner.peek(1)
        if character == "#", next?.isASCIIHexDigit == true {
            scanner.index += 1
            scanner.advance { $0.isASCIIHexDigit }
            scanner.emit(.number, from: start)
        } else if character.isASCIIDigit
                    || (character == "." && next?.isASCIIDigit == true)
                    || (character == "-" && (next?.isASCIIDigit == true || next == ".")) {
            scanner.index += 1
            scanner.advance { $0.isASCIIDigit || $0 == "." }
            scanner.advance { $0.isLetter || $0 == "%" }  // unit
            scanner.emit(.number, from: start)
        } else if character == "!", scanner.hasPrefix("!important") {
            scanner.index += "!important".count
            scanner.emit(.keyword, from: start)
        } else if Self.isCSSNameCharacter(character) {
            scanner.advance(while: Self.isCSSNameCharacter)
            let following = scanner.nextNonWhitespace()
            scanner.emit(following == ":" || following == "(" ? .function : .plain, from: start)
        } else {
            emitPunctuation(&scanner)
        }
    }
}
