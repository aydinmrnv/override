import SwiftUI

extension View {
    /// A short horizontal shake for a wrong answer (docs/11-design.md, "Motion and feedback").
    /// It runs once, when `isWrong` turns true, and never under Reduce Motion. `OptionCard`
    /// shakes by itself.
    public func shake(whenWrong isWrong: Bool) -> some View {
        modifier(WrongAnswerShake(isWrong: isWrong))
    }

    /// Shakes every time the count goes up, for something that can be tried again.
    public func shake(times: Int) -> some View {
        modifier(RepeatedShake(times: times))
    }
}

private struct WrongAnswerShake: ViewModifier {
    let isWrong: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .modifier(ShakeEffect(progress: isWrong && !reduceMotion ? 1 : 0))
            // Only turning wrong animates. A view that is reused for the next question goes
            // back to 0 without a second shake.
            .animation(isWrong && !reduceMotion ? .linear(duration: Motion.shake) : nil, value: isWrong)
    }
}

private struct RepeatedShake: ViewModifier {
    let times: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .modifier(ShakeEffect(progress: reduceMotion ? 0 : CGFloat(times)))
            .animation(reduceMotion ? nil : .linear(duration: Motion.shake), value: times)
    }
}

nonisolated private struct ShakeEffect: GeometryEffect {
    /// 0 to 1 is two full shakes, back at rest at every whole number.
    var progress: CGFloat

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: Spacing.xs * sin(progress * .pi * 4), y: 0))
    }
}

#Preview("Tap to shake") {
    @Previewable @State var isWrong = false
    OptionCard("Accidents fell by half.", status: isWrong ? .incorrect : .idle) { isWrong.toggle() }
        .padding(Spacing.screen)
        .background(LearnColor.background)
}
