import DesignSystem
import Models
import SwiftUI

/// The result of a rubric-graded answer (docs/19-screens.md, S28 result card; also the S22
/// Explain step). Teacher mode: the app talking, so no AI badge. The backend computed the
/// verdict in code from the stored rubric; this only shows it.
struct RubricResultCard: View {
    let outcome: XPRules.ExplainOutcome
    let missingIdea: String?
    let correction: String
    /// The stored reference explanation, behind "Show a model answer".
    let modelAnswer: String
    let xp: Int

    @State private var showsModelAnswer = false
    @State private var flagged = false
    @AccessibilityFocusState private var verdictFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            HStack(alignment: .firstTextBaseline, spacing: Spacing.xs) {
                Image(systemName: symbol)
                    .foregroundStyle(tint)
                    .accessibilityHidden(true)
                verdict
                    .font(LearnFont.headline)
                    .foregroundStyle(LearnColor.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityFocused($verdictFocused)
                Spacer(minLength: Spacing.xs)
                if xp > 0 { XPChip(xp: xp) }
            }
            if outcome != .pass, let missingIdea {
                Text("Missing: \(missingIdea)")
                    .font(LearnFont.callout.weight(.semibold))
                    .foregroundStyle(LearnColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text(verbatim: correction)
                .font(LearnFont.body)
                .foregroundStyle(LearnColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            DisclosureGroup(isExpanded: $showsModelAnswer) {
                Text(verbatim: modelAnswer)
                    .font(LearnFont.body)
                    .foregroundStyle(LearnColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, Spacing.xxs)
            } label: {
                Text("Show a model answer")
                    .font(LearnFont.callout)
                    .foregroundStyle(LearnColor.accent)
                    .frame(minHeight: Size.minTouchTarget)
            }
            .tint(LearnColor.accent)
            if flagged {
                Text("Thanks. We'll take a look.")
                    .font(LearnFont.footnote)
                    .foregroundStyle(LearnColor.textSecondary)
                    .frame(minHeight: Size.minTouchTarget)
            } else {
                Button("I think this was graded wrong") { flagged = true }
                    .font(LearnFont.footnote)
                    .foregroundStyle(LearnColor.accent)
                    .frame(minHeight: Size.minTouchTarget)
            }
        }
        .padding(Spacing.card)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(LearnColor.surfaceElevated, in: RoundedRectangle(cornerRadius: Radius.medium, style: .continuous))
        .overlay(alignment: .top) {
            UnevenRoundedRectangle(topLeadingRadius: Radius.medium, topTrailingRadius: Radius.medium, style: .continuous)
                .fill(tint)
                .frame(height: OptionCardMetrics.emphasisBorderWidth)
        }
        .onAppear(perform: announce)
    }

    private var verdict: Text {
        switch outcome {
        case .pass: Text("Nailed it.")
        case .partial: Text("Almost.")
        case .fail: Text("Not yet.")
        }
    }

    private var symbol: String {
        switch outcome {
        case .pass: "checkmark.circle.fill"
        case .partial: "circle.lefthalf.filled"
        case .fail: "xmark.circle.fill"
        }
    }

    private var tint: Color {
        switch outcome {
        case .pass: LearnColor.success
        case .partial: LearnColor.warning
        case .fail: LearnColor.error
        }
    }

    private func announce() {
        let verdict: String = switch outcome {
        case .pass: String(localized: "Nailed it.")
        case .partial: String(localized: "Almost.")
        case .fail: String(localized: "Not yet.")
        }
        AccessibilityNotification.Announcement("\(verdict) \(correction)").post()
        verdictFocused = true
    }
}

#Preview("Results") {
    ScrollView {
        VStack(spacing: Spacing.md) {
            RubricResultCard(outcome: .pass, missingIdea: nil, correction: "Clear and complete.", modelAnswer: "The model only knows what the prompt tells it.", xp: 15)
            RubricResultCard(outcome: .partial, missingIdea: "missing details get filled with generic defaults", correction: "Say what happens when details are missing.", modelAnswer: "The model only knows what the prompt tells it.", xp: 5)
            RubricResultCard(outcome: .fail, missingIdea: "the model only has what the prompt gives it", correction: "It is not about effort.", modelAnswer: "The model only knows what the prompt tells it.", xp: 0)
        }
        .padding()
    }
}

#Preview("Dark, largest type") {
    RubricResultCard(outcome: .partial, missingIdea: "missing details get filled with generic defaults", correction: "Say what happens when details are missing.", modelAnswer: "The model only knows what the prompt tells it.", xp: 5)
        .padding()
        .preferredColorScheme(.dark)
        .dynamicTypeSize(.accessibility5)
}
