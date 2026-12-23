import DesignSystem
import Models
import SwiftUI

/// Keeps a row's place while the agent has not got to it yet, then fades and lifts it in. The next
/// row shows moving dots, so the wait reads as work.
struct PlayedOut: ViewModifier {
    let isShown: Bool
    let isNext: Bool

    func body(content: Content) -> some View {
        content
            .opacity(isShown ? 1 : 0)
            .offset(y: isShown ? 0 : Spacing.xs)
            .allowsHitTesting(isShown)
            .accessibilityHidden(!isShown)
            .overlay(alignment: .topLeading) {
                if isNext {
                    Image(systemName: "ellipsis")
                        .font(LearnFont.title)
                        .foregroundStyle(LearnColor.textSecondary)
                        .symbolEffect(.variableColor.iterative, options: .repeating)
                        .transition(.opacity)
                        .accessibilityHidden(true)
                }
            }
    }
}

/// One thing the agent did: a message, a command, an edit, or output.
struct SessionEventView: View {
    let event: DriveAgentPayload.Event

    var body: some View {
        switch event.kind {
        case .says:
            Text(verbatim: event.text)
                .font(LearnFont.body)
                .foregroundStyle(LearnColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel(Text("AI: \(event.text)"))
        case .runs: terminal(mark: "$", label: Text("Command"))
        case .edits: terminal(mark: "+", label: Text("Edit"))
        case .output: terminal(mark: nil, label: Text("Output"))
        }
    }

    /// A line in the terminal. Output is quieter, and lines up with the command above it.
    private func terminal(mark: String?, label: Text) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.xs) {
            Text(verbatim: mark ?? "$")
                .foregroundStyle(LearnColor.celebration)
                .opacity(mark == nil ? 0 : 1)
                .accessibilityHidden(true)
            Text(verbatim: event.text)
                .foregroundStyle(mark == nil ? LearnColor.textSecondary : LearnColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel(Text("\(label): \(event.text)"))
        }
        .font(LearnFont.codeLineNumber)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
