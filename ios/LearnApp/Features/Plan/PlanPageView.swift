import DesignSystem
import Models
import SwiftUI

/// "Your plan" (docs/19-screens.md, S3b): how long it takes, why it looks like this, its units,
/// and a note that lets the AI adjust it. In onboarding and in Profile.
struct PlanPageView<Footer: View>: View {
    let progress: Double?
    let lessonsPerDay: Int
    /// Ways to change the plan (Profile). Onboarding has none and shows the note instead.
    var tools: PlanTools?
    @ViewBuilder let footer: Footer

    @Environment(PlanStore.self) private var planStore: PlanStore?

    var body: some View {
        OnboardingScaffold(progress: progress) {
            if let plan = planStore?.plan {
                let summary = PlanSummary(plan: plan, units: AppContent.library.units, lessonsPerDay: lessonsPerDay)
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text("Your plan")
                        .font(LearnFont.largeTitle)
                        .foregroundStyle(LearnColor.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                    Text("\(summary.requiredLessons) lessons in \(summary.units.count) units. At your daily goal, that takes about \(summary.days) days.")
                        .font(LearnFont.body)
                        .foregroundStyle(LearnColor.textPrimary)
                }
                .fixedSize(horizontal: false, vertical: true)
                PlanReasons(answers: plan.answers, optionalLessons: summary.optionalLessons)
                if let tools {
                    VStack(spacing: Spacing.xs) {
                        SecondaryButton("Ask the AI for changes", action: tools.onChat)
                        SecondaryButton("Edit it myself", action: tools.onEdit)
                        SecondaryButton("Answer the questions again", action: tools.onAnswerAgain)
                    }
                } else {
                    PlanNoteView()
                }
                PlanUnitList(units: summary.units)
            }
        } footer: {
            footer
        }
    }
}

/// What the buttons on Profile's plan page do.
struct PlanTools {
    let onChat: () -> Void
    let onEdit: () -> Void
    let onAnswerAgain: () -> Void
}

/// Why the plan looks like this, one line per answer that changed it.
struct PlanReasons: View {
    let answers: PlanAnswers
    let optionalLessons: Int

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            row("target", Text("Made for your goal: \(PlanAnswerLabels.label(for: answers.goal))."))
            if answers.experience == .nothingYet {
                row("flag", Text("It starts with what code is, because you haven't built anything yet."))
            }
            if optionalLessons > 0 {
                row("forward", Text("Optional lessons, because you know the topic: \(optionalLessons). Each unit's checkpoint shows if you should go back to one."))
            }
            if !answers.experience.hasShipped {
                row("tray", Text("Harder units are left out for now. Find them under \"More to learn\", after your plan."))
            }
        }
        .padding(Spacing.card)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(LearnColor.surface, in: RoundedRectangle(cornerRadius: Radius.medium, style: .continuous))
    }

    private func row(_ symbol: String, _ text: Text) -> some View {
        Label {
            text
                .font(LearnFont.callout)
                .foregroundStyle(LearnColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: symbol)
                .foregroundStyle(LearnColor.accent)
                .accessibilityHidden(true)
        }
    }
}

/// The plan's units in order.
struct PlanUnitList: View {
    let units: [PlanSummary.PlannedUnit]

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text("Your units")
                .font(LearnFont.headline)
                .foregroundStyle(LearnColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
            ForEach(units) { unit in
                VStack(alignment: .leading, spacing: Spacing.xxs) {
                    Text("\(unit.number). \(unit.title)")
                        .font(LearnFont.body)
                        .foregroundStyle(LearnColor.textPrimary)
                    Group {
                        if unit.optionalLessons > 0 {
                            Text("\(unit.lessons) lessons, \(unit.optionalLessons) optional")
                        } else {
                            Text("\(unit.lessons) lessons")
                        }
                    }
                    .font(LearnFont.footnote)
                    .foregroundStyle(LearnColor.textSecondary)
                }
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .combine)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

extension PlanStore {
    /// A small plan for previews and `-UITestScreen`.
    static func preview() -> PlanStore {
        let store = PlanStore(defaults: UserDefaults(suiteName: "preview.plan") ?? .standard)
        store.makePlan(for: PlanAnswers(experience: .somethingSmall, aiUse: .chat, goal: .buildApp, knownTopics: [.web]))
        return store
    }
}

private struct PlanPagePreview: View {
    @State private var store = PlanStore.preview()

    var body: some View {
        NavigationStack {
            PlanPageView(progress: 0.7, lessonsPerDay: 1) { PrimaryButton("Continue") {} }
        }
        .environment(store)
    }
}

#Preview("Light") { PlanPagePreview() }

#Preview("Dark") { PlanPagePreview().preferredColorScheme(.dark) }

#Preview("Largest Dynamic Type") { PlanPagePreview().dynamicTypeSize(.accessibility5) }
