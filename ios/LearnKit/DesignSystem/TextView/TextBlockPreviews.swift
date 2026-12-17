import SwiftUI

private enum TextBlockSamples {
    static let answer: [TextBlockSpan] = [
        TextBlockSpan(id: "s1", text: "The report says sales grew 12% in March."),
        TextBlockSpan(id: "s2", text: "Growth came mostly from the new online store."),
        TextBlockSpan(id: "s3", text: "The CEO called it the best quarter in company history."),
    ]
    static let prompt: [TextBlockSpan] = [
        TextBlockSpan(id: "p1", text: "Write a polite reminder to my client about the late invoice."),
        TextBlockSpan(id: "p2", text: "Their card number is 4111 1111 1111 1111."),
        TextBlockSpan(id: "p3", text: "Keep it under 80 words."),
    ]
    static let source = "Sales grew 12% in March, mostly from the new online store. The team expects a slower April."
}

private struct TextBlockPreviewGallery: View {
    @State private var single: Set<String> = ["p2"]
    @State private var multiple: Set<String> = ["s1", "s3"]

    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.sm) {
                TextBlock(TextBlockSamples.source, style: .source)
                TextBlock(TextBlockSamples.answer, style: .aiAnswer)
                TextBlock(TextBlockSamples.prompt, style: .prompt, mode: .tappableSpans(selection: $single, allowsMultiple: false))
                TextBlock(TextBlockSamples.answer, style: .aiAnswer, mode: .tappableSpans(selection: $multiple, allowsMultiple: true))
                TextBlock(
                    TextBlockSamples.answer,
                    style: .aiAnswer,
                    mode: .highlight([.correct("s1"), .problem("s3"), .emphasis("s2")])
                )
            }
            .padding(Spacing.screen)
        }
        .background(LearnColor.background)
    }
}

#Preview("Light") { TextBlockPreviewGallery() }

#Preview("Dark") { TextBlockPreviewGallery().preferredColorScheme(.dark) }

#Preview("Largest Dynamic Type") { TextBlockPreviewGallery().dynamicTypeSize(.accessibility5) }
