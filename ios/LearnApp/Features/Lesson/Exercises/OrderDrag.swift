import DesignSystem
import SwiftUI

/// A placed step being dragged to another place (docs/19-screens.md, S19). The order itself only
/// changes when the learner lets go, so a drag that is interrupted leaves everything as it was.
nonisolated struct OrderDrag: Hashable, Sendable {
    /// Where the step was when the drag started.
    let from: Int
    /// How far the finger has moved down (negative: up).
    var translation: CGFloat
    /// Row heights by place, and the gap between rows.
    let heights: [CGFloat]
    let spacing: CGFloat

    /// The place the step would take now: it passes a row once it is half way over it.
    var target: Int {
        guard heights.indices.contains(from) else { return from }
        let step = translation < 0 ? -1 : 1
        var target = from
        var passed: CGFloat = 0
        while heights.indices.contains(target + step) {
            let row = heights[target + step] + spacing
            guard abs(translation) > passed + row / 2 else { break }
            passed += row
            target += step
        }
        return target
    }

    /// Where the row at `position` shows up while the drag is on.
    func shownPosition(of position: Int) -> Int {
        if position == from { return target }
        if position > from, position <= target { return position - 1 }
        if position < from, position >= target { return position + 1 }
        return position
    }

    /// How far to move the row at `position`: the dragged one follows the finger as far as the
    /// list goes, the ones it passed make room.
    func offset(of position: Int) -> CGFloat {
        guard heights.indices.contains(from) else { return 0 }
        if position == from {
            let above = heights[..<from].reduce(0) { $0 + $1 + spacing }
            let below = heights[(from + 1)...].reduce(0) { $0 + $1 + spacing }
            return min(max(translation, -above), below)
        }
        return CGFloat(shownPosition(of: position) - position) * (heights[from] + spacing)
    }
}

/// The touch area over the grip at the end of a placed step. Dragging it moves the step.
/// VoiceOver uses the step's "Move up" and "Move down" actions instead.
struct OrderDragHandle: View {
    /// The finger moved this far from where it started.
    let onDrag: (CGFloat) -> Void
    let onDrop: () -> Void
    /// The system took the touch away, for example for a phone call.
    let onCancel: () -> Void

    @GestureState private var isTouching = false

    var body: some View {
        Color.clear
            .frame(width: Size.minTouchTarget)
            .contentShape(Rectangle())
            // Global, because the handle itself moves with the finger.
            .gesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .global)
                    .updating($isTouching) { _, state, _ in state = true }
                    .onChanged { onDrag($0.translation.height) }
                    .onEnded { _ in onDrop() }
            )
            .onChange(of: isTouching) { _, isTouching in
                // After a normal drop this finds nothing left to cancel.
                if !isTouching { onCancel() }
            }
            .accessibilityHidden(true)
    }
}
