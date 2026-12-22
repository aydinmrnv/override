import DesignSystem
import Models
import SwiftUI

/// "+5s" that floats from the Daily Catch timer after a wrong tap (docs/19-screens.md, S35).
/// Under Reduce Motion it only fades. VoiceOver hears the penalty as an announcement instead.
struct DailyCatchPenalty: View {
    let wrongTaps: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    nonisolated private struct Frame {
        var opacity = 0.0
        var offset: CGFloat = 0
    }

    var body: some View {
        let moves = !reduceMotion
        Text("+\(DailyCatchRound.wrongTapPenaltyMs / 1_000)s")
            .font(LearnFont.headline)
            .monospacedDigit()
            .foregroundStyle(LearnColor.error)
            .padding(.horizontal, Spacing.sm)
            .padding(.vertical, Spacing.xxs)
            .background(LearnColor.surfaceElevated, in: Capsule())
            .overlay(Capsule().strokeBorder(LearnColor.error, lineWidth: Size.borderWidth))
            .keyframeAnimator(initialValue: Frame(), trigger: wrongTaps) { content, frame in
                content
                    .opacity(frame.opacity)
                    .offset(y: moves ? frame.offset : 0)
            } keyframes: { _ in
                KeyframeTrack(\.opacity) {
                    LinearKeyframe(1, duration: 0.15)
                    LinearKeyframe(1, duration: 0.85)
                    LinearKeyframe(0, duration: 0.3)
                }
                KeyframeTrack(\.offset) {
                    MoveKeyframe(0)
                    CubicKeyframe(Spacing.md, duration: 1.3)
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

#Preview("Penalty and shake") {
    @Previewable @State var wrongTaps = 0
    VStack(spacing: Spacing.lg) {
        DailyCatchPenalty(wrongTaps: wrongTaps)
        OptionCard("Accidents fell by half.", status: wrongTaps > 0 ? .incorrect : .idle) { wrongTaps += 1 }
    }
    .padding(Spacing.screen)
    .background(LearnColor.background)
}
