import Brand
import DesignSystem
import Models
import SwiftUI

/// Streak milestone (docs/19-screens.md, S46): 7, 30, and 100 days, after lesson complete,
/// inside the lesson cover. The Sparks are paid by the server when progress syncs
/// (`sync_progress`, once per milestone), so this screen only shows them.
struct StreakMilestoneView: View {
    let growth: Streak.Growth
    let onContinue: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var celebrate = false
    /// The flame and the number, the largest things on screen. They grow with Dynamic Type.
    @ScaledMetric(relativeTo: .largeTitle) private var heroSize: CGFloat = 96

    private var days: Int { growth.milestone ?? growth.to }
    private var sparksAmount: Int { StreakBonus.amount(forDays: days) }

    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.lg) {
                hero
                title
                    .font(LearnFont.title)
                    .foregroundStyle(LearnColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                rewards
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, Spacing.screen)
            .padding(.vertical, Spacing.lg)
        }
        // Centered when it fits, scrolled from the top when it does not.
        .defaultScrollAnchor(.center, for: .alignment)
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: Spacing.xs) {
                share
                SecondaryButton("Continue", action: onContinue)
            }
            .padding(.horizontal, Spacing.screen)
            .padding(.vertical, Spacing.xs)
            .background(LearnColor.background)
        }
        .background(LearnColor.background)
        .haptic(.success, trigger: celebrate)
        .onAppear {
            guard !celebrate else { return }
            celebrate = true
            AccessibilityNotification.Announcement(announcement).post()
        }
    }

    private var hero: some View {
        VStack(spacing: 0) {
            Image(systemName: "flame.fill")
                .font(.system(size: heroSize))
                .foregroundStyle(LearnColor.celebration)
                .symbolEffect(.bounce, value: celebrate && !reduceMotion)
                .background { CelebrationBurst(isActive: celebrate) }
            Text(days, format: .number)
                .font(.system(size: heroSize, weight: .bold))
                .foregroundStyle(LearnColor.textPrimary)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            Text("day streak")
                .font(LearnFont.headline)
                .foregroundStyle(LearnColor.textSecondary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(days) day streak"))
    }

    /// The Sparks and the freeze as tiles, side by side, or stacked at accessibility sizes.
    @ViewBuilder private var rewards: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: Spacing.xs))
            : AnyLayout(HStackLayout(alignment: .top, spacing: Spacing.xs))
        layout {
            if sparksAmount > 0 {
                let currency = Brand.currencyName(for: sparksAmount)
                StatTile(
                    systemImage: "bolt.fill",
                    tint: LearnColor.accent,
                    label: Text(verbatim: currency),
                    accessibilityLabel: Text("+\(sparksAmount) \(currency)")
                ) {
                    Text(verbatim: "+\(sparksAmount)")
                } detail: {
                    EmptyView()
                }
            }
            if growth.earnedFreeze {
                StatTile(
                    systemImage: "snowflake",
                    tint: LearnColor.accent,
                    label: Text("Streak freeze"),
                    accessibilityLabel: Text("+1 streak freeze")
                ) {
                    Text(verbatim: "+1")
                } detail: {
                    EmptyView()
                }
            }
        }
    }

    private var title: Text {
        switch days {
        case 7: Text("A full week.")
        case 30: Text("30 days. That's a habit.")
        case 100: Text("100 days. Seriously impressive.")
        default: Text("\(days) day streak")
        }
    }

    private var announcement: String {
        let streak = String(localized: "\(days) day streak.")
        guard sparksAmount > 0 else { return streak }
        return streak + " " + String(localized: "Plus \(sparksAmount) \(Brand.currencyName(for: sparksAmount)).")
    }

    @ViewBuilder private var share: some View {
        let text = StreakShare.text(days: days, url: DailyCatchShare.url)
        if let image = StreakShareCard(days: days).image() {
            ShareLink(item: image, message: Text(verbatim: text), preview: SharePreview(Text(verbatim: text), image: image)) {
                Label("Share", systemImage: "square.and.arrow.up").frame(maxWidth: .infinity)
            }
            .buttonStyle(PrimaryButtonStyle())
        } else {
            ShareLink(item: text) {
                Label("Share", systemImage: "square.and.arrow.up").frame(maxWidth: .infinity)
            }
            .buttonStyle(PrimaryButtonStyle())
        }
    }
}

enum StreakShare {
    /// "30 days in a row getting better at AI with Override. {url}" (S48).
    static func text(days: Int, url: URL?) -> String {
        let line = "\(days) days in a row getting better at AI with \(Brand.appName)."
        return url.map { "\(line) \($0.absoluteString)" } ?? line
    }
}

/// The streak share card (S48): always dark, no name, no content.
struct StreakShareCard: View {
    let days: Int

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text(verbatim: Brand.appName)
                .font(LearnFont.headline)
                .foregroundStyle(LearnColor.accent)
            Spacer(minLength: 0)
            Image(systemName: "flame.fill")
                .font(.system(size: 96))
                .foregroundStyle(LearnColor.celebration)
            Text(verbatim: "\(days) day streak")
                .font(LearnFont.largeTitle)
                .foregroundStyle(LearnColor.textPrimary)
            Text(verbatim: "Learning to build software with AI.")
                .font(LearnFont.body)
                .foregroundStyle(LearnColor.textSecondary)
            Spacer(minLength: 0)
            if let url = DailyCatchShare.url {
                Text(verbatim: url.host() ?? url.absoluteString)
                    .font(LearnFont.footnote)
                    .foregroundStyle(LearnColor.textSecondary)
            }
        }
        .padding(Spacing.lg)
        .frame(width: DailyBugShareCard.size.width, height: DailyBugShareCard.size.height, alignment: .topLeading)
        .background(LearnColor.background)
        .environment(\.colorScheme, .dark)
    }

    @MainActor
    func image() -> Image? {
        let renderer = ImageRenderer(content: self)
        renderer.scale = 3
        return renderer.uiImage.map { Image(uiImage: $0) }
    }
}

#Preview("7 days") {
    StreakMilestoneView(growth: .preview(to: 7, earnedFreeze: true)) {}
}

#Preview("100 days, dark, largest type") {
    StreakMilestoneView(growth: .preview(to: 100, earnedFreeze: false)) {}
        .preferredColorScheme(.dark)
        .dynamicTypeSize(.accessibility5)
}

#Preview("Share card") { StreakShareCard(days: 30) }

extension Streak.Growth {
    /// A milestone growth for previews, made through the real rules.
    static func preview(to days: Int, earnedFreeze: Bool) -> Streak.Growth {
        var streak = Streak(current: days - 1, longest: days - 1, lastActiveDay: LocalDay(year: 2026, month: 12, day: 17))
        return streak.recordGoalMet(on: LocalDay(year: 2026, month: 12, day: 18), isPaid: !earnedFreeze)
            ?? streak.recordGoalMet(on: LocalDay(year: 2026, month: 12, day: 19), isPaid: !earnedFreeze)!
    }
}
