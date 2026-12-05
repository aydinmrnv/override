import DesignSystem
import Models
import SwiftUI

/// Quick check intro (docs/19-screens.md, S54). Presented as a large sheet from a unit before the
/// learner's start point. Start dismisses the sheet; the caller then presents the runner cover.
struct QuickCheckIntroView: View {
    let unit: Models.Unit
    let unitNumber: Int
    let onStart: () -> Void
    let onNotNow: () -> Void

    /// Concepts listed under "Covers" (the unit's first 3).
    static let coveredConceptCount = 3

    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.md) {
                header
                Text("\(QuickCheck.itemCount) questions from this unit. Get \(QuickCheck.correctToPass) right to skip it.")
                    .font(LearnFont.body)
                    .foregroundStyle(LearnColor.textPrimary)
                    .multilineTextAlignment(.center)
                facts
                if !coveredConcepts.isEmpty {
                    Text("Covers: \(QuickCheckCopy.conceptList(coveredConcepts))")
                        .font(LearnFont.callout)
                        .foregroundStyle(LearnColor.textSecondary)
                        .multilineTextAlignment(.center)
                }
            }
            .padding(Spacing.screen)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom) {
            // Start is the last element for VoiceOver (S54), Not now is read first.
            VStack(spacing: Spacing.xs) {
                PrimaryButton("Start quick check", action: onStart)
                SecondaryButton("Not now", action: onNotNow)
                    .accessibilitySortPriority(1)
            }
            .accessibilityElement(children: .contain)
            .padding(.horizontal, Spacing.screen)
            .padding(.bottom, Spacing.xs)
            .background(LearnColor.background)
        }
        .background(LearnColor.background)
    }

    private var coveredConcepts: [String] {
        Array(unit.concepts.prefix(Self.coveredConceptCount))
    }

    private var header: some View {
        VStack(spacing: Spacing.xs) {
            Image(systemName: "forward.end.fill")
                .font(LearnFont.largeTitle)
                .foregroundStyle(LearnColor.accent)
                .accessibilityHidden(true)
            Text("Quick check: Unit \(unitNumber)")
                .font(LearnFont.title)
                .foregroundStyle(LearnColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Text(verbatim: unit.title)
                .font(LearnFont.headline)
                .foregroundStyle(LearnColor.textSecondary)
        }
        .multilineTextAlignment(.center)
        .padding(.top, Spacing.md)
    }

    /// One VoiceOver element: "About 2 minutes. No hearts needed. Retry any time."
    private var facts: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Spacing.xs) { factChips }
            VStack(spacing: Spacing.xs) { factChips }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("About \(QuickCheckCopy.estimatedMinutes) minutes. No hearts needed. Retry any time."))
    }

    @ViewBuilder
    private var factChips: some View {
        fact("clock", Text("About \(QuickCheckCopy.estimatedMinutes) min"))
        fact("heart.slash", Text("No hearts needed"))
        fact("arrow.counterclockwise", Text("Retry any time"))
    }

    private func fact(_ systemImage: String, _ text: Text) -> some View {
        Label { text } icon: { Image(systemName: systemImage) }
            .font(LearnFont.footnote)
            .foregroundStyle(LearnColor.textSecondary)
            .padding(.horizontal, Spacing.xs)
            .padding(.vertical, Spacing.xxs)
            .background(LearnColor.surface, in: Capsule())
    }
}

enum QuickCheckPreviewData {
    static let unit = Models.Unit(
        id: "u01",
        title: "Code that runs vs code that looks right",
        concepts: ["order-of-execution", "variables", "reassignment", "types"],
        basedOn: [],
        lessonIds: ["u01-l01"],
        checkpointLessonId: "u01-cp",
        skippableBy: [.builder, .shipper]
    )
}

#Preview("Light") {
    QuickCheckIntroView(unit: QuickCheckPreviewData.unit, unitNumber: 1, onStart: {}, onNotNow: {})
}

#Preview("Dark") {
    QuickCheckIntroView(unit: QuickCheckPreviewData.unit, unitNumber: 1, onStart: {}, onNotNow: {})
        .preferredColorScheme(.dark)
}

#Preview("Largest Dynamic Type") {
    QuickCheckIntroView(unit: QuickCheckPreviewData.unit, unitNumber: 1, onStart: {}, onNotNow: {})
        .dynamicTypeSize(.accessibility5)
}
