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
            .padding(Spacing.sm)
            .background(LearnColor.surface, in: RoundedRectangle(cornerRadius: Radius.medium, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Radius.medium, style: .continuous)
                    .strokeBorder(LearnColor.border, lineWidth: Size.borderWidth)
            )
            .accessibilityElement(children: .combine)
            .accessibilityLabel(Text("Offline. \(message)"))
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
