import SwiftUI

/// The X that closes a sheet or full screen cover. Put it in a toolbar, in the
/// `.cancellationAction` place. The system draws the icon and reads it as "Close".
public struct CloseButton: View {
    private let action: () -> Void

    public init(action: @escaping () -> Void) {
        self.action = action
    }

    public var body: some View {
        Button(role: .close, action: action)
            // Neutral, not the app's accent: closing is never the main action.
            .tint(LearnColor.textPrimary)
    }
}

private struct CloseButtonPreview: View {
    var body: some View {
        NavigationStack {
            LearnColor.background
                .navigationTitle(Text(verbatim: "Sheet"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .cancellationAction) { CloseButton {} } }
        }
    }
}

#Preview("Light") { CloseButtonPreview() }

#Preview("Dark") { CloseButtonPreview().preferredColorScheme(.dark) }

#Preview("Largest Dynamic Type") { CloseButtonPreview().dynamicTypeSize(.accessibility5) }
