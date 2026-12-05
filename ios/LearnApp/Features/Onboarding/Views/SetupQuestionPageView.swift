import DesignSystem
import Models
import SwiftUI

/// One setup question page (docs/19-screens.md, S3): progress bar, question, optional hint, option
/// cards, and Continue (disabled until a choice). Tapping a card only selects it; Continue moves on.
struct SetupQuestionPageView: View {
    let page: SetupQuestionPage
    @Bindable var model: SetupQuestionsModel
    let onFinish: () -> Void

    @State private var showsNext = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.md) {
                header
                SetupQuestionOptions(page: page, model: model)
            }
            .padding(.horizontal, Spacing.screen)
            .padding(.vertical, Spacing.sm)
        }
        .background(LearnColor.background)
        .safeAreaInset(edge: .top, spacing: 0) { progress }
        .safeAreaInset(edge: .bottom, spacing: 0) { continueButton }
        .navigationBarTitleDisplayMode(.inline)
        .haptic(.selection, trigger: selectionToken)
        .navigationDestination(isPresented: $showsNext) {
            if let next = model.page(after: page) {
                SetupQuestionPageView(page: next, model: model, onFinish: onFinish)
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text(verbatim: page.question)
                .font(LearnFont.prompt)
                .foregroundStyle(LearnColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
            if let hint = page.hint {
                Text(verbatim: hint)
                    .font(LearnFont.subheadline)
                    .foregroundStyle(LearnColor.textSecondary)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private var progress: some View {
        let number = model.number(of: page)
        let total = model.pages.count
        return ProgressView(value: Double(number), total: Double(total))
            .tint(LearnColor.accent)
            .padding(.horizontal, Spacing.screen)
            .padding(.vertical, Spacing.xs)
            .background(LearnColor.background)
            .accessibilityLabel(Text("Setup progress"))
            .accessibilityValue(Text("Question \(number) of \(total)"))
    }

    private var continueButton: some View {
        PrimaryButton(buttonTitle, action: advance)
            .disabled(!model.canContinue(on: page))
            .padding(.horizontal, Spacing.screen)
            .padding(.vertical, Spacing.sm)
            .background(LearnColor.background)
    }

    private var buttonTitle: LocalizedStringKey {
        model.mode == .redo && model.isLast(page) ? "Save" : "Continue"
    }

    private func advance() {
        guard model.canContinue(on: page) else { return }
        if model.isLast(page) {
            onFinish()
        } else {
            showsNext = true
        }
    }

    /// Changes whenever the choice on this page changes, for the selection haptic.
    private var selectionToken: String {
        switch page {
        case .shipped: model.shippedLevel?.rawValue ?? ""
        case .git: model.gitLevel?.rawValue ?? ""
        case .aiTools: model.aiTools.map(\.rawValue).joined(separator: ",")
        case .buildGoal: model.buildGoal?.rawValue ?? ""
        case .dailyGoal: String(model.dailyGoalLessons)
        }
    }
}

#Preview("AI tools, light") {
    let model = SetupQuestionsModel(mode: .onboarding)
    model.toggle(.aiEditor)
    return NavigationStack {
        SetupQuestionPageView(page: .aiTools, model: model) {}
    }
}

#Preview("Git, dark") {
    NavigationStack {
        SetupQuestionPageView(page: .git, model: SetupQuestionsModel(mode: .onboarding)) {}
    }
    .preferredColorScheme(.dark)
}

#Preview("Daily goal, largest Dynamic Type") {
    NavigationStack {
        SetupQuestionPageView(page: .dailyGoal, model: SetupQuestionsModel(mode: .onboarding)) {}
    }
    .dynamicTypeSize(.accessibility5)
}
