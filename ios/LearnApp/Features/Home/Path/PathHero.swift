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
        .foregroundStyle(LearnColor.textOnHero)
        .padding(.horizontal, Spacing.screen)
        .padding(.top, Spacing.xs)
        .padding(.bottom, Spacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            // Reaches above the screen, so pulling the path down shows no gap under the stats.
            LearnColor.hero.padding(.top, -Size.heroOverscroll)
        }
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
            HStack(spacing: Spacing.sm) {
                VStack(alignment: .leading, spacing: Spacing.xxs) {
                    startTitle(node)
                        .font(LearnFont.headline)
                    startDetail(node)
                        .font(LearnFont.callout)
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "play.fill")
                    .font(LearnFont.title)
                    .accessibilityHidden(true)
            }
            .foregroundStyle(LearnColor.hero)
            .padding(Spacing.card)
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

/// The white button on the blue header.
private struct HeroButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(LearnColor.textOnHero, in: RoundedRectangle(cornerRadius: Radius.large, style: .continuous))
            .opacity(configuration.isPressed ? Opacity.pressed : 1)
            .scaleEffect(configuration.isPressed && !reduceMotion ? Motion.pressedScale : 1)
            .animation(reduceMotion ? nil : .spring(duration: Motion.quick), value: configuration.isPressed)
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
