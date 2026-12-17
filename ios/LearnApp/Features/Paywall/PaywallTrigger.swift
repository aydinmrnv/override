/// Where the paywall was opened from (`paywall_view.trigger`, docs/19-screens.md S40).
nonisolated enum PaywallTrigger: String, Sendable, CaseIterable {
    case onboarding, hearts, sparks, boss, settings, archive, profile
    case earlyAccess = "early_access"
}
