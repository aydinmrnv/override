import Foundation

/// Turns code into text VoiceOver reads clearly (docs/10-ios-app.md):
/// `total += item.price;` is read as "total plus equals item dot price semicolon".
public enum CodeSpeech {
    /// The accessibility label for one line: "Line 3: total equals 0 semicolon".
    /// `number` is the one-based line number shown in the gutter.
    public static func lineLabel(number: Int, tokens: [CodeToken], language: CodeLanguage, fills: [Int: String] = [:]) -> String {
        let spoken = spokenText(for: tokens, language: language, fills: fills)
        if spoken.isEmpty {
            return String(localized: "Line \(number): empty", bundle: .module, comment: "VoiceOver label for an empty code line.")
        }
        return String(localized: "Line \(number): \(spoken)", bundle: .module, comment: "VoiceOver label for a code line. The second value is the spoken code.")
    }

    /// VoiceOver label for a line a teach card highlights: "Line 2, highlighted: ..."
    /// (docs/19-screens.md, S14). Line numbers are one-based.
    public static func highlightedLineLabel(number: Int, tokens: [CodeToken], language: CodeLanguage) -> String {
        let spoken = spokenText(for: tokens, language: language)
        if spoken.isEmpty {
            return String(localized: "Line \(number), highlighted: empty", bundle: .module, comment: "VoiceOver label for an empty code line a teach card highlights.")
        }
        return String(localized: "Line \(number), highlighted: \(spoken)", bundle: .module, comment: "VoiceOver label for a code line a teach card highlights. The second value is the spoken code.")
    }

    /// Spoken text for a tokenized line. Blanks read as "blank 1, empty" or "blank 1: less than".
    public static func spokenText(for tokens: [CodeToken], language: CodeLanguage, fills: [Int: String] = [:]) -> String {
        var parts: [String] = []
        var pending = ""
        func flush() {
            let spoken = spokenText(for: pending, language: language)
            if !spoken.isEmpty { parts.append(spoken) }
            pending = ""
        }
        for token in tokens {
            guard case .blank(let index) = token.kind else {
                pending += token.text
                continue
            }
            flush()
            let number = index + 1
            if let fill = fills[index], !fill.isEmpty {
                let spokenFill = spokenText(for: fill, language: language)
                parts.append(String(localized: "blank \(number): \(spokenFill)", bundle: .module, comment: "VoiceOver: a filled Fill the Blank slot and its value."))
            } else {
                parts.append(String(localized: "blank \(number), empty", bundle: .module, comment: "VoiceOver: an empty Fill the Blank slot."))
            }
        }
        flush()
        return parts.joined(separator: ", ")
    }

    /// Whether each graded blank on a line is right: "blank 1 correct". Empty before checking.
    public static func blankResults(_ blanks: [Int], results: [Int: Bool]) -> String {
        blanks.compactMap { index -> String? in
            guard let isCorrect = results[index] else { return nil }
            return isCorrect
                ? String(localized: "blank \(index + 1) correct", bundle: .module, comment: "VoiceOver: a graded Fill the Blank slot in code.")
                : String(localized: "blank \(index + 1) incorrect", bundle: .module, comment: "VoiceOver: a graded Fill the Blank slot in code.")
        }.joined(separator: ", ")
    }

    /// Spoken text for raw code: symbols become words, everything else is kept.
    public static func spokenText(for code: String, language: CodeLanguage) -> String {
        let chars = Array(code)
        var output = ""
        var index = 0
        while index < chars.count {
            if let (length, word) = symbolWord(in: chars, at: index, language: language) {
                output += " \(word) "
                index += length
            } else {
                output.append(chars[index])
                index += 1
            }
        }
        return output.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    // MARK: - Symbols

    /// Multi-character operators, longest first.
    private static let operators = [
        "<!--", "===", "!==", "...", "-->", "**", "==", "!=", "=>", "<=", ">=", "&&", "||",
        "??", "++", "--", "+=", "-=", "*=", "/=", "/*", "*/", "//",
    ]

    private static func symbolWord(in chars: [Character], at index: Int, language: CodeLanguage) -> (Int, String)? {
        for symbol in operators where matches(symbol, in: chars, at: index) {
            if let word = operatorWord(symbol, language: language) { return (symbol.count, word) }
        }
        let character = chars[index]
        let previous = index > 0 ? chars[index - 1] : nil
        let next = index + 1 < chars.count ? chars[index + 1] : nil
        // Keep decimal points ("3.14") so VoiceOver reads the number naturally.
        if character == ".", previous?.isASCIIDigit == true, next?.isASCIIDigit == true { return nil }
        guard let word = characterWord(character, next: next, language: language) else { return nil }
        return (1, word)
    }

    private static func matches(_ symbol: String, in chars: [Character], at index: Int) -> Bool {
        var position = index
        for character in symbol {
            guard position < chars.count, chars[position] == character else { return false }
            position += 1
        }
        return true
    }

    private static func operatorWord(_ symbol: String, language: CodeLanguage) -> String? {
        let isScript = language == .javascript || language == .plainText
        switch symbol {
        case "<!--", "/*": return String(localized: "comment start", bundle: .module)
        case "-->", "*/": return String(localized: "comment end", bundle: .module)
        case "===": return String(localized: "triple equals", bundle: .module)
        case "!==": return String(localized: "not double equals", bundle: .module)
        case "...": return String(localized: "dot dot dot", bundle: .module)
        case "**": return isScript ? String(localized: "to the power of", bundle: .module) : nil
        case "==": return String(localized: "double equals", bundle: .module)
        case "!=": return String(localized: "not equals", bundle: .module)
        case "=>": return String(localized: "arrow", bundle: .module)
        case "<=": return String(localized: "less than or equal to", bundle: .module)
        case ">=": return String(localized: "greater than or equal to", bundle: .module)
        case "&&": return String(localized: "and", bundle: .module)
        case "||": return String(localized: "or", bundle: .module)
        case "??": return String(localized: "double question mark", bundle: .module)
        case "++": return String(localized: "plus plus", bundle: .module)
        case "--": return isScript ? String(localized: "minus minus", bundle: .module) : String(localized: "dash dash", bundle: .module)
        case "+=": return String(localized: "plus equals", bundle: .module)
        case "-=": return String(localized: "minus equals", bundle: .module)
        case "*=": return String(localized: "times equals", bundle: .module)
        case "/=": return String(localized: "slash equals", bundle: .module)
        case "//": return isScript ? String(localized: "slash slash", bundle: .module) : nil
        default: return nil
        }
    }

    private static func characterWord(_ character: Character, next: Character?, language: CodeLanguage) -> String? {
        let isScript = language == .javascript || language == .plainText
        switch character {
        case "=": return String(localized: "equals", bundle: .module)
        case "+": return String(localized: "plus", bundle: .module)
        case "-":
            if isScript || next?.isASCIIDigit == true { return String(localized: "minus", bundle: .module) }
            return String(localized: "dash", bundle: .module)
        case "*": return isScript ? String(localized: "times", bundle: .module) : String(localized: "star", bundle: .module)
        case "/": return String(localized: "slash", bundle: .module)
        case "%": return String(localized: "percent", bundle: .module)
        case ".": return String(localized: "dot", bundle: .module)
        case ",": return String(localized: "comma", bundle: .module)
        case ";": return String(localized: "semicolon", bundle: .module)
        case ":": return String(localized: "colon", bundle: .module)
        case "(": return String(localized: "open paren", bundle: .module)
        case ")": return String(localized: "close paren", bundle: .module)
        case "{": return String(localized: "open brace", bundle: .module)
        case "}": return String(localized: "close brace", bundle: .module)
        case "[": return String(localized: "open bracket", bundle: .module)
        case "]": return String(localized: "close bracket", bundle: .module)
        case "<":
            return language == .html ? String(localized: "open angle bracket", bundle: .module) : String(localized: "less than", bundle: .module)
        case ">":
            return language == .html ? String(localized: "close angle bracket", bundle: .module) : String(localized: "greater than", bundle: .module)
        case "\"": return String(localized: "quote", bundle: .module)
        case "'": return String(localized: "single quote", bundle: .module)
        case "`": return String(localized: "backtick", bundle: .module)
        case "!": return isScript ? String(localized: "not", bundle: .module) : String(localized: "exclamation mark", bundle: .module)
        case "?": return String(localized: "question mark", bundle: .module)
        case "&": return String(localized: "ampersand", bundle: .module)
        case "|": return String(localized: "pipe", bundle: .module)
        case "#": return String(localized: "hash", bundle: .module)
        case "$": return String(localized: "dollar", bundle: .module)
        case "@": return String(localized: "at", bundle: .module)
        case "\\": return String(localized: "backslash", bundle: .module)
        case "~": return String(localized: "tilde", bundle: .module)
        case "^": return String(localized: "caret", bundle: .module)
        default: return nil
        }
    }
}
