import SwiftUI
import UIKit

/// Makes the clock and battery white while it is on screen, for a full screen cover with a dark
/// top. SwiftUI has no way to ask for it before iOS 27. Put it in a `background`.
struct LightStatusBar: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Controller { Controller() }

    func updateUIViewController(_ controller: Controller, context: Context) {
        controller.setNeedsStatusBarAppearanceUpdate()
    }

    final class Controller: UIViewController {
        override var preferredStatusBarStyle: UIStatusBarStyle { .lightContent }
    }
}
