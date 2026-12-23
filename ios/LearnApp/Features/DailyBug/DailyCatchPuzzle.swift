import Foundation
import Models

/// The item a Daily Catch day plays, resolved from the bundled content.
enum DailyCatchPuzzle {
    case hallucination(SpotHallucination)
    case prompt(PickBetterPrompt)

    /// The bundled lessons' content, loaded once for the Daily tab.
    static let library = ContentLibrary.bundled()

    /// The puzzle for `slot`, or `nil` when this build doesn't have its item (or it is not a
    /// playable kind: Spot the Hallucination needs exactly one made-up claim).
    init?(slot: DailyCatchSlot, library: ContentLibrary = DailyCatchPuzzle.library) {
        switch library.exercises[slot.itemId] {
        case .spotHallucination(let item) where item.payload.hallucinationSpanIds.count == 1:
            self = .hallucination(item)
        case .pickBetterPrompt(let item) where item.payload.options.indices.contains(item.payload.answerIndex):
            self = .prompt(item)
        default:
            return nil
        }
    }

    /// What `DailyCatchRound` counts as the answer: the claim span id, or the prompt index.
    var answers: Set<String> {
        switch self {
        case .hallucination(let item): Set(item.payload.hallucinationSpanIds)
        case .prompt(let item): [String(item.payload.answerIndex)]
        }
    }

    var kind: DailyCatchKind {
        switch self {
        case .hallucination: .hallucination
        case .prompt: .prompt
        }
    }

    var explanation: String {
        switch self {
        case .hallucination(let item): item.explanation
        case .prompt(let item): item.explanation
        }
    }

    var basedOn: [BasedOn] {
        switch self {
        case .hallucination(let item): item.basedOn
        case .prompt(let item): item.basedOn
        }
    }

    /// The source as shown in a run. Its paragraphs are short lines (a log, a list), so they need
    /// no blank lines between them, and the claims stay on screen on a small phone.
    static func sourceText(_ source: [TextSpan]) -> String {
        source.joinedText.replacing("\n\n", with: "\n")
    }

    /// The source (or goal), with no answer in it, for the widget teaser. One source line per
    /// text line, without the blank lines of `joinedText`: the widget has room for 3 lines.
    var teaser: String {
        let text: String = switch self {
        case .hallucination(let item): Self.teaser(source: item.payload.source)
        case .prompt(let item): item.payload.goal
        }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func teaser(source: [TextSpan]) -> String {
        source
            .map { $0.text.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: "\n")
    }
}
