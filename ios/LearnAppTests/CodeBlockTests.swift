import DesignSystem
import Testing
@testable import LearnApp

private func tokens(_ line: String, _ language: CodeLanguage = .javascript) -> [CodeToken] {
    CodeTokenizer(language: language).tokenize(line: line)
}

private func texts(_ tokens: [CodeToken], _ kind: CodeToken.Kind) -> [String] {
    tokens.filter { $0.kind == kind }.map(\.text)
}

struct JavaScriptTokenizerTests {
    @Test func keywordsAreHighlighted() {
        let result = tokens("const x = function () { return null; };")
        #expect(texts(result, .keyword) == ["const", "function", "return", "null"])
    }

    @Test func identifiersThatStartWithAKeywordAreNotKeywords() {
        let result = tokens("let letter = format;")
        #expect(texts(result, .keyword) == ["let"])
        #expect(result.contains(CodeToken(.plain, " letter ")))
    }

    @Test func callsAreFunctions() {
        let result = tokens("console.log(cartTotal (items));")
        #expect(texts(result, .function) == ["log", "cartTotal"])
        #expect(texts(result, .keyword).isEmpty)
    }

    @Test func roundTripsTheSourceText() {
        let line = "for (let i = 1; i < items.length; i++) { total += items[i].price; } // done"
        #expect(tokens(line).map(\.text).joined() == line)
    }

    @Test(arguments: [
        #""He said \"hi\"""#,
        #"'it\'s'"#,
        #""a\\""#,
        "`total: ${total}`",
    ])
    func stringsWithEscapedQuotesAreOneToken(literal: String) {
        let result = tokens("x = \(literal);")
        #expect(texts(result, .string) == [literal])
        #expect(result.last == CodeToken(.punctuation, ";"))
    }

    @Test func unterminatedStringEndsAtLineEnd() {
        let result = CodeTokenizer(language: .javascript).tokenize(lines: ["s = \"open", "let y = 1;"])
        #expect(texts(result[0], .string) == ["\"open"])
        #expect(texts(result[1], .keyword) == ["let"])
    }

    @Test func templateLiteralsContinueAcrossLines() {
        let result = CodeTokenizer(language: .javascript).tokenize(lines: ["s = `one", "two` + let"])
        #expect(texts(result[1], .string) == ["two`"])
        #expect(texts(result[1], .keyword) == ["let"])
    }

    @Test func lineCommentsRunToTheEnd() {
        let result = tokens("total = 0; // reset \"it\" 42")
        #expect(texts(result, .comment) == [#"// reset "it" 42"#])
        #expect(texts(result, .number) == ["0"])
        #expect(texts(result, .string).isEmpty)
    }

    @Test func commentMarkersInsideStringsAreNotComments() {
        let result = tokens(#"url = "http://example.com";"#)
        #expect(texts(result, .comment).isEmpty)
        #expect(texts(result, .string) == [#""http://example.com""#])
    }

    @Test func blockCommentsSpanLines() {
        let result = CodeTokenizer(language: .javascript).tokenize(lines: ["a = 1; /* start", "still comment", "end */ let b"])
        #expect(texts(result[0], .comment) == ["/* start"])
        #expect(result[1] == [CodeToken(.comment, "still comment")])
        #expect(texts(result[2], .comment) == ["end */"])
        #expect(texts(result[2], .keyword) == ["let"])
    }

    @Test(arguments: ["42", "3.14", ".5", "0xFF", "0b1010", "1e10", "2.5e-3", "1_000_000", "10n"])
    func numbersAreOneToken(number: String) {
        let result = tokens("x = \(number);")
        #expect(texts(result, .number) == [number])
    }

    @Test func digitsInsideIdentifiersAreNotNumbers() {
        let result = tokens("item2 = h1;")
        #expect(texts(result, .number).isEmpty)
    }

    @Test func blanksBecomeSlots() {
        let result = tokens("for (let i = 0; i {{0}} items.length; i++) {")
        #expect(result.contains(CodeToken(.blank(0), "")))
        #expect(result.filter { if case .blank = $0.kind { true } else { false } }.count == 1)
    }

    @Test func blanksInsideStringsBecomeSlots() {
        let result = tokens(#"q = "{{1}}.card";"#)
        #expect(result.contains(CodeToken(.blank(1), "")))
        #expect(texts(result, .string) == ["\"", ".card\""])
    }

    @Test func objectBracesAreNotBlanks() {
        let result = tokens("f({{a}});")
        #expect(!result.contains { if case .blank = $0.kind { true } else { false } })
    }
}

struct HTMLAndCSSTokenizerTests {
    @Test func htmlTagsAttributesAndText() {
        let result = tokens(#"<a href="/home" class=nav>Home</a>"#, .html)
        #expect(texts(result, .keyword) == ["a", "a"])
        #expect(texts(result, .function) == ["href", "class"])
        #expect(texts(result, .string) == [#""/home""#, "nav"])
        #expect(result.contains(CodeToken(.plain, "Home")))
    }

    @Test func htmlCommentsSpanLines() {
        let result = CodeTokenizer(language: .html).tokenize(lines: ["<!-- one", "two -->", "<p>"])
        #expect(result[0] == [CodeToken(.comment, "<!-- one")])
        #expect(result[1] == [CodeToken(.comment, "two -->")])
        #expect(texts(result[2], .keyword) == ["p"])
    }

    @Test func cssSelectorsPropertiesAndValues() {
        let result = CodeTokenizer(language: .css).tokenize(lines: [
            ".card:hover {",
            "  padding: 16px 0.5rem;",
            "  color: #3b4fd8 !important;",
            "  width: calc(100% - 2px);",
            "}",
        ])
        #expect(texts(result[0], .keyword) == [".card:hover"])
        #expect(texts(result[1], .function) == ["padding"])
        #expect(texts(result[1], .number) == ["16px", "0.5rem"])
        #expect(texts(result[2], .number) == ["#3b4fd8"])
        #expect(texts(result[2], .keyword) == ["!important"])
        #expect(texts(result[3], .function) == ["width", "calc"])
        #expect(texts(result[3], .number) == ["100%", "2px"])
    }
}

struct CodeSpeechTests {
    @Test func symbolsAreSpokenAsWords() {
        let line = "total += items[i].price;"
        let spoken = CodeSpeech.spokenText(for: line, language: .javascript)
        #expect(spoken == "total plus equals items open bracket i close bracket dot price semicolon")
    }

    @Test func lineLabelIsOneBased() {
        let label = CodeSpeech.lineLabel(number: 3, tokens: tokens("let total = 0;"), language: .javascript)
        #expect(label == "Line 3: let total equals 0 semicolon")
    }

    @Test func highlightedLineReadsAsHighlighted() {
        let label = CodeSpeech.highlightedLineLabel(number: 2, tokens: tokens("let total = 0;"), language: .javascript)
        #expect(label == "Line 2, highlighted: let total equals 0 semicolon")
    }

    @Test func emptyLinesSayEmpty() {
        #expect(CodeSpeech.lineLabel(number: 2, tokens: [], language: .javascript) == "Line 2: empty")
    }

    @Test func decimalPointsStayInNumbers() {
        #expect(CodeSpeech.spokenText(for: "x === 3.14", language: .javascript) == "x triple equals 3.14")
    }

    @Test func htmlUsesAngleBracketWords() {
        #expect(CodeSpeech.spokenText(for: "<p>", language: .html) == "open angle bracket p close angle bracket")
    }

    @Test func blanksAreSpokenWithTheirFill() {
        let lineTokens = tokens("i {{0}} n; x {{1}} y")
        let spoken = CodeSpeech.spokenText(for: lineTokens, language: .javascript, fills: [0: "<="])
        #expect(spoken == "i, blank 1: less than or equal to, n semicolon x, blank 2, empty, y")
    }
}

struct CodeScrollTargetTests {
    @Test func followsTheBlankBeingFilled() {
        #expect(CodeScrollTarget.forBlanks([1, 0], fills: [:], results: [:]) == .blank(0))
        #expect(CodeScrollTarget.forBlanks([0, 1], fills: [0: "<"], results: [:]) == .blank(1))
        #expect(CodeScrollTarget.forBlanks([0, 1], fills: [1: "<"], results: [:]) == .blank(0))
        #expect(CodeScrollTarget.forBlanks([0, 1], fills: [0: "<", 1: ">"], results: [:]) == nil)
    }

    @Test func showsTheFirstWrongBlankAfterChecking() {
        let fills = [0: "<", 1: ">"]
        #expect(CodeScrollTarget.forBlanks([0, 1], fills: fills, results: [0: true, 1: false]) == .blank(1))
        #expect(CodeScrollTarget.forBlanks([0, 1], fills: fills, results: [0: true, 1: true]) == .blank(0))
    }

    @Test func codeWithoutBlanksStaysPut() {
        #expect(CodeScrollTarget.forBlanks([], fills: [:], results: [:]) == nil)
    }
}

struct CodeLineSelectionTests {
    @Test func singleSelectReplacesAndClears() {
        #expect(CodeLineSelection.toggling(2, in: [], allowsMultiple: false) == [2])
        #expect(CodeLineSelection.toggling(4, in: [2], allowsMultiple: false) == [4])
        #expect(CodeLineSelection.toggling(2, in: [2], allowsMultiple: false) == [])
    }

    @Test func multiSelectToggles() {
        #expect(CodeLineSelection.toggling(4, in: [2], allowsMultiple: true) == [2, 4])
        #expect(CodeLineSelection.toggling(2, in: [2, 4], allowsMultiple: true) == [4])
    }

    @MainActor @Test func hapticsKeyMatchesTheAppToggle() {
        #expect(HapticsPreference.enabledKey == Haptics.enabledKey)
        #expect(HapticsPreference.enabledByDefault == Haptics.enabledByDefault)
    }
}
