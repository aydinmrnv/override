import Foundation
import Models
import Observation

/// The plan chat (docs/19-screens.md, S39c). It lives as long as its screen: nothing is stored.
@Observable
final class PlanChatModel {
    nonisolated struct Message: Identifiable, Hashable {
        nonisolated enum Sender: Hashable {
            case learner
            case ai
        }

        let id: Int
        let sender: Sender
        let text: String
        /// What the AI wants to change. Nil or empty: it only answered.
        var proposal: PlanChanges?
        var isApplied = false
    }

    enum Failure: Hashable {
        /// Today's AI requests are used up.
        case limit
        case other
    }

    /// What `PlanRequestSchema` allows in `history`.
    static let maxTurns = 6
    static let maxTurnCharacters = 600

    private(set) var messages: [Message] = []
    private(set) var isSending = false
    private(set) var failure: Failure?
    var draft = ""

    var canSend: Bool { !isSending && !trimmedDraft.isEmpty }

    private var trimmedDraft: String { draft.trimmingCharacters(in: .whitespacesAndNewlines) }

    func send(to store: PlanStore) async {
        guard canSend else { return }
        let text = trimmedDraft
        let history = messages.suffix(Self.maxTurns).map {
            PlanAIRequest.Turn(from: $0.sender == .learner ? .learner : .ai, text: String($0.text.prefix(Self.maxTurnCharacters)))
        }
        failure = nil
        isSending = true
        defer { isSending = false }
        do {
            let answer = try await store.propose(message: text, history: history)
            messages.append(Message(id: messages.count, sender: .learner, text: text))
            messages.append(Message(
                id: messages.count, sender: .ai,
                text: answer.reply.flatMap { $0.isEmpty ? nil : $0 } ?? String(localized: "Here is what I would change.", comment: "Plan chat: used when the AI sends changes without a sentence."),
                proposal: answer.changes.isEmpty ? nil : answer.changes
            ))
            draft = ""
        } catch APIError.server(_, let code) where Self.limitCodes.contains(code) {
            failure = .limit
        } catch {
            failure = .other
        }
    }

    /// Makes the proposed changes. Later messages build on the new plan.
    func apply(_ message: Message, to store: PlanStore) {
        guard let index = messages.firstIndex(where: { $0.id == message.id }), let proposal = message.proposal, !message.isApplied else { return }
        messages[index].proposal = store.apply(proposal)
        messages[index].isApplied = true
    }

    /// Only the newest proposal can be applied: older ones were made for an older plan.
    func canApply(_ message: Message) -> Bool {
        !message.isApplied && message.proposal != nil && message.id == messages.last?.id
    }

    private static let limitCodes: Set<String> = ["DAILY_CAP_REACHED", "RATE_LIMITED"]
}
