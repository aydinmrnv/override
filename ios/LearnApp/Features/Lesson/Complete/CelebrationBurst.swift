import DesignSystem
import SwiftUI

/// The one celebration moment on a reward screen (docs/11-design.md, Motion): sparkles in the
/// `heroMark` color fly out from the center, hang there, then fade. Put it behind the
/// symbol it celebrates. Under Reduce Motion the sparkles appear in place and only fade.
/// Decorative, so VoiceOver skips it.
///
/// The burst starts when `isActive` turns `true`, including when it is already `true` on
/// first appearance, so a parent may flip it in its own `onAppear`.
struct CelebrationBurst: View {
    /// `false` removes the sparkles at once (the learner skipped). Turn it off without animation.
    let isActive: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hasBurst = false
    @State private var hasFaded = false

    var body: some View {
        ZStack {
            // Removing the sparkles (not only fading them) is what makes a skip visible: the
            // running fly-out and fade animations end with the views.
            if isActive {
                ForEach(Array(Sparkle.all.enumerated()), id: \.offset) { _, sparkle in
                    let isOut = hasBurst || reduceMotion
                    Image(systemName: sparkle.symbol)
                        .font(sparkle.isLarge ? LearnFont.largeTitle : LearnFont.title)
                        .foregroundStyle(LearnColor.heroMark)
                        .rotationEffect(.degrees(isOut ? sparkle.rotation : 0))
                        .scaleEffect(isOut ? 1 : CelebrationTiming.startScale)
                        .offset(isOut ? sparkle.offset : .zero)
                        // At once: a fade in would be delayed together with the fade out.
                        .transition(.identity)
                }
            }
        }
        .fixedSize()
        .opacity(hasFaded ? 0 : 1)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task(id: isActive) { await burst() }
    }

    private func burst() async {
        guard isActive, !hasBurst else { return }
        withAnimation(.spring(duration: CelebrationTiming.flyOut, bounce: 0.3)) { hasBurst = true }
        // The fade waits until the sparkles are out, so they are seen at full color.
        try? await Task.sleep(for: .seconds(CelebrationTiming.fadeDelay))
        withAnimation(.easeIn(duration: CelebrationTiming.fade)) { hasFaded = true }
    }

    /// One sparkle: a fixed, uneven scatter, so the burst looks loose but is the same each time.
    nonisolated private struct Sparkle {
        let symbol: String
        /// Degrees around the center, 0 to the right.
        let angle: Double
        /// Of `CelebrationTiming.radius`.
        let distance: Double
        let rotation: Double
        let isLarge: Bool

        var offset: CGSize {
            let radians = angle * .pi / 180
            return CGSize(
                width: cos(radians) * distance * CelebrationTiming.radius,
                height: sin(radians) * distance * CelebrationTiming.radius
            )
        }

        static let all: [Sparkle] = [
            Sparkle(symbol: "sparkle", angle: 8, distance: 1.2, rotation: 20, isLarge: true),
            Sparkle(symbol: "star.fill", angle: 38, distance: 0.85, rotation: -25, isLarge: false),
            Sparkle(symbol: "sparkle", angle: 142, distance: 0.9, rotation: 15, isLarge: false),
            Sparkle(symbol: "star.fill", angle: 171, distance: 1.25, rotation: 30, isLarge: true),
            Sparkle(symbol: "sparkle", angle: 198, distance: 0.8, rotation: -15, isLarge: false),
            Sparkle(symbol: "star.fill", angle: 222, distance: 1.1, rotation: 12, isLarge: false),
            Sparkle(symbol: "sparkle", angle: 250, distance: 0.75, rotation: 35, isLarge: true),
            Sparkle(symbol: "star.fill", angle: 285, distance: 0.8, rotation: -30, isLarge: false),
            Sparkle(symbol: "sparkle", angle: 324, distance: 1.15, rotation: 10, isLarge: true),
            Sparkle(symbol: "star.fill", angle: 342, distance: 0.8, rotation: 24, isLarge: false),
        ]
    }
}

/// Timing of a reward screen's celebration. Everything ends by `arrival` plus `total`, under the
/// 2 second limit in docs/11-design.md.
nonisolated enum CelebrationTiming {
    /// The screen slides in first, so nothing is missed.
    static let arrival: Double = 0.3
    /// Sparkles flying out.
    static let flyOut: Double = 0.6
    /// The sparkles hold at full color until here, then fade.
    static let fadeDelay: Double = 1.0
    static let fade: Double = 0.4
    /// XP ticking up from 0.
    static let xpCount: Double = 1.2
    /// When today fills in on the week.
    static let todayDelay: Double = 0.9
    /// Between one stat tile and the next coming in.
    static let tileStagger: Double = 0.08
    /// When the celebration is over and a tap no longer means "skip".
    static let total: Double = 1.5
    static let radius: CGFloat = Spacing.xl * 2
    static let startScale: CGFloat = 0.3
}

/// Fades and lifts a view in when `isShown` turns true, `order` steps after the first one.
/// Shown at once under Reduce Motion.
struct StaggeredEntrance: ViewModifier {
    let isShown: Bool
    let order: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let isIn = isShown || reduceMotion
        content
            .opacity(isIn ? 1 : 0)
            .offset(y: isIn ? 0 : Spacing.sm)
            .animation(
                reduceMotion ? nil : .spring(duration: Motion.quick * 2).delay(Double(order) * CelebrationTiming.tileStagger),
                value: isShown
            )
    }
}

#Preview("Light") {
    CelebrationBurst(isActive: true)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(LearnColor.hero)
}

#Preview("Dark") {
    CelebrationBurst(isActive: true)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(LearnColor.hero)
        .preferredColorScheme(.dark)
}
