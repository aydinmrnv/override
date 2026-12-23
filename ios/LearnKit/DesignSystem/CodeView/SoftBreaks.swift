import Foundation

/// Lets long names wrap at their own joints ("deleted_at", "localhost:3000", "ana@mail.example").
/// Without them, a name wider than its space is broken anywhere, with a hyphen that isn't part of
/// the name. For display only: give VoiceOver the original text.
public enum SoftBreaks {
    /// A zero-width space: invisible, and a line may end there.
    static let mark = "\u{200B}"
    static let markCharacter: Character = "\u{200B}"

    /// Whether a line may end at this character.
    public static func isBreak(_ character: Character) -> Bool {
        character == markCharacter || character.isWhitespace
    }

    private static let joints: Set<Character> = ["_", ".", "/", "@", ":", "("]

    /// Keeps "()", "..." and a closing quote together, so none of them starts a line.
    static func allowsBreak(after character: Character, before next: Character) -> Bool {
        if next.isWhitespace || ")]},;:".contains(next) { return false }
        if next == "." { return character != "." }
        if "\"'`".contains(next) { return "([{,=".contains(character) }
        return true
    }

    /// Adds a break after each joint between a letter and the next part. Numbers such as "3.14"
    /// and "10:30" stay whole.
    public static func adding(to text: String) -> String {
        let characters = Array(text)
        var result = ""
        for (index, character) in characters.enumerated() {
            result.append(character)
            guard joints.contains(character), index > 0, index + 1 < characters.count,
                  characters[index - 1].isLetter, allowsBreak(after: character, before: characters[index + 1]) else { continue }
            result += mark
        }
        return result
    }

    /// The same, but only inside words longer than `length`. A short name such as "shop.com" fits
    /// on a line at every text size, so it stays whole and plain.
    public static func adding(to text: String, inWordsLongerThan length: Int) -> String {
        text.split(omittingEmptySubsequences: false, whereSeparator: \.isWhitespace).reduce(into: "") { result, word in
            result += word.count > length ? adding(to: String(word)) : String(word)
            // The space or line break that ended the word.
            if word.endIndex < text.endIndex { result.append(text[word.endIndex]) }
        }
    }
}
