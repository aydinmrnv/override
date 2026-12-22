import DesignSystem
import Models
import SwiftUI

/// "Earlier units" above the units the learner has passed (docs/19-screens.md, S8).
struct PathEarlierHeader: View {
    var body: some View {
        Text("Earlier units")
            .font(LearnFont.title)
            .foregroundStyle(LearnColor.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, Spacing.xl)
            .accessibilityAddTraits(.isHeader)
    }
}

/// "More to learn" between the plan and the units outside it (docs/19-screens.md, S8).
struct PathMoreHeader: View {
    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            Text("More to learn")
                .font(LearnFont.title)
                .foregroundStyle(LearnColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Text("Not in your plan. Open any unit whenever you like.")
                .font(LearnFont.callout)
                .foregroundStyle(LearnColor.textSecondary)
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, Spacing.xl)
    }
}

/// The name of a group of units under "More to learn".
struct PathTopicHeader: View {
    let topic: PlanTopic?

    var body: some View {
        (topic?.name ?? Text("Other units"))
            .font(LearnFont.headline)
            .foregroundStyle(LearnColor.textSecondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, Spacing.md)
            .accessibilityAddTraits(.isHeader)
    }
}

extension PlanTopic {
    /// The topic in plain words.
    var name: Text {
        switch self {
        case .web: Text("How the web works")
        case .agents: Text("Building with coding agents")
        case .systemDesign: Text("System design")
        case .data: Text("Data and databases")
        case .computerScience: Text("How software works")
        case .git: Text("Git and shipping")
        case .operations: Text("Running software")
        case .security: Text("Security")
        case .aiFeatures: Text("AI features")
        }
    }
}

/// The rows on their own, for previews and the accessibility audit (`-UITestScreen path-more`).
struct PathMorePreview: View {
    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                PathEarlierHeader()
                PathMoreHeader()
                PathTopicHeader(topic: .systemDesign)
                PathUnitHeader(unit: .init(id: "s09", number: 9, title: "Caching", completed: 1, total: 5, nodes: []), isExpanded: false)
                PathTopicHeader(topic: .data)
                PathUnitHeader(unit: .init(id: "s10", number: 10, title: "Indexes", completed: 0, total: 5, nodes: []), isExpanded: true)
            }
            .padding(Spacing.screen)
        }
        .background(LearnColor.background)
        .environment(PathActions(popoverNodeId: .constant(nil), onSelect: { _ in }, onOpen: { _ in }))
    }
}

#Preview("Light") { PathMorePreview() }

#Preview("Dark") { PathMorePreview().preferredColorScheme(.dark) }

#Preview("Largest Dynamic Type") { PathMorePreview().dynamicTypeSize(.accessibility5) }
