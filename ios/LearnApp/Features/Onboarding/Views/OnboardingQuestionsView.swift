import DesignSystem
import Models
import SwiftUI

/// The setup questions (docs/19-screens.md, S3) and Redo setup (S57).
///
/// Onboarding: put it at the root of a `NavigationStack`, so page 1 has no back button.
/// Redo: push it from Settings; back from page 1 leaves without saving.
/// Each later page is pushed, so the system back button returns to the previous page with its
/// answer kept.
struct OnboardingQuestionsView: View {
    @Environment(SetupStore.self) private var store
    @State private var model: SetupQuestionsModel
    private let onFinish: () -> Void

    /// - Parameters:
    ///   - mode: `.onboarding` (five pages) or `.redo` (pages 1 to 4, current answers preselected).
    ///   - current: Answers to preselect.
    ///   - dailyGoalLessons: The daily goal to preselect on page 5.
    ///   - onFinish: Called after the answers are saved.
    init(
        mode: SetupQuestionsMode,
        current: SetupAnswers? = nil,
        dailyGoalLessons: Int = SetupStore.defaultDailyGoal,
        onFinish: @escaping () -> Void
    ) {
        _model = State(initialValue: SetupQuestionsModel(mode: mode, current: current, dailyGoalLessons: dailyGoalLessons))
        self.onFinish = onFinish
    }

    var body: some View {
        SetupQuestionPageView(page: model.firstPage, model: model, onFinish: save)
    }

    private func save() {
        guard let answers = model.answers else { return }
        switch model.mode {
        case .onboarding: store.completeSetup(answers, dailyGoalLessons: model.dailyGoalLessons)
        case .redo: store.redoSetup(answers)
        }
        onFinish()
    }
}

#Preview("Onboarding, light") {
    NavigationStack {
        OnboardingQuestionsView(mode: .onboarding) {}
    }
    .environment(SetupStore.preview())
}

#Preview("Redo, dark") {
    NavigationStack {
        OnboardingQuestionsView(
            mode: .redo,
            current: SetupAnswers(shippedLevel: .prototype, gitLevel: .aiDoesIt, aiTools: [.chat, .appBuilder], buildGoal: .website)
        ) {}
    }
    .environment(SetupStore.preview())
    .preferredColorScheme(.dark)
}

#Preview("Largest Dynamic Type") {
    NavigationStack {
        OnboardingQuestionsView(mode: .onboarding) {}
    }
    .environment(SetupStore.preview())
    .dynamicTypeSize(.accessibility5)
}
