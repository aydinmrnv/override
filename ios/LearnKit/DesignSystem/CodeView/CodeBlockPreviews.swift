import SwiftUI

// Preview content only. Real code comes from exercise data.
private enum PreviewCode {
    static let cartTotal = [
        "// Add up every price",
        "function cartTotal(items) {",
        "  let total = 0;",
        "  for (let i = 1; i < items.length; i++) {",
        "    total += items[i].price;",
        "  }",
        "  return total;",
        "}",
    ]

    static let fillBlank = [
        "let total = 0;",
        "for (let i = 0; i {{0}} items.length; i++) {",
        "  total {{1}} items[i].price;",
        "}",
    ]

    static let html = [
        "<!-- A card -->",
        "<div class=\"card\">",
        "  <h1>Hello</h1>",
        "  <button id=\"go\">Go</button>",
        "</div>",
    ]

    static let css = [
        ".card {",
        "  padding: 16px;",
        "  color: #3b4fd8;",
        "  border-radius: 0.5rem;",
        "}",
    ]

    static let longLine = [
        "const message = `Hello, ${user.firstName} ${user.lastName}, welcome back!`;",
        "console.log(message);",
    ]
}

private struct PreviewFrame<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.md) { content }
                .padding(Spacing.screen)
        }
        .background(LearnColor.background)
    }
}

#Preview("Read only") {
    PreviewFrame {
        CodeBlock(PreviewCode.cartTotal, language: .javascript, showsAIBadge: true)
        CodeBlock(PreviewCode.html, language: .html)
        CodeBlock(PreviewCode.css, language: .css)
    }
}

#Preview("Read only, dark") {
    PreviewFrame {
        CodeBlock(PreviewCode.cartTotal, language: .javascript, showsAIBadge: true)
        CodeBlock(PreviewCode.html, language: .html)
        CodeBlock(PreviewCode.css, language: .css)
    }
    .preferredColorScheme(.dark)
}

#Preview("Tappable lines") {
    @Previewable @State var selection: Set<Int> = [3]
    PreviewFrame {
        CodeBlock(PreviewCode.cartTotal, language: .javascript, mode: .tappableLines(selection: $selection, allowsMultiple: false), showsAIBadge: true)
    }
}

#Preview("Tappable lines, multi, dark") {
    @Previewable @State var selection: Set<Int> = [2, 3]
    PreviewFrame {
        CodeBlock(PreviewCode.cartTotal, language: .javascript, mode: .tappableLines(selection: $selection, allowsMultiple: true))
    }
    .preferredColorScheme(.dark)
}

#Preview("Highlight") {
    PreviewFrame {
        CodeBlock(PreviewCode.cartTotal, language: .javascript, mode: .highlight([.bug(3)]))
        CodeBlock(PreviewCode.cartTotal, language: .javascript, mode: .highlight([.fixed(3), .current(4)]))
    }
}

#Preview("Highlight, dark") {
    PreviewFrame {
        CodeBlock(PreviewCode.cartTotal, language: .javascript, mode: .highlight([.bug(3)]))
        CodeBlock(PreviewCode.cartTotal, language: .javascript, mode: .highlight([.fixed(3), .current(4)]))
    }
    .preferredColorScheme(.dark)
}

#Preview("Blanks") {
    @Previewable @State var fills: [Int: String] = [0: "<"]
    PreviewFrame {
        CodeBlock(PreviewCode.fillBlank, language: .javascript, mode: .blanks($fills))
    }
}

#Preview("Blanks, dark") {
    @Previewable @State var fills: [Int: String] = [0: "<", 1: "+="]
    PreviewFrame {
        CodeBlock(PreviewCode.fillBlank, language: .javascript, mode: .blanks($fills))
    }
    .preferredColorScheme(.dark)
}

#Preview("Long line overflow") {
    PreviewFrame {
        CodeBlock(PreviewCode.longLine, language: .javascript)
    }
}

#Preview("XXL Dynamic Type") {
    @Previewable @State var selection: Set<Int> = [3]
    @Previewable @State var fills: [Int: String] = [0: "<"]
    PreviewFrame {
        CodeBlock(PreviewCode.cartTotal, language: .javascript, mode: .tappableLines(selection: $selection, allowsMultiple: false), showsAIBadge: true)
        CodeBlock(PreviewCode.cartTotal, language: .javascript, mode: .highlight([.bug(3)]))
        CodeBlock(PreviewCode.fillBlank, language: .javascript, mode: .blanks($fills))
    }
    .dynamicTypeSize(.xxxLarge)
}

#Preview("Largest Dynamic Type, dark") {
    @Previewable @State var selection: Set<Int> = []
    PreviewFrame {
        CodeBlock(PreviewCode.cartTotal, language: .javascript, mode: .tappableLines(selection: $selection, allowsMultiple: false), showsAIBadge: true)
        CodeBlock(PreviewCode.html, language: .html)
    }
    .dynamicTypeSize(.accessibility5)
    .preferredColorScheme(.dark)
}
