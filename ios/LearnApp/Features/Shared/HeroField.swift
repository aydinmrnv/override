import DesignSystem
import SwiftUI

extension View {
    /// The blue field that leads a main screen (docs/11-design.md, The look). It reaches above the
    /// screen, so pulling the page down shows no gap.
    func heroArea() -> some View {
        foregroundStyle(LearnColor.textOnHero)
            .background { LearnColor.hero.padding(.top, -Size.heroOverscroll) }
    }

    /// Continues a colored field up to the top edge, with a light title and status bar on it.
    func fieldNavigationBar(_ color: Color) -> some View {
        modifier(FieldNavigationBar(color: color))
    }
}

private struct FieldNavigationBar: ViewModifier {
    let color: Color

    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        content
            .toolbarBackground(barColor, for: .navigationBar)
            // The bar follows its color scheme only while its background is visible.
            .toolbarBackgroundVisibility(.visible, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
    }

    /// The color for the screen's own color scheme. The bar is always dark, so it would pick the
    /// dark value in light mode too.
    private var barColor: Color {
        var environment = EnvironmentValues()
        environment.colorScheme = colorScheme
        return Color(color.resolve(in: environment))
    }
}

/// Buttons on the blue field: white for the one thing to do, an outline for a second one.
struct HeroButtonStyle: ButtonStyle {
    var isFilled = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: Radius.large, style: .continuous)
        configuration.label
            .font(LearnFont.headline)
            .foregroundStyle(isFilled ? LearnColor.hero : LearnColor.textOnHero)
            .padding(Spacing.card)
            .background(isFilled ? LearnColor.textOnHero : .clear, in: shape)
            .overlay { if !isFilled { shape.strokeBorder(LearnColor.textOnHero, lineWidth: Size.borderWidth) } }
            .contentShape(shape)
            .opacity(isEnabled ? (configuration.isPressed ? Opacity.pressed : 1) : Opacity.disabled)
            .scaleEffect(configuration.isPressed && !reduceMotion ? Motion.pressedScale : 1)
            .animation(reduceMotion ? nil : .spring(duration: Motion.quick), value: configuration.isPressed)
    }
}

/// What the main button on the blue field says: a title, an optional line under it, and a symbol.
struct HeroButtonLabel: View {
    let title: Text
    var detail: Text?
    var systemImage = "play.fill"

    var body: some View {
        HStack(spacing: Spacing.sm) {
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                title
                    .font(LearnFont.headline)
                detail?
                    .font(LearnFont.callout)
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: systemImage)
                .font(LearnFont.title)
                .accessibilityHidden(true)
        }
    }
}

private struct HeroFieldPreview: View {
    var body: some View {
        VStack(spacing: Spacing.sm) {
            Button {} label: { HeroButtonLabel(title: Text(verbatim: "Start"), detail: Text(verbatim: "Against the clock")) }
                .buttonStyle(HeroButtonStyle())
            Button {} label: { Text(verbatim: "See the answer").frame(maxWidth: .infinity) }
                .buttonStyle(HeroButtonStyle(isFilled: false))
        }
        .padding(Spacing.screen)
        .heroArea()
        .frame(maxHeight: .infinity, alignment: .top)
        .background(LearnColor.background)
    }
}

#Preview("Light") { HeroFieldPreview() }

#Preview("Dark") { HeroFieldPreview().preferredColorScheme(.dark) }

#Preview("Largest Dynamic Type") { HeroFieldPreview().dynamicTypeSize(.accessibility5) }
