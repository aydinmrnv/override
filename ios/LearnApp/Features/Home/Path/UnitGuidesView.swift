import DesignSystem
import Models
import SwiftUI

/// The published guides a unit is built on (docs/19-screens.md, S8 item 5). Each row opens
/// the original page in the browser.
struct UnitGuidesView: View {
    let title: String
    let guides: [BasedOn]

    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(guides, id: \.url) { guide in
                        Link(destination: guide.url) {
                            row(guide)
                        }
                        .accessibilityHint(Text("Opens in your browser"))
                    }
                } header: {
                    Text(verbatim: title)
                } footer: {
                    Text("This unit is built on these guides. Read them any time to go deeper.")
                }
                .listRowBackground(LearnColor.surface)
            }
            .scrollContentBackground(.hidden)
            .navigationTitle(Text("Guides"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    CloseButton { dismiss() }
                }
            }
        }
        // Medium height shows only part of one guide at the largest sizes.
        .presentationDetents(dynamicTypeSize.isAccessibilitySize ? [.large] : [.medium, .large])
        .presentationDragIndicator(.visible)
        // Solid, so the path never shows through.
        .presentationBackground(LearnColor.background)
    }

    private func row(_ guide: BasedOn) -> some View {
        HStack(spacing: Spacing.sm) {
            Text(verbatim: guide.label)
                .font(LearnFont.body)
                .foregroundStyle(LearnColor.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "arrow.up.right")
                .font(LearnFont.footnote)
                .foregroundStyle(LearnColor.accent)
                .accessibilityHidden(true)
        }
        .frame(minHeight: Size.minTouchTarget)
    }
}

private let previewGuides: [BasedOn] = [
    ("Claude Code Docs: Best practices", "https://code.claude.com/docs/en/best-practices"),
    ("Claude Code Docs: How Claude remembers your project", "https://code.claude.com/docs/en/memory"),
].compactMap { label, link in URL(string: link).map { BasedOn(label: label, url: $0) } }

#Preview("Light") {
    UnitGuidesView(title: "CLAUDE.md and memory files", guides: previewGuides)
}

#Preview("Dark") {
    UnitGuidesView(title: "CLAUDE.md and memory files", guides: previewGuides)
        .preferredColorScheme(.dark)
}

#Preview("Largest Dynamic Type") {
    UnitGuidesView(title: "CLAUDE.md and memory files", guides: previewGuides)
        .dynamicTypeSize(.accessibility5)
}
