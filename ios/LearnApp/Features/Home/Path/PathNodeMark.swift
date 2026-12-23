import DesignSystem
import SwiftUI

/// A node's mark: a check when done, the ring with a dot where the learner is, an empty ring
/// ahead. Checkpoints and boss levels are tiles with a flag. Decorative.
struct PathNodeMark: View {
    let node: PathModel.Node
    let diameter: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pulses = false
    /// Goes up when the node is finished while on screen, for the ring that spreads and the tap.
    @State private var completions = 0

    var body: some View {
        ZStack {
            PathNodeRipple(diameter: diameter, completions: completions)
            switch node.kind {
            case .lesson: lesson
            case .checkpoint: tile("flag.fill")
            case .boss: tile("flag.checkered")
            }
        }
        .frame(width: diameter, height: diameter)
        .accessibilityHidden(true)
        .onAppear { pulses = node.state == .current && !reduceMotion }
        .onChange(of: node.state) { old, new in
            pulses = new == .current && !reduceMotion
            if new == .complete, old != .complete { completions += 1 }
        }
        .haptic(.impact, trigger: completions)
    }

    @ViewBuilder
    private var lesson: some View {
        switch node.state {
        case .complete:
            Circle().fill(LearnColor.accent)
                .overlay { symbol("checkmark", LearnColor.textOnAccent) }
                .transition(reduceMotion ? .opacity : .scale(scale: 0.5).combined(with: .opacity))
        case .current:
            // The dot breathes; under Reduce Motion it stays still.
            ProgressRing(done: 0, total: 1, size: diameter, lineWidth: Size.pathRing, trackOpacity: 1)
                .rotationEffect(.degrees(45))
                // Only the scale: a layout change caught in an endless animation leaves the ring out of line.
                .animation(pulses ? .easeInOut(duration: Motion.pulse).repeatForever(autoreverses: true) : nil) {
                    $0.scaleEffect(pulses ? Motion.pulseScale : 1)
                }
        case .available:
            ring(LearnColor.accent)
        case .locked:
            ring(LearnColor.textTertiary.opacity(Opacity.disabled))
        case .comingSoon:
            ring(LearnColor.textTertiary.opacity(Opacity.disabled), dash: [Spacing.xxs])
        }
    }

    private func ring(_ color: Color, dash: [CGFloat] = []) -> some View {
        Circle().strokeBorder(color, style: StrokeStyle(lineWidth: Size.pathRing, dash: dash))
    }

    private func tile(_ name: String) -> some View {
        let isFilled = node.state == .complete || node.state == .current
        return RoundedRectangle(cornerRadius: Radius.small, style: .continuous)
            .fill(isFilled ? LearnColor.accent : LearnColor.textTertiary.opacity(Opacity.tint))
            .overlay {
                symbol(node.state == .complete ? "checkmark" : name,
                       isFilled ? LearnColor.textOnAccent : node.state == .available ? LearnColor.accent : LearnColor.textSecondary)
            }
    }

    private func symbol(_ name: String, _ color: Color) -> some View {
        Image(systemName: name)
            .resizable()
            .scaledToFit()
            .fontWeight(.bold)
            .foregroundStyle(color)
            .frame(width: diameter * 0.44, height: diameter * 0.44)
    }
}

/// A ring that spreads from a node once when its lesson is finished. Still under Reduce Motion.
private struct PathNodeRipple: View {
    let diameter: CGFloat
    let completions: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    nonisolated private struct Frame {
        var opacity = 0.0
        var scale: CGFloat = 1
    }

    var body: some View {
        let isVisible = !reduceMotion
        Circle()
            .stroke(LearnColor.accent, lineWidth: Spacing.xxs)
            .frame(width: diameter, height: diameter)
            .keyframeAnimator(initialValue: Frame(), trigger: completions) { content, frame in
                content
                    .scaleEffect(frame.scale)
                    .opacity(isVisible ? frame.opacity : 0)
            } keyframes: { _ in
                KeyframeTrack(\.opacity) {
                    MoveKeyframe(1)
                    LinearKeyframe(0, duration: Motion.settle)
                }
                KeyframeTrack(\.scale) {
                    MoveKeyframe(1)
                    CubicKeyframe(Motion.rippleScale, duration: Motion.settle)
                }
            }
            .allowsHitTesting(false)
    }
}
