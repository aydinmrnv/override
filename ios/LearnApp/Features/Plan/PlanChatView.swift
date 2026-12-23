import DesignSystem
import Models
import SwiftUI

/// Talk to the AI about what to learn (docs/19-screens.md, S39c). It answers in a sentence or two
/// and proposes changes. The plan changes only when the learner taps Apply.
struct PlanChatView: View {
    @Environment(PlanStore.self) private var planStore: PlanStore?
    @State private var chat = PlanChatModel()

    var body: some View {
        @Bindable var chat = chat
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.md) {
                    Text("Say what you want to learn, what to skip, or what to do first. Nothing changes until you tap Apply.")
                        .font(LearnFont.body)
                        .foregroundStyle(LearnColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    ForEach(chat.messages) { message in
                        PlanChatRow(message: message, canApply: chat.canApply(message)) {
                            if let planStore { chat.apply(message, to: planStore) }
                        }
                        .id(message.id)
                    }
                    if chat.isSending {
                        ProgressView { Text("The AI is answering...") }
                            .frame(maxWidth: .infinity)
                    }
                    if let failure = chat.failure { failureText(failure) }
                    CappedTextEditor(
                        text: $chat.draft,
                        placeholder: "I want to get to agents sooner.",
                        maxCharacters: PlanStore.maxNoteCharacters,
                        counterFrom: PlanStore.maxNoteCharacters - 50,
                        accessibilityLabel: Text("Your message"),
                        isDisabled: chat.isSending
                    )
                    PrimaryButton("Send") {
                        guard let planStore else { return }
                        Task { await chat.send(to: planStore) }
                    }
                    .disabled(!chat.canSend)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(Spacing.screen)
            }
            .scrollDismissesKeyboard(.interactively)
            // The answer, not the end of the page, so it reads from its start.
            .onChange(of: chat.messages.count) {
                if let id = chat.messages.last?.id { proxy.scrollTo(id, anchor: .top) }
            }
        }
        .background(LearnColor.background)
        .navigationTitle("Ask the AI")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func failureText(_ failure: PlanChatModel.Failure) -> some View {
        Group {
            switch failure {
            case .limit: Text("That's all the AI answers for now. You can still edit the plan yourself.")
            case .other: Text("The AI didn't answer. Your plan is unchanged, and you can try again.")
            }
        }
        .font(LearnFont.callout)
        .foregroundStyle(LearnColor.textPrimary)
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// One message. An answer with changes lists them, with Apply.
struct PlanChatRow: View {
    let message: PlanChatModel.Message
    let canApply: Bool
    let onApply: () -> Void

    var body: some View {
        switch message.sender {
        case .learner:
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text("You")
                    .font(LearnFont.footnote)
                    .foregroundStyle(LearnColor.textSecondary)
                Text(verbatim: message.text)
                    .font(LearnFont.body)
                    .foregroundStyle(LearnColor.textPrimary)
            }
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .combine)
        case .ai:
            AIOutputCard {
                VStack(alignment: .leading, spacing: Spacing.sm) {
                    Text(verbatim: message.text)
                        .font(LearnFont.body)
                        .foregroundStyle(LearnColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    if let proposal = message.proposal {
                        PlanChangeLines(changes: proposal, isDone: message.isApplied)
                        if message.isApplied {
                            Label("Applied to your plan", systemImage: "checkmark.circle.fill")
                                .font(LearnFont.callout.weight(.semibold))
                                .foregroundStyle(LearnColor.success)
                        } else if canApply {
                            PrimaryButton("Apply", action: onApply)
                        } else {
                            // The AI's own sentence may sound as if it was done.
                            Text("Not applied")
                                .font(LearnFont.callout.weight(.semibold))
                                .foregroundStyle(LearnColor.textSecondary)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}

/// Previews and the accessibility audit (`-UITestScreen plan-chat`).
struct PlanChatPreview: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.md) {
                PlanChatRow(message: .init(id: 0, sender: .learner, text: "I want to get to agents sooner."), canApply: false) {}
                PlanChatRow(message: .init(
                    id: 1, sender: .ai, text: "I can add the unit on what a model does.",
                    proposal: PlanChanges(addUnitIds: ["s57"])
                ), canApply: false) {}
                PlanChatRow(message: .init(
                    id: 2, sender: .ai, text: "Then start with driving an agent, and do databases after it.",
                    proposal: PlanChanges(firstUnitIds: ["s01", "s02"])
                ), canApply: true) {}
            }
            .padding(Spacing.screen)
        }
        .background(LearnColor.background)
    }
}

#Preview("Light") { PlanChatPreview() }

#Preview("Dark") { PlanChatPreview().preferredColorScheme(.dark) }

#Preview("Largest Dynamic Type") { PlanChatPreview().dynamicTypeSize(.accessibility5) }

#Preview("Empty") { NavigationStack { PlanChatView() }.environment(PlanStore.preview()) }
