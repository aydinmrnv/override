import DesignSystem
import Network
import Observation
import SwiftUI

/// Whether the device can reach the internet, for offline notes (issue #54). Lessons never
/// need a connection (packs are bundled); sign in, purchases, Sparks, and live AI do.
@Observable
final class NetworkMonitor {
    private(set) var isOnline: Bool

    @ObservationIgnored private let monitor: NWPathMonitor?

    /// A monitor that follows the system's network path.
    static func live() -> NetworkMonitor {
        NetworkMonitor(monitor: NWPathMonitor())
    }

    /// A fixed state, for previews and tests.
    init(isOnline: Bool) {
        self.isOnline = isOnline
        self.monitor = nil
    }

    private init(monitor: NWPathMonitor) {
        self.isOnline = true
        self.monitor = monitor
        monitor.pathUpdateHandler = { [weak self] path in
            let online = path.status == .satisfied
            Task { @MainActor in self?.isOnline = online }
        }
        monitor.start(queue: DispatchQueue(label: "network-monitor"))
    }
}

/// A calm one-line note at the top of a screen while offline. Says what still works.
struct OfflineBanner: View {
    let message: Text

    @Environment(NetworkMonitor.self) private var network: NetworkMonitor?

    var body: some View {
        if network?.isOnline == false {
            HStack(alignment: .firstTextBaseline, spacing: Spacing.xs) {
                Image(systemName: "wifi.slash")
                    .foregroundStyle(LearnColor.textSecondary)
                    .accessibilityHidden(true)
                message
                    .font(LearnFont.footnote)
                    .foregroundStyle(LearnColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .learnCard(padding: Spacing.sm)
            .accessibilityElement(children: .combine)
            .accessibilityLabel(Text("Offline. \(message)"))
        }
    }
}

extension View {
    /// Speaks `message` once when the device goes offline while this screen is showing (S51),
    /// for VoiceOver users who are already past the banner.
    func announcesOffline(_ message: LocalizedStringResource) -> some View {
        modifier(OfflineAnnouncement(message: message))
    }
}

private struct OfflineAnnouncement: ViewModifier {
    let message: LocalizedStringResource

    @Environment(NetworkMonitor.self) private var network: NetworkMonitor?
    /// Tabs stay alive in the background, so only the one on screen speaks.
    @State private var isVisible = false

    func body(content: Content) -> some View {
        content
            .onAppear { isVisible = true }
            .onDisappear { isVisible = false }
            .onChange(of: network?.isOnline) { _, isOnline in
                guard isOnline == false, isVisible else { return }
                AccessibilityNotification.Announcement(String(localized: message)).post()
            }
    }
}

#Preview("Offline") {
    OfflineBanner(message: Text("You're offline. Lessons still work, and progress saves when you're back."))
        .padding(Spacing.screen)
        .environment(NetworkMonitor(isOnline: false))
}

#Preview("Offline, dark, largest type") {
    OfflineBanner(message: Text("You're offline. Lessons still work, and progress saves when you're back."))
        .padding(Spacing.screen)
        .environment(NetworkMonitor(isOnline: false))
        .preferredColorScheme(.dark)
        .dynamicTypeSize(.accessibility5)
}
