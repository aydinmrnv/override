import DesignSystem
import Models
import SwiftUI

/// Profile tab: streak, XP, stats, Sparks, settings, subscription. Settings only for now.
struct ProfileView: View {
    @AppStorage(Haptics.enabledKey) private var hapticsEnabled = Haptics.enabledByDefault
    @Environment(SetupStore.self) private var setupStore

    @State private var showsRedoSetup = false
    /// Shown under the Redo setup row after saving (S57).
    @State private var redoConfirmation: String?

    var body: some View {
        NavigationStack {
            List {
                learningSection
                Section {
                    Toggle(isOn: $hapticsEnabled) {
                        VStack(alignment: .leading, spacing: Spacing.xxs) {
                            Text("Haptics")
                                .font(LearnFont.body)
                                .foregroundStyle(LearnColor.textPrimary)
                            Text("Vibrations for answers and taps.")
                                .font(LearnFont.footnote)
                                .foregroundStyle(LearnColor.textSecondary)
                        }
                    }
                    .haptic(.selection, trigger: hapticsEnabled)
                } header: {
                    Text("Settings")
                }
                .listRowBackground(LearnColor.surface)
            }
            .scrollContentBackground(.hidden)
            .background(LearnColor.background)
            .navigationTitle("Profile")
            .navigationDestination(isPresented: $showsRedoSetup) {
                OnboardingQuestionsView(mode: .redo, current: setupStore.answers, onFinish: finishRedoSetup)
            }
        }
    }

    /// S39 Learning section: Redo setup with the current profile as detail text.
    private var learningSection: some View {
        Section {
            Button {
                redoConfirmation = nil
                showsRedoSetup = true
            } label: {
                LabeledContent {
                    Text(verbatim: setupStore.learnerProfile.title)
                        .foregroundStyle(LearnColor.textSecondary)
                } label: {
                    Text("Redo setup")
                        .foregroundStyle(LearnColor.textPrimary)
                }
                .font(LearnFont.body)
                .frame(minHeight: Size.minTouchTarget)
                .contentShape(Rectangle())
            }
            .accessibilityHint(Text("Answers the setup questions again to move your start point."))
        } header: {
            Text("Learning")
        } footer: {
            if let redoConfirmation {
                Text(verbatim: redoConfirmation)
                    .font(LearnFont.footnote)
                    .foregroundStyle(LearnColor.textSecondary)
            }
        }
        .listRowBackground(LearnColor.surface)
    }

    /// Pops back to Settings and shows (and announces) where the path now starts (S57).
    private func finishRedoSetup() {
        showsRedoSetup = false
        let message = Self.redoConfirmation(for: setupStore.learnerProfile, planner: PathPlanner(library: .bundled()))
        redoConfirmation = message
        AccessibilityNotification.Announcement(message).post()
    }

    /// "Your path now starts at Unit {n}." When the start unit isn't in the content on this device,
    /// a plain saved message instead.
    static func redoConfirmation(for profile: LearnerProfile, planner: PathPlanner) -> String {
        if let unit = planner.startUnit(for: profile), let number = planner.number(of: unit.id) {
            return String(localized: "Your path now starts at Unit \(number).", comment: "Redo setup confirmation under the Settings row.")
        }
        return String(localized: "Your answers are saved.", comment: "Redo setup confirmation when the start unit is not downloaded.")
    }
}

#Preview("Light") {
    ProfileView().environment(SetupStore.preview())
}

#Preview("Dark") {
    ProfileView()
        .environment(SetupStore.preview(answers: SetupAnswers(shippedLevel: .prototype, gitLevel: .usesIt, aiTools: [.aiEditor], buildGoal: .product)))
        .preferredColorScheme(.dark)
}

#Preview("Largest Dynamic Type") {
    ProfileView().environment(SetupStore.preview()).dynamicTypeSize(.accessibility5)
}
