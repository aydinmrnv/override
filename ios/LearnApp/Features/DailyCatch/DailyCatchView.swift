import Brand
import DesignSystem
import SwiftUI

/// Daily tab: the daily puzzle (`Brand.dailyPuzzleName`, M10), leagues and friends (V1.1).
/// Placeholder for now.
struct DailyCatchView: View {
    var body: some View {
        NavigationStack {
            ScrollView {
                PlaceholderContent(
                    systemImage: "sparkle.magnifyingglass",
                    title: Text(Brand.dailyPuzzleName),
                    message: Text("Today's puzzle is on its way. Check back soon.")
                )
                .padding(.horizontal, Spacing.screen)
                .padding(.vertical, Spacing.sm)
            }
            .background(LearnColor.background)
            .navigationTitle("Daily")
        }
    }
}

#Preview("Light") { DailyCatchView() }

#Preview("Dark") { DailyCatchView().preferredColorScheme(.dark) }

#Preview("Largest Dynamic Type") { DailyCatchView().dynamicTypeSize(.accessibility5) }
