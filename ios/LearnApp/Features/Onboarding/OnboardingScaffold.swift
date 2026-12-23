import DesignSystem
import SwiftUI

/// Shared layout of an onboarding step: a thin progress bar (no step numbers) and the header on a
/// colored field, scrolling content below it, and a footer pinned to the bottom so the main button
/// stays reachable at every text size. A step without content fills the page with its field.
///
/// `secondary` is the text button under the main one. At accessibility text sizes it scrolls with
/// the content instead, so the pinned footer never takes half the screen.
struct OnboardingScaffold<Header: View, Content: View, Footer: View, Secondary: View>: View {
    /// Nil hides the progress bar (the plan page in Profile).
    let progress: Double?
    /// The field the header is on.
    var field = OnboardingField.hero
    /// Space between the content's parts.
    var spacing: CGFloat = Spacing.md
    /// Makes the footer look like a result banner, in this color.
    var footerTint: Color?
    /// Scrolled into view when it is set, and again when the footer grows.
    var scrollTarget: OnboardingScrollTarget?
    @ViewBuilder let header: Header
    @ViewBuilder let content: Content
    @ViewBuilder let footer: Footer
    @ViewBuilder let secondary: Secondary

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.onboardingProgressStart) private var progressStart
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Height between the bar and the footer.
    @State private var freeHeight: CGFloat = 0

    /// At accessibility sizes the secondary button is below the header, so the field ends above it.
    private var headerFills: Bool { Content.self == EmptyView.self && !dynamicTypeSize.isAccessibilitySize }

    var body: some View {
        ScrollViewReader { proxy in
            scaffold
                .onChange(of: scrollTarget) { reveal(proxy) }
                // The footer takes space from the bottom, so what was in view may be under it now.
                .onScrollGeometryChange(for: CGFloat.self) { $0.contentInsets.bottom } action: { old, new in
                    if new > old { reveal(proxy) }
                }
        }
    }

    private func reveal(_ proxy: ScrollViewProxy) {
        guard let scrollTarget else { return }
        withAnimation(reduceMotion ? nil : .spring(duration: Motion.quick)) {
            proxy.scrollTo(scrollTarget.id, anchor: scrollTarget.anchor)
        }
    }

    private var scaffold: some View {
        ScrollView {
            VStack(spacing: 0) {
                VStack(alignment: .leading, spacing: spacing) { header }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, Spacing.screen)
                    .padding(.top, Spacing.xs)
                    .padding(.bottom, field == .stage ? Spacing.sm : Spacing.md)
                    .frame(minHeight: headerFills ? freeHeight : nil)
                    .modifier(OnboardingFieldArea(field: field))
                if !headerFills {
                    VStack(alignment: .leading, spacing: spacing) {
                        content
                        if dynamicTypeSize.isAccessibilitySize { secondary }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, Spacing.screen)
                    .padding(.vertical, Spacing.sm)
                }
            }
        }
        .scrollBounceBehavior(.basedOnSize)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { freeHeight = $0 }
        .background(LearnColor.background)
        // Also covers scrolled content behind the clock and the back button's row.
        .fieldNavigationBar(field.color)
        .toolbar {
            if let progress {
                ToolbarItem(placement: .principal) {
                    OnboardingProgressBar(progress: progress, start: progressStart ?? progress)
                }
            }
        }
        // Keeps the row, and so the bar, in one place on steps without a back button.
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: Spacing.xs) {
                footer
                if !dynamicTypeSize.isAccessibilitySize { secondary }
            }
                .padding(.horizontal, Spacing.screen)
                .padding(.vertical, Spacing.sm)
                .resultBannerSurface(tint: footerTint)
        }
    }
}

extension OnboardingScaffold where Secondary == EmptyView {
    init(
        progress: Double?,
        field: OnboardingField = .hero,
        spacing: CGFloat = Spacing.md,
        footerTint: Color? = nil,
        scrollTarget: OnboardingScrollTarget? = nil,
        @ViewBuilder header: () -> Header,
        @ViewBuilder content: () -> Content,
        @ViewBuilder footer: () -> Footer
    ) {
        self.init(
            progress: progress, field: field, spacing: spacing, footerTint: footerTint, scrollTarget: scrollTarget,
            header: header, content: content, footer: footer, secondary: { EmptyView() }
        )
    }
}

/// What the top of an onboarding step stands on: the blue field for a question to the learner, the
/// lesson's dark stage for a puzzle.
enum OnboardingField {
    case hero, stage

    var color: Color {
        switch self {
        case .hero: LearnColor.hero
        case .stage: LearnColor.stage
        }
    }
}

private struct OnboardingFieldArea: ViewModifier {
    let field: OnboardingField

    func body(content: Content) -> some View {
        switch field {
        case .hero: content.heroArea()
        case .stage: content.stageArea()
        }
    }
}

/// The big title of a step, on the blue field, with a symbol above it when the step has one.
struct OnboardingTitle: View {
    let title: Text
    var systemImage: String?

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        if let systemImage, !dynamicTypeSize.isAccessibilitySize {
            Image(systemName: systemImage)
                .resizable()
                .scaledToFit()
                .frame(height: WelcomeMetrics.iconSize)
                .foregroundStyle(LearnColor.textOnHero)
                .padding(.bottom, Spacing.xs)
                .accessibilityHidden(true)
        }
        title
            .font(LearnFont.display)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }
}

/// A part of an onboarding step to scroll to. Without an anchor it scrolls only as far as needed.
struct OnboardingScrollTarget: Equatable {
    let id: String
    var anchor: UnitPoint?
}

/// The thin bar at the top of each onboarding step, on the back button's row. It opens at the
/// last step's value and fills to this step's.
struct OnboardingProgressBar: View {
    let progress: Double
    let start: Double

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown: Double?

    var body: some View {
        ProgressView(value: shown ?? start)
            .tint(LearnColor.textOnHero)
            .frame(width: OnboardingMetrics.progressBarWidth)
            .accessibilityLabel(Text("Setup progress", comment: "VoiceOver label of the onboarding progress bar."))
            .accessibilityValue(Text(progress, format: .percent.precision(.fractionLength(0))))
            .onAppear {
                withAnimation(reduceMotion ? nil : .easeOut(duration: OnboardingMetrics.fillDuration)) {
                    shown = progress
                }
            }
    }
}

enum OnboardingMetrics {
    /// Leaves room for the back button on both sides, so the bar is centered on the smallest iPhone.
    static let progressBarWidth: CGFloat = 220
    static let fillDuration: Double = 0.5
}

extension EnvironmentValues {
    /// Progress of the step before this one, where the bar starts filling from. Nil in previews.
    @Entry var onboardingProgressStart: Double?
}
