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

/// A short horizontal shake on the card that was tapped wrong. It runs once, when `isWrong`
/// turns true, and never under Reduce Motion.
struct WrongTapShake: ViewModifier {
    let isWrong: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .modifier(ShakeEffect(progress: isWrong && !reduceMotion ? 1 : 0))
            .animation(reduceMotion ? nil : .linear(duration: Motion.quick * 2), value: isWrong)
    }
}

nonisolated private struct ShakeEffect: GeometryEffect {
    /// 0 to 1 is two full shakes, back at rest at both ends.
    var progress: CGFloat

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: Spacing.xs * sin(progress * .pi * 4), y: 0))
    }
}

#Preview("Penalty and shake") {
    @Previewable @State var wrongTaps = 0
    VStack(spacing: Spacing.lg) {
        DailyCatchPenalty(wrongTaps: wrongTaps)
        OptionCard("Accidents fell by half.", status: wrongTaps > 0 ? .incorrect : .idle) { wrongTaps += 1 }
            .modifier(WrongTapShake(isWrong: wrongTaps > 0))
    }
    .padding(Spacing.screen)
    .background(LearnColor.background)
}
