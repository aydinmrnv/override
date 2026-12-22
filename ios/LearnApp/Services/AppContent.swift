import Models

/// The content the app shows: bundled packs plus any newer downloaded ones. Loaded once, on
/// first use.
enum AppContent {
    static let library = ContentLibrary.installed()
}
