import DesignSystem
import Testing

struct SpanSelectionTests {
    @Test func singleSelectReplacesTheSelection() {
        #expect(SpanSelection.toggling("b", in: ["a"], allowsMultiple: false) == ["b"])
    }

    @Test func singleSelectTappingTheSelectedSpanClearsIt() {
        #expect(SpanSelection.toggling("a", in: ["a"], allowsMultiple: false) == [])
    }

    @Test func multiSelectToggles() {
        #expect(SpanSelection.toggling("b", in: ["a"], allowsMultiple: true) == ["a", "b"])
        #expect(SpanSelection.toggling("a", in: ["a", "b"], allowsMultiple: true) == ["b"])
    }

    @Test(arguments: [false, true])
    func codeLinesUseTheSameRules(allowsMultiple: Bool) {
        let selections: [Set<Int>] = [[], [1], [1, 2]]
        for selection in selections {
            for line in 0..<3 {
                #expect(
                    CodeLineSelection.toggling(line, in: selection, allowsMultiple: allowsMultiple)
                        == SpanSelection.toggling(line, in: selection, allowsMultiple: allowsMultiple)
                )
            }
        }
    }
}

struct TextHighlightTests {
    @Test func findsTheHighlightForASpan() {
        let highlights: [TextHighlight] = [.problem("s3"), .correct("s1")]
        #expect(TextHighlight.kind(for: "s3", in: highlights) == .problem)
        #expect(TextHighlight.kind(for: "s1", in: highlights) == .correct)
        #expect(TextHighlight.kind(for: "s2", in: highlights) == nil)
    }

    @Test func firstHighlightWinsWhenASpanIsListedTwice() {
        let highlights: [TextHighlight] = [.emphasis("s1"), .problem("s1")]
        #expect(TextHighlight.kind(for: "s1", in: highlights) == .emphasis)
    }
}
