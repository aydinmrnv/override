import DesignSystem
import SwiftUI

/// About in Settings (docs/19-screens.md, S39): Privacy policy, Terms, Support, and the version.
/// App Review needs a privacy policy that can be reached inside the app.
///
/// Privacy policy and Support need `WEBSITE_BASE_URL`, and are hidden until it is set. Terms
/// falls back to Apple's standard EULA, like the paywall.
struct AboutSection: View {
    var config: AppConfig? = .load()
    var version: String? = AppConfig.versionText()

    var body: some View {
        Section {
            if let privacyURL = config?.privacyURL {
                link(Text("Privacy policy", comment: "Profile, About: opens the website."), to: privacyURL)
            }
            link(Text("Terms", comment: "Profile, About: opens the terms of use."), to: AppConfig.paywallTermsURL(for: config))
            if let supportURL = config?.supportURL {
                link(Text("Support", comment: "Profile, About: opens the support page."), to: supportURL)
            }
            if let version {
                LabeledContent {
                    Text(verbatim: version)
                        .foregroundStyle(LearnColor.textSecondary)
                } label: {
                    Text("Version", comment: "Profile, About: label for the app version and build.")
                        .foregroundStyle(LearnColor.textPrimary)
                }
                .frame(minHeight: Size.minTouchTarget)
            }
        } header: {
            Text("About", comment: "Profile section header.")
        }
        .listRowBackground(LearnColor.surface)
    }

    private func link(_ title: Text, to url: URL) -> some View {
        Link(destination: url) {
            HStack {
                title
                Spacer(minLength: Spacing.xs)
                Image(systemName: "arrow.up.right")
                    .font(LearnFont.footnote)
                    .foregroundStyle(LearnColor.textSecondary)
                    .accessibilityHidden(true)
            }
            .frame(minHeight: Size.minTouchTarget)
        }
    }
}

private let previewConfig = AppConfig(infoDictionary: [
    AppConfig.Key.apiBaseURL: "https://api.example.invalid",
    AppConfig.Key.websiteURL: "https://example.invalid/",
])

#Preview("Light") { List { AboutSection(config: previewConfig, version: "1.0 (1)") } }

#Preview("Dark, no website") {
    List { AboutSection(config: nil, version: "1.0 (1)") }.preferredColorScheme(.dark)
}

#Preview("Largest Dynamic Type") {
    List { AboutSection(config: previewConfig, version: "1.0 (1)") }.dynamicTypeSize(.accessibility5)
}
