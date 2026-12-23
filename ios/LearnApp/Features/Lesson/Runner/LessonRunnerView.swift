import Brand
import DesignSystem
import Grading
import Models
import SwiftUI

/// Plays a lesson one step at a time (docs/19-screens.md, S13). Presented as a
/// `fullScreenCover`. Exercise views grade through `Grading`; this view only routes results.
struct LessonRunnerView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.analytics) private var analytics
    /// `nil` in previews, which then play boss levels in full.
    @Environment(PurchaseService.self) private var purchases: PurchaseService?
    /// Uploads the finished lesson to the account. `nil` in previews and tests.
    @Environment(ProgressSyncQueue.self) private var progressSync: ProgressSyncQueue?
    /// The plan sets the units' numbers. `nil` in previews and tests.
    @Environment(PlanStore.self) private var planStore: PlanStore?

    @State private var session: LessonSession?
    @State private var confirmsQuit = false
    @State private var showsOutOfHearts = false
    /// The paywall after a boss level's free preview (S33, trigger `boss`).
    @State private var showsBossPaywall = false
    /// The teach card reopened from the result banner ("Review the idea").
    @State private var reviewedCard: TeachCard?
    /// When the current session started, for the time on lesson complete.
    @State private var startedAt = Date.now
    /// Frozen when the last step is done, so the lesson complete numbers never move.
    @State private var completion: LessonCompleteSummary?
    /// Frozen when the last checkpoint question is done (S31).
    @State private var checkpointResult: CheckpointResult?
    /// When the current step appeared, for `exercise_answer` duration.
    @State private var stepShownAt = Date.now
    /// Set when this lesson reached a streak milestone: S46 shows after Continue.
    @State private var milestone: Streak.Growth?
    @State private var showsMilestone = false
    /// Height of the step area, to cap the result banner.
    @State private var stepHeight: CGFloat = .infinity
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private let library: ContentLibrary?
    private let heartsStore: HeartsStore?
    /// Saves the completed lesson and grows the streak. `nil` saves nothing (previews).
    private let progressStore: ProgressStore?
    /// The most recent completed lesson, for "Practice without hearts". `nil` hides the option.
    private let reviewLessonId: String?
    /// The checkpoint's unit and test out, in `.checkpoint` mode.
    private let checkpoint: CheckpointLaunch?
    /// A paid learner's unfinished boss level, resumed on the same step (#80).
    private let bossRuns = BossRunStore()

    /// Loads `lessonId` from `library`. A missing lesson shows an error state.
    ///
    /// - Parameters:
    ///   - heartsStore: The learner's hearts. Supplies the starting count (`nil` when
    ///     unlimited) and loses a heart for each wrong answer in `.lesson` mode.
    ///   - progressStore: Saves the lesson when it is completed and grows the streak.
    ///   - reviewLessonId: The most recent completed lesson, offered as review mode when the
    ///     learner runs out of hearts.
    ///   - checkpoint: The checkpoint's unit and test out, in `.checkpoint` mode.
    init(
        lessonId: String,
        library: ContentLibrary = .installed(),
        mode: LessonSession.Mode = .lesson,
        heartsStore: HeartsStore? = nil,
        progressStore: ProgressStore? = nil,
        reviewLessonId: String? = nil,
        checkpoint: CheckpointLaunch? = nil
    ) {
        self.library = library
        self.heartsStore = heartsStore
        self.progressStore = progressStore
        self.reviewLessonId = reviewLessonId
        self.checkpoint = checkpoint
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

    init(session: LessonSession, heartsStore: HeartsStore? = nil, progressStore: ProgressStore? = nil) {
        self.library = nil
        self.heartsStore = heartsStore
        self.progressStore = progressStore
        self.reviewLessonId = nil
        self.checkpoint = nil
        session.onHeartLost = { heartsStore?.loseOne() }
        _session = State(initialValue: session)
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
            header(session)
                // In front of the stage below, which reaches up behind it.
                .zIndex(1)
            stepContent(session)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { stepHeight = $0 }
        }
        // An alert, not a confirmation dialog: iOS 26 shows the dialog as a popover and drops
        // its cancel button, so the safe choice would be missing.
        .alert("Quit this lesson?", isPresented: $confirmsQuit) {
            Button("Keep going", role: .cancel) {}
            Button("Quit", role: .destructive) { quit(session) }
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
        .sheet(isPresented: $showsBossPaywall, onDismiss: { afterBossPaywall(session) }) {
            PaywallScreen(trigger: .boss)
        }
        .onChange(of: isPaid, initial: true) {
            applyPreviewLimit(to: session)
            if isPaid, let saved = bossRuns.run(for: session.lesson.id) { session.restore(saved) }
        }
        .onAppear { analytics.track(.lessonStart(lessonId: session.lesson.id, isReplay: session.mode != .lesson)) }
        .onChange(of: session.currentStep?.id, initial: true) { stepAppeared(session) }
        .sheet(item: $reviewedCard) { card in
            TeachCardView(card: card) { reviewedCard = nil }
                .presentationDragIndicator(.visible)
        }
    }

    @ViewBuilder
    private func header(_ session: LessonSession) -> some View {
        if session.phase != .finished {
            VStack(spacing: 0) {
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
                        .multilineTextAlignment(.center)
                        .monospacedDigit()
                        .padding(.horizontal, Spacing.screen)
                        .padding(.bottom, Spacing.xs)
                        .frame(maxWidth: .infinity)
                        .onStage()
                        .background(LearnColor.stage)
                }
            }
            .background(LightStatusBar())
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
                StaticExerciseView(exercise: exercise) { answered($0, type: exercise.type, session: session) }
                    .id(step.id)
                    .transition(stepTransition)
                    .safeAreaInset(edge: .bottom, spacing: 0) { bannerInset(session) }
                    .animation(animation, value: session.currentResult)
            } else if let step = session.currentStep, let live = step.live {
                LiveStepView(
                    step: live,
                    onAnswer: { result, xp in
                        answered(result, type: live.exerciseType, isFallback: result.exerciseId != live.id, xp: xp, session: session)
                    },
                    onContinue: { advance(session) }
                )
                .id(step.id)
                .transition(stepTransition)
                .safeAreaInset(edge: .bottom, spacing: 0) { bannerInset(session) }
                .animation(animation, value: session.currentResult)
            }
        case .previewEnded:
            // Behind the paywall, and what stays if it is swiped away.
            endState(
                systemImage: "flag.checkered",
                title: Text("Preview done"),
                message: Text("The full boss level is part of \(Brand.appName) \(Brand.paidPlanName)."),
                button: "End boss level"
            )
        case .outOfHearts:
            // Behind OutOfHeartsSheet, and what stays if the sheet is swiped away.
            endState(
                systemImage: "heart.slash",
                title: Text("Out of hearts"),
                message: Text("This lesson ends here and is not saved. A heart comes back every 4 hours."),
                button: "End lesson"
            )
        case .finished:
            if showsMilestone, let milestone {
                StreakMilestoneView(growth: milestone) { dismiss() }
                    .transition(stepTransition)
            } else if session.mode == .checkpoint {
                CheckpointResultView(
                    result: checkpointResult ?? makeCheckpointResult(of: session),
                    onContinue: continueAfterComplete,
                    onRetry: { retryCheckpoint(session) },
                    onReplay: replayLesson
                )
                .transition(stepTransition)
            } else {
                LessonCompleteView(summary: completion ?? summary(of: session), onContinue: continueAfterComplete)
                    .transition(stepTransition)
            }
        }
    }

    /// The result banner, as a safe area inset so the exercise can scroll fully above it. A live
    /// step's own result (tiers B and C) shows its result card with Continue inside the live
    /// view, so it has no banner; its saved version gets the banner.
    @ViewBuilder
    private func bannerInset(_ session: LessonSession) -> some View {
        if let result = session.currentResult, result.exerciseId != session.currentStep?.live?.id {
            banner(result, session: session)
                .transition(bannerTransition)
        }
    }

    private func banner(_ result: AnswerResult, session: LessonSession) -> some View {
        let card = session.reviewableTeachCard
        let reviewIdea: (() -> Void)? = card.map { card in { reviewedCard = card } }
        return ResultBanner(
            result: result,
            variant: session.answers.count - 1,
            source: session.currentSource,
            onReviewIdea: reviewIdea,
            maxHeight: stepHeight * ResultBanner.maxShareOfStep(at: dynamicTypeSize)
        ) { advance(session) }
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
            quit(session)
        } else {
            confirmsQuit = true
        }
    }

    private func advance(_ session: LessonSession) {
        withAnimation(animation) { session.advance() }
        if session.previewStepLimit == nil { bossRuns.save(session) }
        finishIfNeeded(session)
        if session.phase == .previewEnded {
            showsBossPaywall = true
            return
        }
        guard session.phase == .outOfHearts else { return }
        heartsStore?.refresh()
        // The session copied the count at start. A heart that came back during the lesson
        // lets the learner keep going without the sheet.
        if let available = heartsStore?.available, available > 0 {
            withAnimation(animation) { session.resume(hearts: available) }
            finishIfNeeded(session)
        } else {
            analytics.track(.heartsEmpty(lessonId: session.lesson.id))
            showsOutOfHearts = true
        }
    }

    // MARK: - Analytics (docs/17-operations.md)

    private func quit(_ session: LessonSession) {
        if session.phase != .finished {
            analytics.track(.lessonQuit(lessonId: session.lesson.id, exerciseIndex: session.answers.count))
        }
        dismiss()
    }

    private func stepAppeared(_ session: LessonSession) {
        stepShownAt = .now
        if let card = session.currentStep?.teachCard {
            analytics.track(.teachCardView(lessonId: session.lesson.id, cardId: card.id))
        }
    }

    /// Records the answer in the session, then logs it. Only ids, types, and numbers are sent.
    private func answered(
        _ result: AnswerResult, type: ExerciseType, isFallback: Bool = false, xp: Int? = nil, session: LessonSession
    ) {
        session.record(result, xp: xp)
        let ms = Int(Date.now.timeIntervalSince(stepShownAt) * 1000)
        analytics.track(.exerciseAnswer(
            type: type.rawValue, lessonId: session.lesson.id,
            correct: result.isCorrect, durationMs: max(0, ms), isFallback: isFallback
        ))
        if session.isBoss {
            analytics.track(.bossStepResult(unitId: session.lesson.unitId, step: session.answers.count, passed: result.isCorrect))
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

    /// Saves the completed lesson once and freezes the lesson complete numbers, with the
    /// streak change when this lesson met the daily goal.
    private func finishIfNeeded(_ session: LessonSession) {
        guard session.phase == .finished, completion == nil else { return }
        if session.isBoss { bossRuns.clear(session.lesson.id) }
        if session.mode == .checkpoint {
            finishCheckpoint(session)
            return
        }
        let base = summary(of: session)
        queueSync(session, xp: base.xp.total)
        analytics.track(.lessonComplete(
            lessonId: session.lesson.id, isReplay: base.isReplay, accuracy: base.accuracyPercent,
            durationSeconds: Int(base.duration), xp: base.xp.total
        ))
        let completedUnit = progressStore.flatMap { store in
            LessonCompleteSummary.unitCompleted(
                by: session.lesson.id, completedBefore: store.completedLessonIds,
                units: library.map { Array($0.units.values) } ?? [],
                plan: planStore?.plan, topics: planStore?.topics ?? [:]
            )
        }
        let recorded = progressStore?.recordLessonCompletion(
            lessonId: session.lesson.id,
            xp: base.xp.total,
            accuracyPercent: base.accuracyPercent,
            isReplay: base.isReplay
        )
        let growth = recorded?.streakGrowth
        if let growth {
            analytics.track(.streakExtended(length: growth.to))
            if let milestone = growth.milestone { analytics.track(.streakMilestone(length: milestone)) }
        }
        if growth?.milestone != nil { milestone = growth }
        completion = LessonCompleteSummary(
            session: session,
            duration: base.duration,
            streak: growth.map { LessonCompleteSummary.StreakChange(from: $0.from, to: $0.to) },
            goal: recorded?.goalProgress,
            completedUnit: completedUnit
        )
    }

    /// Queues the finished lesson for progress sync (docs/09-architecture.md, Static lesson):
    /// one attempt per graded answer, then the completion with its XP.
    private func queueSync(_ session: LessonSession, xp: Int) {
        let types = Dictionary(
            session.steps.compactMap { step in step.exercise.map { ($0.id, $0.type.rawValue) } },
            uniquingKeysWith: { first, _ in first }
        )
        let answers = session.answers.map { answer in
            (exerciseId: answer.exerciseId, type: types[answer.exerciseId] ?? "unknown", correct: answer.isCorrect)
        }
        progressSync?.record(ProgressSyncQueue.events(
            lessonId: session.lesson.id,
            answers: answers,
            xp: xp,
            isReplay: session.mode != .lesson && session.mode != .checkpoint
        ))
    }

    private var isPaid: Bool { purchases?.isPaid ?? true }

    /// Free learners play only a boss level's preview steps; paid learners play it all.
    private func applyPreviewLimit(to session: LessonSession) {
        session.previewStepLimit = session.isBoss && !isPaid ? (session.lesson.freePreviewSteps ?? 1) : nil
    }

    /// After the boss paywall: a purchase goes on to step 2 in place; closing it ends the run
    /// without saving (S33).
    private func afterBossPaywall(_ session: LessonSession) {
        applyPreviewLimit(to: session)
        guard isPaid else {
            dismiss()
            return
        }
        withAnimation(animation) { session.continueAfterPreview() }
        bossRuns.save(session)
        finishIfNeeded(session)
    }

    /// Saves a passed checkpoint once (a fail saves nothing) and freezes its result. A passed
    /// test out also marks the skipped lessons complete.
    private func finishCheckpoint(_ session: LessonSession) {
        guard checkpointResult == nil else { return }
        let result = makeCheckpointResult(of: session)
        analytics.track(.checkpointResult(
            unitId: checkpoint?.unitId ?? session.lesson.unitId, score: result.percent,
            passed: result.passed, isTestOut: checkpoint?.isTestOut ?? false
        ))
        if result.passed {
            queueSync(session, xp: result.xp)
            let growth = progressStore?.recordCheckpointPass(
                lessonId: session.lesson.id,
                unitId: checkpoint?.unitId ?? session.lesson.unitId,
                xp: result.xp,
                accuracyPercent: result.percent,
                isRetake: checkpoint?.isRetake ?? false,
                testOutLessonIds: result.testOutUnits == nil ? [] : checkpoint?.testOutLessonIds ?? []
            ).streakGrowth
            if growth?.milestone != nil { milestone = growth }
        }
        checkpointResult = result
    }

    /// Continue on lesson complete or a checkpoint result: the streak milestone first (S46),
    /// when this lesson reached one, then the cover closes.
    private func continueAfterComplete() {
        if milestone != nil, !showsMilestone {
            withAnimation(animation) { showsMilestone = true }
        } else {
            dismiss()
        }
    }

    private func makeCheckpointResult(of session: LessonSession) -> CheckpointResult {
        CheckpointResult(
            correct: session.correctCount, total: session.questionCount, launch: checkpoint,
            missedLessons: missedLessons(in: session)
        )
    }

    /// The unit's lessons the wrong answers came from, to go over after a fail.
    private func missedLessons(in session: LessonSession) -> [MissedLesson] {
        guard let library, let unit = library.units[session.lesson.unitId] else { return [] }
        return MissedLesson.find(
            missedExerciseIds: session.answers.filter { !$0.isCorrect }.map(\.exerciseId),
            in: unit,
            lessons: library.lessons,
            completedLessonIds: progressStore?.completedLessonIds ?? []
        )
    }

    /// Plays a finished lesson again from a failed checkpoint. A replay: half XP, no hearts.
    private func replayLesson(_ id: String) {
        guard let library, let lesson = library.lessons[id] else { return }
        let replay = LessonSession(lesson: lesson, items: library.playableItems(in: lesson), mode: .replay)
        guard !replay.isEmpty else { return }
        startedAt = .now
        completion = nil
        checkpointResult = nil
        withAnimation(animation) { session = replay }
    }

    /// "Try again" after a failed checkpoint: the same questions from the start.
    private func retryCheckpoint(_ session: LessonSession) {
        let items = library?.playableItems(in: session.lesson) ?? session.steps.filter { $0.attempt == 0 }.map(\.item)
        startedAt = .now
        checkpointResult = nil
        withAnimation(animation) {
            self.session = LessonSession(lesson: session.lesson, items: items, mode: .checkpoint)
        }
    }

    private func summary(of session: LessonSession) -> LessonCompleteSummary {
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
        applyPreviewLimit(to: review)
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
        case .checkpoint: "Question \(session.questionNumber) of \(session.questionCount), no hearts"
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
                case .live(let step): .live(.init(type: step.exerciseType.rawValue, fallbackId: step.fallback?.id ?? ""))
                }
            }
        )
        return LessonSession(lesson: lesson, items: items, mode: mode, hearts: 5)
    }
}
