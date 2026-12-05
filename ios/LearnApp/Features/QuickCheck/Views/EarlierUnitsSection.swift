import DesignSystem
import Models
import SwiftUI

/// Units before the learner's start point, each with a "Quick check" button or a "Skipped" tag
/// (docs/19-screens.md, S8 unit headers and S54). A simple entry point until the path (S8) is built:
/// shown on the Learn tab for Builders and Shippers, hidden for Starters.
struct EarlierUnitsSection: View {
    let library: ContentLibrary
    /// Opens a lesson through the normal start flow (hearts check included).
    let onPlayLesson: (String) -> Void

    @Environment(SetupStore.self) private var setupStore: SetupStore?
    @Environment(UnitProgressStore.self) private var unitProgressStore: UnitProgressStore?

    @State private var introUnit: Models.Unit?
    /// Set by Start on the intro; the runner opens once the sheet is gone (never a cover over a sheet).
    @State private var unitToStart: Models.Unit?
    @State private var run: QuickCheckRun?
    /// Set by "Play Unit {n}"; the lesson opens once the quick check cover is gone.
    @State private var lessonAfterRun: String?

    var body: some View {
        let units = earlierUnits
        if !units.isEmpty {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                Text("Earlier units")
                    .font(LearnFont.headline)
                    .foregroundStyle(LearnColor.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                ForEach(units) { unit in
                    EarlierUnitRow(
                        unit: unit,
                        number: planner.number(of: unit.id) ?? 0,
                        isSkipped: unitProgressStore?.isSkipped(unit.id) == true,
                        offersQuickCheck: offersQuickCheck(unit),
                        onQuickCheck: { introUnit = unit }
                    )
                }
            }
            .sheet(item: $introUnit, onDismiss: startPendingRun) { unit in
                QuickCheckIntroView(
                    unit: unit,
                    unitNumber: planner.number(of: unit.id) ?? 0,
                    onStart: {
                        unitToStart = unit
                        introUnit = nil
                    },
                    onNotNow: { introUnit = nil }
                )
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
            }
            .fullScreenCover(item: $run, onDismiss: playLessonAfterRun) { run in
                LessonRunnerView(quickCheck: run, unitProgressStore: unitProgressStore) {
                    lessonAfterRun = firstLesson(of: run.unit)
                }
            }
        }
    }

    // MARK: - Path

    private var planner: PathPlanner { PathPlanner(library: library) }

    private var profile: LearnerProfile? { setupStore?.learnerProfile }

    private var progress: PathProgress { unitProgressStore?.pathProgress ?? PathProgress() }

    /// Units before the start point, in path order.
    private var earlierUnits: [Models.Unit] {
        planner.units.filter { planner.isBeforeStart($0.id, for: profile) }
    }

    /// A unit not yet completed or skipped, whose checkpoint has enough items on this device.
    private func offersQuickCheck(_ unit: Models.Unit) -> Bool {
        planner.offersQuickCheck(unit.id, for: profile, progress: progress)
            && QuickCheck.isAvailable(for: unit, in: library)
    }

    /// The unit's first lesson on this device. Lesson progress arrives with the progress store, so
    /// "first unplayed" is the first lesson for now.
    private func firstLesson(of unit: Models.Unit) -> String? {
        unit.lessonIds.first { library.lessons[$0] != nil }
    }

    // MARK: - Actions

    private func startPendingRun() {
        guard let unit = unitToStart else { return }
        unitToStart = nil
        run = QuickCheckRun(unit: unit, unitNumber: planner.number(of: unit.id) ?? 0, library: library)
    }

    private func playLessonAfterRun() {
        guard let lessonId = lessonAfterRun else { return }
        lessonAfterRun = nil
        onPlayLesson(lessonId)
    }
}

/// One earlier unit: number, title, and either the quick check button or the skipped tag.
private struct EarlierUnitRow: View {
    let unit: Models.Unit
    let number: Int
    let isSkipped: Bool
    let offersQuickCheck: Bool
    let onQuickCheck: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text("Unit \(number)")
                    .font(LearnFont.footnote)
                    .foregroundStyle(LearnColor.textSecondary)
                Text(verbatim: unit.title)
                    .font(LearnFont.headline)
                    .foregroundStyle(LearnColor.textPrimary)
                tag
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            if offersQuickCheck {
                SecondaryButton("Quick check", action: onQuickCheck)
                    .accessibilityLabel(Text("Quick check, Unit \(number)"))
                    .accessibilityHint(Text("Skip this unit if you already know it."))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Spacing.card)
        .background(LearnColor.surface, in: RoundedRectangle(cornerRadius: Radius.large, style: .continuous))
    }

    @ViewBuilder
    private var tag: some View {
        if isSkipped {
            Label("Skipped", systemImage: "forward.end.fill")
                .font(LearnFont.footnote)
                .foregroundStyle(LearnColor.textSecondary)
        } else {
            Text("Before your start point")
                .font(LearnFont.footnote)
                .foregroundStyle(LearnColor.textSecondary)
        }
    }
}

#Preview("Light") {
    ScrollView {
        EarlierUnitsSection(library: .bundled()) { _ in }.padding(Spacing.screen)
    }
    .environment(EarlierUnitsPreview.builderSetup())
    .environment(UnitProgressStore.preview())
}

#Preview("Dark") {
    ScrollView {
        EarlierUnitsSection(library: .bundled()) { _ in }.padding(Spacing.screen)
    }
    .environment(EarlierUnitsPreview.builderSetup())
    .environment(UnitProgressStore.preview())
    .preferredColorScheme(.dark)
}

#Preview("Largest Dynamic Type") {
    ScrollView {
        EarlierUnitsSection(library: .bundled()) { _ in }.padding(Spacing.screen)
    }
    .environment(EarlierUnitsPreview.builderSetup())
    .environment(UnitProgressStore.preview())
    .dynamicTypeSize(.accessibility5)
}

private enum EarlierUnitsPreview {
    static func builderSetup() -> SetupStore {
        SetupStore.preview(answers: SetupAnswers(shippedLevel: .prototype, gitLevel: .aiDoesIt, aiTools: [.appBuilder], buildGoal: .website))
    }
}
