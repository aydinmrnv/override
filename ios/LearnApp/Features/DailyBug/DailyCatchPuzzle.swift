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

    /// Up to 3 lines of the source (or goal), with no answer in them, for the widget teaser.
    var teaser: String {
        let text: String = switch self {
        case .hallucination(let item): item.payload.source.map(\.text).joined()
        case .prompt(let item): item.payload.goal
        }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
