import SwiftUI

/// The small "AI" badge shown next to code the AI wrote (docs/02-brand.md). No avatar, no mascot.
/// Teacher and confident mode styling is still open (docs/00-decisions.md), so there is one style.
public struct AIBadge: View {
    public init() {}

    public var body: some View {
        Text("AI", bundle: .module, comment: "Badge marking AI-written code.")
            .font(LearnFont.caption.weight(.bold))
            .foregroundStyle(LearnColor.accent)
            .padding(.horizontal, Spacing.xs)
            .padding(.vertical, Spacing.xxs / 2)
            .overlay(Capsule().strokeBorder(LearnColor.accent, lineWidth: Size.borderWidth))
            .accessibilityLabel(Text("AI", bundle: .module))
    }
}

/// Header for AI-written code: the badge plus the "AI wrote this" label.
struct AIWroteThisHeader: View {
    var body: some View {
        HStack(spacing: Spacing.xs) {
            AIBadge()
                .accessibilityHidden(true)
            Text("AI wrote this", bundle: .module, comment: "Label above code the AI wrote.")
                .font(LearnFont.footnote)
                .foregroundStyle(LearnColor.textSecondary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}
