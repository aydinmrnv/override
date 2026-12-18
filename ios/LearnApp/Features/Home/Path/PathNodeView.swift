import DesignSystem
import SwiftUI

/// One node on the path (docs/19-screens.md, S8, node states). The parent decides what a tap
/// does; this view only draws the state and reads it to VoiceOver.
struct PathNodeView: View {
    let node: PathModel.Node
    let onTap: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pulses = false

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: Spacing.xs) {
                circle
                if !caption.isEmpty {
                    Text(verbatim: caption)
                        .font(LearnFont.caption)
                        .foregroundStyle(node.state == .current ? LearnColor.textPrimary : LearnColor.textSecondary)
                        .multilineTextAlignment(.center)
                        .lineLimit(3)
                }
            }
            .frame(minWidth: Size.minTouchTarget, minHeight: Size.minTouchTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityHint(accessibilityHint)
        .onAppear { pulses = node.state == .current && !reduceMotion }
    }

    private var diameter: CGFloat { node.state == .current ? Size.pathNodeCurrent : Size.pathNode }

    private var circle: some View {
        ZStack {
            if node.state == .current {
                // The ring pulses; under Reduce Motion it stays still.
                Circle()
                    .stroke(LearnColor.accent.opacity(Opacity.disabled), lineWidth: Spacing.xxs)
                    .frame(width: diameter + Spacing.sm, height: diameter + Spacing.sm)
                    .scaleEffect(pulses ? Motion.pulseScale : 1)
                    .animation(pulses ? .easeInOut(duration: Motion.pulse).repeatForever(autoreverses: true) : nil, value: pulses)
            }
            Circle()
                .fill(fill)
                .frame(width: diameter, height: diameter)
                .overlay {
                    Circle().strokeBorder(
                        LearnColor.border,
                        style: StrokeStyle(lineWidth: Size.borderWidth, dash: node.state == .comingSoon ? [Spacing.xxs] : [])
                    )
                }
            Image(systemName: glyph)
                .font(LearnFont.title)
                .foregroundStyle(glyphColor)
        }
        .accessibilityHidden(true)
    }

    private var fill: Color {
        switch node.state {
        case .current, .available: LearnColor.accent
        case .complete: LearnColor.success
        case .locked, .comingSoon: LearnColor.surface
        }
    }

    private var glyphColor: Color {
        switch node.state {
        case .current, .available, .complete: LearnColor.textOnAccent
        case .locked, .comingSoon: LearnColor.textTertiary
        }
    }

    private var glyph: String {
        switch node.kind {
        case .checkpoint: return "flag.fill"
        case .boss: return "flag.checkered"
        case .lesson:
            switch node.state {
            case .complete: return "checkmark"
            case .current, .available: return "play.fill"
            case .locked: return "lock.fill"
            case .comingSoon: return "clock"
            }
        }
    }

    private var caption: String {
        switch node.kind {
        case .lesson: node.title
        case .checkpoint: String(localized: "Checkpoint")
        case .boss: String(localized: "Boss level")
        }
    }

    private var accessibilityLabel: Text {
        let state: Text = switch node.state {
        case .current: Text("current")
        case .available: Text("available")
        case .complete: Text("complete")
        case .locked: Text("locked")
        case .comingSoon: Text("coming soon")
        }
        switch node.kind {
        case .lesson(let number):
            return Text("Lesson \(number), \(node.title), \(state)")
        case .checkpoint:
            return Text("Checkpoint, \(state)")
        case .boss:
            return Text("Boss level, \(state)")
        }
    }

    private var accessibilityHint: Text {
        if node.kind == .checkpoint, node.state == .locked { return Text("Test out") }
        return switch node.state {
        case .current, .available: Text("Start")
        case .complete: Text("Replay")
        case .locked, .comingSoon: Text("")
        }
    }
}
