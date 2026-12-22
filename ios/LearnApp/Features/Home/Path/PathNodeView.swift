import DesignSystem
import SwiftUI

/// One node on the path (docs/19-screens.md, S8, node states). The parent decides what a tap
/// does; this view only draws the state and reads it to VoiceOver.
struct PathNodeView: View {
    let node: PathModel.Node
    let onTap: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pulses = false
    /// The circle grows with the text size, up to `Size.pathNodeMax`.
    @ScaledMetric(relativeTo: .title2) private var scale: CGFloat = 1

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
                if node.isOptional {
                    Text("Optional")
                        .font(LearnFont.caption)
                        .foregroundStyle(LearnColor.textSecondary)
                }
            }
            .frame(minWidth: Size.minTouchTarget, minHeight: Size.minTouchTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityHint(accessibilityHint)
        .onAppear { pulses = node.state == .current && !reduceMotion }
    }

    private var diameter: CGFloat {
        let base = node.state == .current ? Size.pathNodeCurrent : Size.pathNode
        return min(max(base * scale, base), Size.pathNodeMax)
    }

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
                // Stops growing where the circle does, so the glyph stays inside it.
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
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
            let label = Text("Lesson \(number), \(node.title), \(state)")
            return node.isOptional ? Text("\(label), optional") : label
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

private struct PathNodePreviewColumn: View {
    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.md) {
                PathNodeView(node: node(.lesson(number: 1), .complete)) {}
                PathNodeView(node: node(.lesson(number: 2), .current)) {}
                PathNodeView(node: node(.lesson(number: 3), .locked)) {}
                PathNodeView(node: node(.checkpoint, .locked)) {}
                PathNodeView(node: node(.boss, .locked)) {}
            }
            .frame(maxWidth: .infinity)
            .padding(Spacing.screen)
        }
        .background(LearnColor.background)
    }

    private func node(_ kind: PathModel.Node.Kind, _ state: PathModel.Node.State) -> PathModel.Node {
        PathModel.Node(id: "n", kind: kind, title: "Your first session", state: state, lessonsInUnit: 5, estimatedMinutes: 5)
    }
}

#Preview("Light") { PathNodePreviewColumn() }

#Preview("Dark") { PathNodePreviewColumn().preferredColorScheme(.dark) }

#Preview("Largest Dynamic Type") { PathNodePreviewColumn().dynamicTypeSize(.accessibility5) }
