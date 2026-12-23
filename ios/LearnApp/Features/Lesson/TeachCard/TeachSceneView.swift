import DesignSystem
import Models
import SwiftUI

/// The parts of a story and what moves between them, drawn for the dark stage. The view around
/// it draws the stage (`.stageCard()`). Steps that show the same parts keep them in place, so
/// only what changed moves.
/// At accessibility text sizes the parts stand in one column, and each message says between
/// which parts it goes instead of pointing. VoiceOver always hears it that way.
struct TeachSceneView: View {
    let scene: TeachScene

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var isStacked: Bool { dynamicTypeSize.isAccessibilitySize }

    var body: some View {
        VStack(spacing: Spacing.xs) {
            ForEach(scene.rows.indices, id: \.self) { row in
                self.row(row)
                if row < scene.rows.count - 1 {
                    gap(below: row)
                }
            }
        }
    }

    // MARK: Rows

    private func row(_ row: Int) -> some View {
        let parts = scene.rows[row].compactMap { id in scene.parts.first { $0.id == id } }
        let layout = isStacked
            ? AnyLayout(VStackLayout(spacing: Spacing.xs))
            : AnyLayout(HStackLayout(spacing: 0))
        return layout {
            ForEach(parts) { part in
                if part.id != parts.first?.id {
                    across(row)
                }
                TeachScenePartView(part: part, emphasis: emphasis(of: part))
            }
        }
        // Parts side by side are equally tall, so neither jumps when the other one changes.
        .fixedSize(horizontal: false, vertical: true)
    }

    private func emphasis(of part: TeachScene.Part) -> TeachScenePartView.Emphasis {
        guard let active = scene.active else { return .normal }
        if active.contains(part.id) { return .active }
        let isTalking = (scene.messages ?? []).contains { $0.from == part.id || $0.to == part.id }
        return isTalking ? .normal : .quiet
    }

    /// The arrows between two parts side by side.
    @ViewBuilder private func across(_ row: Int) -> some View {
        let messages = moving(on: .across(row: row))
        if isStacked {
            ForEach(messages.indices, id: \.self) { routeText(messages[$0]) }
        } else {
            VStack(spacing: Spacing.sm) {
                ForEach(messages.indices, id: \.self) { index in
                    let pointsRight = messages[index].from == scene.rows[row].first
                    SceneArrow(direction: pointsRight ? .right : .left)
                        .stroke(LearnColor.stageMark, style: SceneArrow.style)
                        .frame(height: Spacing.xs)
                }
            }
            .padding(.horizontal, Spacing.xxs)
            .frame(width: Size.minTouchTarget)
            .frame(maxHeight: .infinity)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: messages.map(spoken).joined(separator: ", ")))
            .accessibilityHidden(messages.isEmpty)
        }
    }

    // MARK: Between rows

    @ViewBuilder private func gap(below row: Int) -> some View {
        if isStacked {
            let messages = (scene.messages ?? []).filter { isDown($0, below: row) }
            ForEach(messages.indices, id: \.self) { message(messages[$0], pointsDown: true) }
        } else {
            let hasColumns = (0...1).contains { !moving(on: .down(row: row, column: $0)).isEmpty }
            HStack(spacing: Size.minTouchTarget) {
                if hasColumns {
                    column(0, below: row)
                    column(1, below: row)
                } else {
                    column(nil, below: row)
                }
            }
            // Kept when nothing is said here, so the parts stay where they are between steps.
            .frame(minHeight: Size.minTouchTarget)
        }
    }

    private func column(_ column: Int?, below row: Int) -> some View {
        let messages = moving(on: .down(row: row, column: column))
        // One edge for all arrows, so messages of different lengths don't look scattered.
        return VStack(alignment: .leading, spacing: Spacing.xxs) {
            ForEach(messages.indices, id: \.self) { index in
                message(messages[index], pointsDown: scene.rows[row].contains(messages[index].from))
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func message(_ message: TeachScene.Message, pointsDown: Bool) -> some View {
        VStack(spacing: Spacing.xxs) {
            if isStacked { routeText(message) }
            HStack(spacing: Spacing.xs) {
                if !isStacked {
                    SceneArrow(direction: pointsDown ? .down : .up)
                        .stroke(
                            message.held == true ? LearnColor.textSecondary : LearnColor.stageMark,
                            style: SceneArrow.style
                        )
                        .frame(width: Spacing.xs)
                        .padding(.vertical, Spacing.xxs)
                }
                SceneMessageChip(message: message)
            }
        }
        .frame(minHeight: Size.minTouchTarget)
        .fixedSize(horizontal: false, vertical: true)
        .transition(.opacity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: spoken(message)))
    }

    private func moving(on route: TeachScene.Route) -> [TeachScene.Message] {
        (scene.messages ?? []).filter { scene.route(of: $0) == route }
    }

    private func isDown(_ message: TeachScene.Message, below row: Int) -> Bool {
        if case .down(row: row, column: _) = scene.route(of: message) { true } else { false }
    }

    // MARK: Words

    private func label(_ id: String) -> String {
        scene.parts.first { $0.id == id }?.label ?? id
    }

    private func routeText(_ message: TeachScene.Message) -> some View {
        Text("\(label(message.from)) to \(label(message.to))", comment: "Who a message in a teach card's picture goes from and to, such as Browser to Server.")
            .font(LearnFont.footnote.weight(.semibold))
            .foregroundStyle(LearnColor.textSecondary)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(minHeight: Size.minTouchTarget)
    }

    private func spoken(_ message: TeachScene.Message) -> String {
        guard let text = message.text else {
            return String(localized: "\(label(message.from)) to \(label(message.to))", comment: "Who a message in a teach card's picture goes from and to, such as Browser to Server.")
        }
        let line = String(
            localized: "\(label(message.from)) to \(label(message.to)): \(text)",
            comment: "VoiceOver: a message in a teach card's picture, with who sends it to whom."
        )
        guard message.held == true else { return line }
        return String(localized: "\(line), waiting", comment: "VoiceOver: a message in a teach card's picture that is not sent yet. The value says who sends what to whom.")
    }
}

/// Names in a scene are short, and only longer ones may break inside a word.
enum SceneWords {
    private static let longestWhole = 12

    static func breakable(_ text: String) -> String {
        SoftBreaks.adding(to: text, inWordsLongerThan: longestWhole)
    }
}

/// What is said, on the one color that means "this moves". A held message is only an outline
/// with a pause sign.
private struct SceneMessageChip: View {
    let message: TeachScene.Message

    var body: some View {
        let isHeld = message.held == true
        let shape = RoundedRectangle(cornerRadius: Radius.small, style: .continuous)
        HStack(spacing: Spacing.xs) {
            if isHeld {
                Image(systemName: "pause.fill")
                    .font(LearnFont.caption)
            }
            Text(verbatim: SceneWords.breakable(message.text ?? ""))
                .font(LearnFont.footnote.weight(.semibold))
                .fontDesign(message.code == true ? .monospaced : .default)
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(isHeld ? LearnColor.textPrimary : LearnColor.stage)
        .padding(.horizontal, Spacing.xs)
        .padding(.vertical, Spacing.xxs)
        .background(isHeld ? Color.clear : LearnColor.stageMark, in: shape)
        .overlay {
            if isHeld {
                shape.strokeBorder(LearnColor.stageMark, style: StrokeStyle(lineWidth: Size.borderWidth, dash: [Spacing.xxs, Spacing.xxs]))
            }
        }
    }
}

/// A straight arrow that fills its frame.
private nonisolated struct SceneArrow: Shape {
    enum Direction { case up, down, left, right }

    static let style = StrokeStyle(lineWidth: OptionCardMetrics.emphasisBorderWidth, lineCap: .round, lineJoin: .round)

    let direction: Direction

    func path(in rect: CGRect) -> Path {
        let start: CGPoint
        let end: CGPoint
        switch direction {
        case .down: (start, end) = (CGPoint(x: rect.midX, y: rect.minY), CGPoint(x: rect.midX, y: rect.maxY))
        case .up: (start, end) = (CGPoint(x: rect.midX, y: rect.maxY), CGPoint(x: rect.midX, y: rect.minY))
        case .right: (start, end) = (CGPoint(x: rect.minX, y: rect.midY), CGPoint(x: rect.maxX, y: rect.midY))
        case .left: (start, end) = (CGPoint(x: rect.maxX, y: rect.midY), CGPoint(x: rect.minX, y: rect.midY))
        }
        let isVertical = direction == .up || direction == .down
        let back: CGFloat = direction == .down || direction == .right ? -Spacing.xxs : Spacing.xxs
        var path = Path()
        path.move(to: start)
        path.addLine(to: end)
        for side in [-Spacing.xxs, Spacing.xxs] {
            path.move(to: end)
            path.addLine(to: isVertical ? CGPoint(x: end.x + side, y: end.y + back) : CGPoint(x: end.x + back, y: end.y + side))
        }
        return path
    }
}

#Preview("Asking for an address") {
    TeachSceneView(scene: TeachPicturePreviewData.lookup).stageCard().padding()
}

#Preview("A message that waits, dark") {
    TeachSceneView(scene: TeachPicturePreviewData.waiting).stageCard().padding()
        .preferredColorScheme(.dark)
}

#Preview("Largest type") {
    ScrollView { TeachSceneView(scene: TeachPicturePreviewData.waiting).stageCard().padding() }
        .dynamicTypeSize(.accessibility5)
}
