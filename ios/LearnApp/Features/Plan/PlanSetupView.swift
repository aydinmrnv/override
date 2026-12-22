import DesignSystem
import Models
import SwiftUI

/// Profile's "Lesson plan" sheet: the current plan with "Answer the questions again", or the
/// questions right away for a learner without one. A new plan replaces the old one only after
/// the last question. Finished lessons stay finished.
struct PlanSetupView: View {
    private enum Step: Hashable {
        case question(PlanQuestion)
        case plan
    }

    let lessonsPerDay: Int

    @Environment(PlanStore.self) private var planStore: PlanStore?
    @Environment(\.dismiss) private var dismiss
    @State private var draft = PlanDraft()
    @State private var path: [Step] = []
    /// What the sheet opened with, so the first page doesn't change under a pushed one.
    @State private var root: Step?

    var body: some View {
        NavigationStack(path: $path) {
            page(root ?? (planStore?.plan == nil ? .question(.experience) : .plan))
                .navigationDestination(for: Step.self) { page($0) }
        }
        .onAppear {
            guard root == nil else { return }
            root = planStore?.plan == nil ? .question(.experience) : .plan
            if let answers = planStore?.plan?.answers { draft = PlanDraft(answers) }
        }
    }

    private func page(_ step: Step) -> some View {
        Group {
            switch step {
            case .question(let question):
                PlanQuestionView(question: question, draft: $draft, progress: progress(at: question)) { advance(from: question) }
            case .plan:
                PlanPageView(
                    progress: nil, lessonsPerDay: lessonsPerDay,
                    onAnswerAgain: path.isEmpty ? { path = [.question(.experience)] } : nil
                ) { PrimaryButton("Done") { dismiss() } }
                // Going back would show answers that already made this plan.
                .navigationBarBackButtonHidden(!path.isEmpty)
            }
        }
        .toolbar {
            if path.isEmpty {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Label("Close", systemImage: "xmark") }
                }
            }
        }
    }

    private func progress(at question: PlanQuestion) -> Double {
        let all = PlanQuestion.allCases
        return Double((all.firstIndex(of: question) ?? 0) + 1) / Double(all.count + 1)
    }

    private func advance(from question: PlanQuestion) {
        let all = PlanQuestion.allCases
        if let index = all.firstIndex(of: question), index + 1 < all.count {
            path.append(.question(all[index + 1]))
        } else if let answers = draft.answers, planStore?.makePlan(for: answers) == true {
            path.append(.plan)
        } else {
            dismiss()
        }
    }
}

#Preview("Light") { PlanSetupView(lessonsPerDay: 1).environment(PlanStore()) }

#Preview("Dark") { PlanSetupView(lessonsPerDay: 1).environment(PlanStore()).preferredColorScheme(.dark) }

#Preview("Largest Dynamic Type") {
    PlanSetupView(lessonsPerDay: 1).environment(PlanStore()).dynamicTypeSize(.accessibility5)
}
