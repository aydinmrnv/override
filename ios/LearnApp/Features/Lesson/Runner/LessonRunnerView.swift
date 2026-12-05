import DesignSystem
import Grading
import Models
import SwiftUI

/// Plays a lesson one step at a time (docs/19-screens.md, S13). Presented as a
/// `fullScreenCover`. Exercise views grade through `Grading`; this view only routes results.
struct LessonRunnerView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var session: LessonSession?
    @State private var confirmsQuit = false
    @State private var showsOutOfHearts = false
    /// The teach card reopened from the result banner ("Review the idea").
    @State private var reviewedCard: TeachCard?
    /// When the current session started, for the time on lesson complete.
    @State private var startedAt = Date.now
    /// Frozen when the last step is done, so the lesson complete numbers never move.
    @State private var completion: LessonCompleteSummary?
    /// Frozen when a quick check's last item is done (and saved once).
    @State private var quickCheckOutcome: QuickCheckOutcome?

    private let library: ContentLibrary?
    private let heartsStore: HeartsStore?
    /// The most recent completed lesson, for "Practice without hearts". `nil` hides the option.
    private let reviewLessonId: String?
    /// Set for a quick check (S54): the result screen replaces lesson complete.
    private let quickCheck: QuickCheckRun?
    private let unitProgressStore: UnitProgressStore?
    /// "Play Unit {n}" on a failed quick check, called after the cover closes.
    private let onPlayUnit: (() -> Void)?

    /// Loads `lessonId` from `library`. A missing lesson shows an error state.
    ///
    /// - Parameters:
    ///   - heartsStore: The learner's hearts. Supplies the starting count (`nil` when
    ///     unlimited) and loses a heart for each wrong answer in `.lesson` mode.
    ///   - reviewLessonId: The most recent completed lesson, offered as review mode when the
    ///     learner runs out of hearts.
    init(
        lessonId: String,
        library: ContentLibrary = .bundled(),
        mode: LessonSession.Mode = .lesson,
        heartsStore: HeartsStore? = nil,
        reviewLessonId: String? = nil
    ) {
        self.library = library
        self.heartsStore = heartsStore
        self.reviewLessonId = reviewLessonId
        self.quickCheck = nil
        self.unitProgressStore = nil
        self.onPlayUnit = nil
        let session = library.lessons[lessonId].map {
            LessonSession(
                lesson: $0,
                items: library.playableItems(in: $0),
                mode: mode,
                hearts: heartsStore?.available
            )
        }
        session?.onHeartLost = { heartsStore?.loseOne() }
        _session = State(initialValue: session)
    }

    init(session: LessonSession, heartsStore: HeartsStore? = nil) {
        self.library = nil
        self.heartsStore = heartsStore
        self.reviewLessonId = nil
        self.quickCheck = nil
        self.unitProgressStore = nil
        self.onPlayUnit = nil
        session.onHeartLost = { heartsStore?.loseOne() }
        _session = State(initialValue: session)
    }

    /// Plays a quick check (S54 and S55): no hearts, no XP. A pass is saved to `unitProgressStore`.
    init(quickCheck: QuickCheckRun, unitProgressStore: UnitProgressStore?, onPlayUnit: (() -> Void)? = nil) {
        self.library = nil
        self.heartsStore = nil
        self.reviewLessonId = nil
        self.quickCheck = quickCheck
        self.unitProgressStore = unitProgressStore
        self.onPlayUnit = onPlayUnit
        _session = State(initialValue: quickCheck.makeSession())
    }

    var body: some View {
        Group {
            if let session, !session.isEmpty {
                runner(session)
            } else {
                unavailable
            }
        }
        .background(LearnColor.background)
    }

    // MARK: - Runner

    private func runner(_ session: LessonSession) -> some View {
        VStack(spacing: 0) {
            if session.phase != .finished {
                ProgressHeader(
                    completedSteps: session.completedSteps,
                    totalSteps: session.steps.count,
                    currentStep: session.stepNumber,
                    hearts: session.hearts,
                    onClose: { requestQuit(session) }
                )
                if let tag = modeTag(session) {
                    Text(tag)
                        .font(LearnFont.footnote)
                        .foregroundStyle(LearnColor.textSecondary)
                        .padding(.bottom, Spacing.xxs)
                }
            }
            stepContent(session)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .confirmationDialog("Quit this lesson?", isPresented: $confirmsQuit, titleVisibility: .visible) {
            Button("Quit", role: .destructive) { dismiss() }
            Button("Keep going", role: .cancel) {}
        } message: {
            Text("You'll lose your progress in this lesson.")
        }
        .sheet(isPresented: $showsOutOfHearts) {
            OutOfHeartsSheet(
                context: .lesson,
                nextRefill: heartsStore?.nextRefill,
                canPractice: reviewSession() != nil,
                onKeepGoing: { keepGoing(session) },
                onPractice: startReview,
                onClose: { dismiss() }
            )
        }
        .sheet(item: $reviewedCard) { card in
            TeachCardView(card: card) { reviewedCard = nil }
                .presentationDragIndicator(.visible)
        }
    }

    @ViewBuilder
    private func stepContent(_ session: LessonSession) -> some View {
        switch session.phase {
        case .answering, .answered:
            if let card = session.currentStep?.teachCard {
                TeachCardView(card: card) {
                    withAnimation(animation) { session.continuePastTeachCard() }
                    finishIfNeeded(session)
                }
                .id(session.currentStep?.id)
                .transition(stepTransition)
            } else if let step = session.currentStep, let exercise = step.exercise {
                exerciseView(exercise, session: session)
                    .id(step.id)
                    .transition(stepTransition)
                    .overlay(alignment: .bottom) {
                        if let result = session.currentResult {
                            banner(result, session: session)
                                .transition(bannerTransition)
                        }
                    }
                    .animation(animation, value: session.currentResult)
            }
        case .outOfHearts:
            // Behind OutOfHeartsSheet, and what stays if the sheet is swiped away.
            endState(
                systemImage: "heart.slash",
                title: Text("Out of hearts"),
                message: Text("This lesson ends here and is not saved. A heart comes back every 4 hours."),
                button: "End lesson"
            )
        case .finished:
            if let quickCheck {
                QuickCheckResultView(
                    outcome: quickCheckOutcome ?? quickCheck.outcome(of: session),
                    unitNumber: quickCheck.unitNumber,
                    onClose: { dismiss() },
                    onPlayUnit: playUnit
                )
                .transition(stepTransition)
            } else {
                LessonCompleteView(summary: completion ?? summary(of: session)) { dismiss() }
                    .transition(stepTransition)
            }
        }
    }

    @ViewBuilder
    private func exerciseView(_ exercise: Exercise, session: LessonSession) -> some View {
        switch exercise {
        case .predictOutput(let item):
            PredictOutputExerciseView(item: item, onAnswer: session.record)
        case .tapTheLine(let item):
            TapTheLineExerciseView(item: item, onAnswer: session.record)
        case .sortIt(let item):
            SortItExerciseView(item: item, onAnswer: session.record)
        case .pickTheFile(let item):
            PickTheFileExerciseView(item: item, onAnswer: session.record)
        }
    }

    /// The banner fits at default sizes. At the largest sizes it scrolls so Continue stays reachable.
    private func banner(_ result: AnswerResult, session: LessonSession) -> some View {
        let card = session.reviewableTeachCard
        let reviewIdea: (() -> Void)? = card.map { card in { reviewedCard = card } }
        return ViewThatFits(in: .vertical) {
            ResultBanner(result: result, variant: session.answers.count - 1, onReviewIdea: reviewIdea) { advance(session) }
            ScrollView {
                ResultBanner(result: result, variant: session.answers.count - 1, onReviewIdea: reviewIdea) { advance(session) }
            }
        }
    }

    private func endState(systemImage: String, title: Text, message: Text, button: LocalizedStringKey) -> some View {
        ScrollView {
            VStack(spacing: Spacing.md) {
                PlaceholderContent(systemImage: systemImage, title: title, message: message)
                PrimaryButton(button) { dismiss() }
            }
            .padding(Spacing.screen)
        }
        .transition(stepTransition)
    }

    private var unavailable: some View {
        VStack(spacing: Spacing.md) {
            PlaceholderContent(
                systemImage: "exclamationmark.triangle",
                title: Text("Lesson unavailable"),
                message: Text("This lesson could not be loaded.")
            )
            PrimaryButton("Close") { dismiss() }
        }
        .padding(Spacing.screen)
        .frame(maxHeight: .infinity, alignment: .top)
    }

    // MARK: - Actions

    private func requestQuit(_ session: LessonSession) {
        if session.canQuitWithoutConfirmation {
            dismiss()
        } else {
            confirmsQuit = true
        }
    }

    private func advance(_ session: LessonSession) {
        withAnimation(animation) { session.advance() }
        finishIfNeeded(session)
        guard session.phase == .outOfHearts else { return }
        heartsStore?.refresh()
        // The session copied the count at start. A heart that came back during the lesson
        // lets the learner keep going without the sheet.
        if let available = heartsStore?.available, available > 0 {
            withAnimation(animation) { session.resume(hearts: available) }
            finishIfNeeded(session)
        } else {
            showsOutOfHearts = true
        }
    }

    /// "Keep going" after a heart came back while the sheet was open.
    private func keepGoing(_ session: LessonSession) {
        showsOutOfHearts = false
        heartsStore?.refresh()
        // Without a store (previews) one heart is back, as the sheet showed.
        let hearts: Int? = if let heartsStore { heartsStore.available } else { 1 }
        withAnimation(animation) { session.resume(hearts: hearts) }
        finishIfNeeded(session)
    }

    /// Freezes the lesson complete numbers once the last step is done.
    private func finishIfNeeded(_ session: LessonSession) {
        guard session.phase == .finished else { return }
        if let quickCheck {
            guard quickCheckOutcome == nil else { return }
            let outcome = quickCheck.outcome(of: session)
            quickCheckOutcome = outcome
            // A pass is saved locally first; a fail saves nothing but the attempts (S55).
            unitProgressStore?.recordQuickCheck(outcome)
            return
        }
        guard completion == nil else { return }
        completion = summary(of: session)
    }

    /// "Play Unit {n}": closes the cover, then the caller opens the unit's first lesson.
    private func playUnit() {
        dismiss()
        onPlayUnit?()
    }

    private func summary(of session: LessonSession) -> LessonCompleteSummary {
        // Streaks arrive in M5 (docs/15-roadmap.md); the streak row stays hidden until then.
        LessonCompleteSummary(session: session, duration: Date.now.timeIntervalSince(startedAt))
    }

    /// The review session for "Practice without hearts", if a completed lesson is known.
    private func reviewSession() -> LessonSession? {
        guard let library, let id = reviewLessonId, let lesson = library.lessons[id] else { return nil }
        let review = LessonSession(lesson: lesson, items: library.playableItems(in: lesson), mode: .review)
        return review.isEmpty ? nil : review
    }

    /// Ends the current lesson without saving and plays the completed lesson in review mode.
    private func startReview() {
        guard let review = reviewSession() else { return }
        showsOutOfHearts = false
        startedAt = .now
        completion = nil
        withAnimation(animation) { session = review }
    }

    // MARK: - Motion (fades only under Reduce Motion)

    private var animation: Animation {
        reduceMotion ? .easeInOut(duration: Motion.quick) : .spring(duration: Motion.quick * 2)
    }

    private var bannerTransition: AnyTransition {
        reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity)
    }

    private var stepTransition: AnyTransition {
        reduceMotion ? .opacity : .asymmetric(
            insertion: .move(edge: .trailing).combined(with: .opacity),
            removal: .opacity
        )
    }

    private func modeTag(_ session: LessonSession) -> LocalizedStringKey? {
        switch session.mode {
        case .lesson: nil
        case .replay: "Replay: half XP"
        case .review: "Practice: no hearts"
        case .quickCheck: "Question \(session.stepNumber) of \(session.steps.count)"
        }
    }
}

#Preview("Light") {
    LessonRunnerView(session: LessonRunnerPreview.session(), heartsStore: HeartsStore(defaults: UserDefaults()))
}

#Preview("Dark") {
    LessonRunnerView(session: LessonRunnerPreview.session(mode: .replay)).preferredColorScheme(.dark)
}

#Preview("Largest Dynamic Type") {
    LessonRunnerView(session: LessonRunnerPreview.session()).dynamicTypeSize(.accessibility5)
}

private enum LessonRunnerPreview {
    static func session(mode: LessonSession.Mode = .lesson) -> LessonSession {
        let items: [LessonItem] = [
            .teachCard(TeachCardPreviewData.withCode),
            .exercise(.predictOutput(ExercisePreviewData.predictOutput)),
            .exercise(.tapTheLine(ExercisePreviewData.tapTheLine)),
        ]
        let lesson = Lesson(
            id: "preview",
            unitId: "u01",
            title: "Preview",
            step: .learnByHand,
            estimatedMinutes: 3,
            exercises: items.map {
                switch $0 {
                case .teachCard(let card): .teachCard(id: card.id)
                case .exercise(let exercise): .staticExercise(id: exercise.id)
                }
            }
        )
        return LessonSession(lesson: lesson, items: items, mode: mode, hearts: 5)
    }
}
