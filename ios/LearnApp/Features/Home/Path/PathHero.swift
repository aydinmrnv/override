import DesignSystem
import SwiftUI

/// The top of Learn (docs/19-screens.md, S8): the learner's unit with its progress ring, and one
/// button that starts the next lesson. When everything is done it says so instead.
struct PathHero: View {
    /// The unit with the current node, or nil when every unit is done.
    let unit: PathModel.UnitSection?
    let current: PathModel.Node?
    let onStart: (PathModel.Node) -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var showsGuides = false
    @State private var rowWidth = CGFloat.infinity
    @State private var longestWordWidth: CGFloat = 0

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            if let unit {
                HStack(alignment: .center, spacing: Spacing.sm) {
                    unitTitle(unit)
                    if showsRing {
                        ProgressRing(done: unit.completed, total: unit.total,
                                     color: LearnColor.textOnHero, dotColor: LearnColor.heroMark)
                    }
                }
                .onGeometryChange(for: CGFloat.self, of: \.size.width) { rowWidth = $0 }
                .background { longestWord(of: unit.title) }
            } else {
                allDone
            }
            if let current { startButton(current) }
        }
        .padding(.horizontal, Spacing.screen)
        .padding(.top, Spacing.xs)
        .padding(.bottom, Spacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .heroArea()
        .sheet(isPresented: $showsGuides) {
            if let unit { UnitGuidesView(title: unit.title, guides: unit.guides) }
        }
    }

    private func unitTitle(_ unit: PathModel.UnitSection) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text("Unit \(unit.number)")
                    .font(LearnFont.callout.weight(.semibold))
                Text(verbatim: unit.title)
                    .font(LearnFont.display)
                    .fixedSize(horizontal: false, vertical: true)
                if unit.earlyAccess == .open {
                    Text("Early access")
                        .font(LearnFont.callout)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(unit.spokenTitle)
            .accessibilityAddTraits(.isHeader)
            if !unit.guides.isEmpty { guidesButton(unit) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Not when the title's longest word would break beside it.
    private var showsRing: Bool {
        !dynamicTypeSize.isAccessibilitySize && longestWordWidth + Spacing.sm + Size.unitRing <= rowWidth
    }

    /// Never seen: only its width counts.
    private func longestWord(of title: String) -> some View {
        Text(verbatim: title.split(separator: " ").map(String.init).max { $0.count < $1.count } ?? "")
            .font(LearnFont.display)
            .fixedSize()
            .onGeometryChange(for: CGFloat.self, of: \.size.width) { longestWordWidth = $0 }
            .hidden()
    }

    private func guidesButton(_ unit: PathModel.UnitSection) -> some View {
        Button {
            showsGuides = true
        } label: {
            Label("Guides", systemImage: "book")
                .font(LearnFont.callout)
                .frame(minHeight: Size.minTouchTarget)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Guides for unit \(unit.number)"))
    }

    private func startButton(_ node: PathModel.Node) -> some View {
        Button {
            onStart(node)
        } label: {
            HeroButtonLabel(title: startTitle(node), detail: startDetail(node))
        }
        .buttonStyle(HeroButtonStyle())
    }

    private func startTitle(_ node: PathModel.Node) -> Text {
        switch node.kind {
        case .lesson(let number): Text("Start lesson \(number)")
        // A boss level is never next.
        case .checkpoint, .boss: Text("Start the checkpoint")
        }
    }

    private func startDetail(_ node: PathModel.Node) -> Text {
        guard case .lesson = node.kind else { return Text("\(node.questionCount) questions") }
        return Text(verbatim: node.title)
    }

    private var allDone: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text("All done")
                .font(LearnFont.display)
                .accessibilityAddTraits(.isHeader)
            Text("You've finished every unit. New ones land soon.")
                .font(LearnFont.body)
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

private struct PathHeroPreview: View {
    var body: some View {
        let next = PathModel.Node(id: "l2", kind: .lesson(number: 2), title: "Look before you edit", state: .current,
                                  lessonsInUnit: 5, estimatedMinutes: 5)
        ScrollView {
            VStack(spacing: Spacing.md) {
                PathHero(unit: .init(id: "u", number: 1, title: "Drive a coding agent", completed: 1, total: 5, nodes: [next]),
                         current: next, onStart: { _ in })
                PathHero(unit: nil, current: nil, onStart: { _ in })
            }
        }
        .background(LearnColor.background)
    }
}

#Preview("Light") { PathHeroPreview() }

#Preview("Dark") { PathHeroPreview().preferredColorScheme(.dark) }

#Preview("Largest Dynamic Type") { PathHeroPreview().dynamicTypeSize(.accessibility5) }
