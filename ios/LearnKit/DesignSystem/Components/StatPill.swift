import SwiftUI

/// A compact stat: streak, Sparks, or hearts (docs/11-design.md). On the blue header of Learn
/// (`.statPillOnHero()`) it is white and has no capsule.
///
/// The caller supplies the spoken label so the words (including brand words like
/// the currency name) stay in the app's String Catalog.
public struct StatPill: View {
    public enum Kind: Sendable, CaseIterable {
        case streak, sparks, hearts

        var systemImage: String {
            switch self {
            case .streak: "flame.fill"
            case .sparks: "bolt.fill"
            case .hearts: "heart.fill"
            }
        }

        var tint: Color {
            switch self {
            case .streak: LearnColor.celebration
            case .sparks: LearnColor.accent
            case .hearts: LearnColor.error
            }
        }
    }

    private let kind: Kind
    /// Nil shows an infinity glyph (unlimited hearts for paid learners).
    private let value: Int?
    private let accessibilityLabel: Text

    /// Goes up by one each time a heart is lost, which bounces the heart once.
    @State private var losses = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isOnHero) private var isOnHero

    public init(_ kind: Kind, value: Int, accessibilityLabel: Text) {
        self.kind = kind
        self.value = value
        self.accessibilityLabel = accessibilityLabel
    }

    /// A pill with no limit, shown as an infinity glyph.
    public init(unlimited kind: Kind, accessibilityLabel: Text) {
        self.kind = kind
        self.value = nil
        self.accessibilityLabel = accessibilityLabel
    }

    public var body: some View {
        HStack(spacing: Spacing.xxs) {
            Image(systemName: kind.systemImage)
                .foregroundStyle(symbolColor)
                .symbolEffect(.bounce, value: losses)
            if let value {
                Text(value, format: .number)
                    .foregroundStyle(textColor)
                    .monospacedDigit()
                    .contentTransition(reduceMotion ? .identity : .numericText(value: Double(value)))
            } else {
                Image(systemName: "infinity")
                    .foregroundStyle(textColor)
            }
        }
        .font(LearnFont.headline)
        .padding(.horizontal, isOnHero ? 0 : Spacing.sm)
        .frame(minWidth: Size.minTouchTarget, minHeight: Size.minTouchTarget, alignment: isOnHero ? .leading : .center)
        .background {
            if !isOnHero {
                Capsule().fill(LearnColor.surface)
                    .strokeBorder(LearnColor.border, lineWidth: Size.borderWidth)
            }
        }
        .animation(reduceMotion ? nil : .spring(duration: Motion.quick), value: value)
        .onChange(of: value) { old, new in
            guard kind == .hearts, !reduceMotion, let old, let new, new < old else { return }
            losses += 1
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel)
    }

    private var textColor: Color { isOnHero ? LearnColor.textOnHero : LearnColor.textPrimary }

    private var symbolColor: Color {
        guard isOnHero else { return kind.tint }
        return kind == .streak ? LearnColor.heroMark : LearnColor.textOnHero
    }
}

private extension EnvironmentValues {
    @Entry var isOnHero = false
}

public extension View {
    /// Draws the stats inside for `LearnColor.hero` instead of a page.
    func statPillOnHero() -> some View { environment(\.isOnHero, true) }
}

private struct StatPillPreviewRow: View {
    var body: some View {
        HStack(spacing: Spacing.xs) {
            StatPill(.streak, value: 12, accessibilityLabel: Text(verbatim: "12 day streak"))
            StatPill(.sparks, value: 30, accessibilityLabel: Text(verbatim: "30 sparks"))
            StatPill(.hearts, value: 5, accessibilityLabel: Text(verbatim: "5 hearts"))
            StatPill(unlimited: .hearts, accessibilityLabel: Text(verbatim: "Unlimited hearts"))
        }
        .padding(Spacing.screen)
        .background(LearnColor.background)
    }
}

#Preview("Light") { StatPillPreviewRow() }

#Preview("Dark") { StatPillPreviewRow().preferredColorScheme(.dark) }

#Preview("Largest Dynamic Type") {
    StatPill(.streak, value: 365, accessibilityLabel: Text(verbatim: "365 day streak"))
        .padding(Spacing.screen)
        .background(LearnColor.background)
        .dynamicTypeSize(.accessibility5)
}
