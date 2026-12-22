import DesignSystem
import Models
import SwiftUI

/// The link to the page something is based on. The same on teach cards, result banners, charts,
/// and the daily puzzle's result.
struct SourceLink: View {
    private let title: Text
    private let url: URL

    /// "Based on MDN: Strings"
    init(_ source: BasedOn) {
        self.init(Text("Based on \(source.label)", comment: "Link to the source a teach card or exercise is grounded in."), url: source.url)
    }

    /// For other wording, such as "Source: ..." under a chart.
    init(_ title: Text, url: URL) {
        self.title = title
        self.url = url
    }

    var body: some View {
        Link(destination: url) {
            // The arrow is part of the text, so it follows the last word when the text wraps.
            Text("\(title)\u{00A0}\(Image(systemName: "arrow.up.right"))", comment: "A link's text, then an arrow.")
                .font(LearnFont.footnote)
                .foregroundStyle(LearnColor.accent)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(minWidth: Size.minTouchTarget, minHeight: Size.minTouchTarget, alignment: .leading)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(title)
        .accessibilityHint(Text("Opens in your browser"))
    }
}

private struct SourceLinkPreview: View {
    var body: some View {
        if let url = URL(string: "https://code.claude.com/docs/en/best-practices") {
            SourceLink(BasedOn(label: "Claude Code Docs: Best practices", url: url))
                .padding(Spacing.screen)
                .background(LearnColor.background)
        }
    }
}

#Preview("Light") { SourceLinkPreview() }

#Preview("Dark") { SourceLinkPreview().preferredColorScheme(.dark) }

#Preview("Largest Dynamic Type") { SourceLinkPreview().dynamicTypeSize(.accessibility5) }
