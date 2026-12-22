/// What a `CodeBlock` keeps on screen when its lines are wider than the phone.
public enum CodeScrollTarget: Hashable, Sendable {
    /// The start of the lines, where the line numbers and result icons are.
    case start
    /// A blank, by index.
    case blank(Int)

    /// The blank to show: the first empty one while filling, the first wrong one after
    /// checking (or the first of all when every blank is right). Nil once every blank is
    /// filled, so the code stays where the learner left it.
    public static func forBlanks(_ blanks: [Int], fills: [Int: String], results: [Int: Bool]) -> CodeScrollTarget? {
        let blanks = blanks.sorted()
        guard results.isEmpty else {
            return (blanks.first { results[$0] == false } ?? blanks.first).map(CodeScrollTarget.blank)
        }
        return blanks.first { (fills[$0] ?? "").isEmpty }.map(CodeScrollTarget.blank)
    }
}
