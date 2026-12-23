import DesignSystem
import SwiftUI

/// Asks before a lesson closes and its progress is lost (docs/19-screens.md, S13). Our own sheet,
/// not an alert: the system's glass turns gray over the dark stage, and its buttons are hard to read.
struct QuitLessonSheet: View {
    let onKeepGoing: () -> Void
    let onQuit: () -> Void

    var body: some View {
        ScrollingSheetContent(fitsContent: true) {
            VStack(alignment: .leading, spacing: Spacing.md) {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text("Quit this lesson?")
                        .font(LearnFont.title)
                        .foregroundStyle(LearnColor.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                    Text("You'll lose your progress in this lesson.")
                        .font(LearnFont.body)
                        .foregroundStyle(LearnColor.textSecondary)
                }
                .fixedSize(horizontal: false, vertical: true)
                VStack(spacing: Spacing.xs) {
                    PrimaryButton("Keep going", action: onKeepGoing)
                    Button("Quit", role: .destructive, action: onQuit)
                        .buttonStyle(.learnText)
                        .frame(maxWidth: .infinity)
                }
            }
        }
    }
}

#Preview("Light") {
    LearnColor.stage.sheet(isPresented: .constant(true)) { QuitLessonSheet(onKeepGoing: {}, onQuit: {}) }
}

#Preview("Dark") {
    LearnColor.stage.sheet(isPresented: .constant(true)) { QuitLessonSheet(onKeepGoing: {}, onQuit: {}) }
        .preferredColorScheme(.dark)
}

#Preview("Largest Dynamic Type") {
    LearnColor.stage.sheet(isPresented: .constant(true)) {
        QuitLessonSheet(onKeepGoing: {}, onQuit: {}).dynamicTypeSize(.accessibility5)
    }
}
