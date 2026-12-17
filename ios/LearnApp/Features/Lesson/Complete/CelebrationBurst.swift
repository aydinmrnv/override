import DesignSystem
import SwiftUI

/// The one celebration moment on lesson complete (docs/11-design.md, Motion): sparkles in the
/// `celebration` color fly out from the center and fade. Under Reduce Motion they appear in
/// place around the center and only fade. Decorative, so VoiceOver skips it.
///
/// The burst starts when `isActive` turns `true`, including when it is already `true` on
/// first appearance, so a parent may flip it in its own `onAppear`.
struct CelebrationBurst: View {
    /// `false` removes the sparkles at once (the learner skipped). Turn it off without animation.
    let isActive: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hasBurst = false

    var body: some View {
        ZStack {
            // Removing the sparkles (not only fading them) is what makes a skip visible: the
            // running fly-out and fade animations end with the views.
            if isActive {
                ForEach(0..<CelebrationTiming.sparkleCount, id: \.self) { index in
                    Image(systemName: index.isMultiple(of: 2) ? "sparkle" : "star.fill")
                        .font(index.isMultiple(of: 2) ? LearnFont.title : LearnFont.headline)
                        .foregroundStyle(LearnColor.celebration)
                        .offset(offset(for: index))
                        .scaleEffect(hasBurst || reduceMotion ? 1 : CelebrationTiming.startScale)
                }
            }
        }
        .opacity(hasBurst ? 0 : 1)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onChange(of: isActive, initial: true) { burst() }
    }

    private func burst() {
        guard isActive, !hasBurst else { return }
        withAnimation(.easeOut(duration: CelebrationTiming.burst)) { hasBurst = true }
    }

    private func offset(for index: Int) -> CGSize {
        // Under Reduce Motion the sparkles sit at their final spot from the start: no motion.
        guard hasBurst || reduceMotion else { return .zero }
        let angle = Double(index) / Double(CelebrationTiming.sparkleCount) * 2 * .pi
        return CGSize(
            width: cos(angle) * CelebrationTiming.radius,
            height: sin(angle) * CelebrationTiming.radius
        )
    }
}

/// Timing of the lesson complete celebration. Everything ends by `total`, under the
/// 2 second limit in docs/11-design.md.
enum CelebrationTiming {
    /// Sparkles flying out and fading.
    static let burst: Double = 1.2
    /// XP ticking up from 0.
    static let xpCount: Double = 1.2
    /// When the celebration is over and a tap no longer means "skip".
    static let total: Double = 1.5
    static let sparkleCount = 8
    static let radius: CGFloat = Spacing.xl * 2
    static let startScale: CGFloat = 0.3
}

#Preview("Light") {
    CelebrationBurst(isActive: true)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(LearnColor.background)
}

#Preview("Dark") {
    CelebrationBurst(isActive: true)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(LearnColor.background)
        .preferredColorScheme(.dark)
}
