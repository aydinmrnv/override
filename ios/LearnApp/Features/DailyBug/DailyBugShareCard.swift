import Brand
import DesignSystem
import Models
import SwiftUI

/// What a Daily Catch share says (docs/19-screens.md, S47). Never the puzzle, the answer, or the
/// learner's name.
enum DailyCatchShare {
    /// "Override Daily Catch #42: caught in 14s. Top 12%. Can you beat it? {url}"
    static func text(number: Int, timeMs: Int, topPercent: Int?, url: URL?) -> String {
        var parts = ["\(Brand.appName) \(Brand.dailyPuzzleName) #\(number): caught in \(DailyCatchFormat.time(ms: timeMs))."]
        if let topPercent { parts.append("Top \(topPercent)%.") }
        parts.append("Can you beat it?")
        if let url { parts.append(url.absoluteString) }
        return parts.joined(separator: " ")
    }

    /// Where shares point: the website when it is set (the App Store link once the app is live).
    static var url: URL? { AppConfig.load()?.websiteURL }
}

/// Shares a caught Daily Catch: the card image plus the text, or the text alone if the image
/// cannot be drawn. Used by the result screen and the today card.
struct DailyCatchShareButton<Style: ButtonStyle>: View {
    let number: Int
    let timeMs: Int
    let topPercent: Int?
    let style: Style

    var body: some View {
        let text = DailyCatchShare.text(number: number, timeMs: timeMs, topPercent: topPercent, url: DailyCatchShare.url)
        Group {
            if let image = DailyBugShareCard(number: number, timeMs: timeMs, topPercent: topPercent).image() {
                ShareLink(item: image, message: Text(verbatim: text), preview: SharePreview(Text(verbatim: text), image: image)) { label }
            } else {
                ShareLink(item: text) { label }
            }
        }
        .buttonStyle(style)
    }

    private var label: some View {
        Label("Share", systemImage: "square.and.arrow.up")
            .frame(maxWidth: .infinity)
    }
}

/// The shareable Daily Catch card (S47), rendered to an image for the share sheet. Always dark,
/// for contrast in feeds. The blurred lines are a fixed silhouette, never real content.
struct DailyBugShareCard: View {
    let number: Int
    let timeMs: Int
    let topPercent: Int?

    /// The image size in points; rendered at scale 3 for 1080 x 1350 pixels.
    static let size = CGSize(width: 360, height: 450)

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text(verbatim: Brand.appName)
                .font(LearnFont.headline)
                .foregroundStyle(LearnColor.accent)
            Text(verbatim: "\(Brand.dailyPuzzleName) #\(number)")
                .font(LearnFont.title)
                .foregroundStyle(LearnColor.textPrimary)
            silhouette
            Text(verbatim: "Caught in \(DailyCatchFormat.time(ms: timeMs))")
                .font(LearnFont.largeTitle)
                .foregroundStyle(LearnColor.textPrimary)
            if let topPercent {
                Text(verbatim: "Top \(topPercent)%")
                    .font(LearnFont.title)
                    .foregroundStyle(LearnColor.celebration)
            }
            Spacer(minLength: 0)
            if let url = DailyCatchShare.url {
                Text(verbatim: url.host() ?? url.absoluteString)
                    .font(LearnFont.footnote)
                    .foregroundStyle(LearnColor.textSecondary)
            }
        }
        .padding(Spacing.lg)
        .frame(width: Self.size.width, height: Self.size.height, alignment: .topLeading)
        .background(LearnColor.background)
        .environment(\.colorScheme, .dark)
    }

    private var silhouette: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            ForEach([0.9, 0.75, 0.95, 0.6, 0.8], id: \.self) { width in
                Capsule()
                    .fill(LearnColor.textTertiary)
                    .frame(width: (Self.size.width - 2 * Spacing.lg) * width, height: Spacing.xs)
            }
        }
        .blur(radius: 2)
        .accessibilityHidden(true)
    }

    /// The card as an image for `ShareLink`, or `nil` when rendering fails.
    @MainActor
    func image() -> Image? {
        let renderer = ImageRenderer(content: self)
        renderer.scale = 3
        return renderer.uiImage.map { Image(uiImage: $0) }
    }
}

#Preview("Card") {
    DailyBugShareCard(number: 42, timeMs: 14_000, topPercent: 12)
}

#Preview("No percentile") {
    DailyBugShareCard(number: 7, timeMs: 65_000, topPercent: nil)
}
