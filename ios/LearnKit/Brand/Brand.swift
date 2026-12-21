/// Every user-facing brand word lives here (see docs/02-brand.md).
///
/// Never hardcode these words in views or strings. Interpolate them instead,
/// for example `Text("Welcome to \(Brand.appName)")`, which resolves to the
/// String Catalog key `"Welcome to %@"`.
///
/// Renaming the product = edit this enum + `APP_DISPLAY_NAME` in
/// `ios/Config/Base.xcconfig` + App Store metadata + icon.
public enum Brand {
    public static let appName = "Override"
    public static let currencyName = "Sparks"
    public static let currencyNameSingular = "Spark"
    /// The paid tier's name in copy, as in "Override Pro" (docs/19-screens.md, assumption 21).
    public static let paidPlanName = "Pro"
    public static let tagline = "Build real software with AI"

    /// The daily puzzle: one Spot the Hallucination or Pick the Better Prompt
    /// round per day, same for everyone (docs/00-decisions.md, daily puzzle).
    public static let dailyPuzzleName = "Daily Catch"

    /// The currency word for a given amount ("1 Spark", "3 Sparks").
    public static func currencyName(for amount: Int) -> String {
        amount == 1 ? currencyNameSingular : currencyName
    }
}
