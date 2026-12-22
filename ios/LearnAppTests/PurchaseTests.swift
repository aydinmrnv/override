import Foundation
import Models
import Testing
@testable import LearnApp

private let now = Date(timeIntervalSince1970: 1_800_000_000)
private let day: TimeInterval = 24 * 60 * 60

struct EntitlementTests {
    private let monthly = StoreCatalog.Product.monthly.rawValue
    private let annual = StoreCatalog.Product.annual.rawValue
    private let founding = StoreCatalog.Product.foundingLifetime.rawValue

    @Test func noPurchasesIsFree() {
        let entitlement = Entitlement.resolve([], now: now)
        #expect(entitlement == .free)
        #expect(!entitlement.isPaid)
    }

    @Test func activeSubscriptionIsPaid() {
        let entitlement = Entitlement.resolve(
            [ActivePurchase(productID: monthly, kind: .subscription, expiresAt: now + 10 * day)],
            now: now
        )
        #expect(entitlement.plan == .subscription)
        #expect(entitlement.isPaid)
        #expect(entitlement.productID == monthly)
        #expect(!entitlement.isTrial)
    }

    @Test func trialCountsAsPaid() {
        let entitlement = Entitlement.resolve(
            [ActivePurchase(productID: annual, kind: .subscription, expiresAt: now + 14 * day, isTrial: true)],
            now: now
        )
        #expect(entitlement.isPaid)
        #expect(entitlement.isTrial)
    }

    @Test func expiredSubscriptionIsFree() {
        let entitlement = Entitlement.resolve(
            [ActivePurchase(productID: monthly, kind: .subscription, expiresAt: now - 1)],
            now: now
        )
        #expect(entitlement == .free)
    }

    @Test func subscriptionWithoutExpiryIsIgnored() {
        let entitlement = Entitlement.resolve(
            [ActivePurchase(productID: monthly, kind: .subscription, expiresAt: nil)],
            now: now
        )
        #expect(entitlement == .free)
    }

    @Test func revokedPurchaseIsFree() {
        let entitlement = Entitlement.resolve(
            [ActivePurchase(productID: founding, kind: .lifetime, isRevoked: true)],
            now: now
        )
        #expect(entitlement == .free)
    }

    @Test func lifetimeBeatsSubscription() {
        let entitlement = Entitlement.resolve(
            [
                ActivePurchase(productID: annual, kind: .subscription, expiresAt: now + 100 * day),
                ActivePurchase(productID: founding, kind: .lifetime),
            ],
            now: now
        )
        #expect(entitlement.plan == .lifetime)
        #expect(entitlement.productID == founding)
        #expect(entitlement.expiresAt == nil)
    }

    @Test func longestSubscriptionWins() {
        let entitlement = Entitlement.resolve(
            [
                ActivePurchase(productID: monthly, kind: .subscription, expiresAt: now + 5 * day),
                ActivePurchase(productID: annual, kind: .subscription, expiresAt: now + 300 * day),
            ],
            now: now
        )
        #expect(entitlement.productID == annual)
    }

    @Test(arguments: [true, false])
    func planCardSaysRenewsOnlyWhenItWillRenew(willRenew: Bool) {
        let expiresAt = now + 10 * day
        let entitlement = Entitlement.resolve(
            [ActivePurchase(productID: monthly, kind: .subscription, expiresAt: expiresAt, willRenew: willRenew)],
            now: now
        )
        #expect(entitlement.isPaid)
        #expect(entitlement.term == (willRenew ? .renews(expiresAt) : .ends(expiresAt)))
    }

    @Test(arguments: [true, false])
    func onlyATrialThatConvertsGetsTheChargeReminder(willRenew: Bool) {
        let expiresAt = now + 14 * day
        let entitlement = Entitlement.resolve(
            [ActivePurchase(productID: annual, kind: .subscription, expiresAt: expiresAt, isTrial: true, willRenew: willRenew)],
            now: now
        )
        #expect(entitlement.term == .trialEnds(expiresAt))
        #expect(entitlement.trialConvertsAt == (willRenew ? expiresAt : nil))
    }

    @Test func freeAndLifetimeHaveNoTerm() {
        #expect(Entitlement.free.term == nil)
        #expect(Entitlement(plan: .lifetime).term == nil)
    }
}

struct StoreCatalogTests {
    @Test func productIDsAreUniqueAndNeutral() {
        let ids = StoreCatalog.Product.allCases.map(\.rawValue)
        #expect(Set(ids).count == ids.count)
        for id in ids {
            #expect(id.hasPrefix("one.nullstack.learn."))
        }
    }

    @Test func onlyPlansGrantPaidAccess() {
        #expect(StoreCatalog.Product.monthly.accessKind == .subscription)
        #expect(StoreCatalog.Product.annual.accessKind == .subscription)
        #expect(StoreCatalog.Product.foundingLifetime.accessKind == .lifetime)
        #expect(StoreCatalog.Product.lifetime.accessKind == .lifetime)
        #expect(StoreCatalog.Product.sparks150.accessKind == nil)
        #expect(StoreCatalog.Product.sparks500.accessKind == nil)
        #expect(StoreCatalog.Product.sparks1500.accessKind == nil)
    }

    @Test func annualIsTheFirstPlan() {
        #expect(StoreCatalog.subscriptionIDs.first == StoreCatalog.Product.annual.rawValue)
    }

    /// The StoreKit test file must offer exactly the catalog's products, so local
    /// purchase testing matches App Store Connect and RevenueCat.
    @Test func storeKitConfigurationMatchesCatalog() throws {
        let url = URL(filePath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appending(path: "Config/Products.storekit")
        let data = try Data(contentsOf: url)
        let json = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        var ids: [String] = []
        for product in json["products"] as? [[String: Any]] ?? [] {
            ids.append(try #require(product["productID"] as? String))
        }
        var annualTrial: String?
        for group in json["subscriptionGroups"] as? [[String: Any]] ?? [] {
            for subscription in group["subscriptions"] as? [[String: Any]] ?? [] {
                let id = try #require(subscription["productID"] as? String)
                ids.append(id)
                if id == StoreCatalog.Product.annual.rawValue,
                   let intro = subscription["introductoryOffer"] as? [String: Any] {
                    annualTrial = "\(intro["paymentMode"] ?? "")/\(intro["subscriptionPeriod"] ?? "")"
                }
            }
        }
        #expect(Set(ids) == Set(StoreCatalog.Product.allCases.map(\.rawValue)))
        #expect(annualTrial == "free/P2W", "Annual plan needs a 14-day free trial")
    }
}

struct AppConfigRevenueCatTests {
    private let base = [AppConfig.Key.apiBaseURL: "https://api.example.invalid"]

    @Test func readsRevenueCatKey() throws {
        var info = base
        info[AppConfig.Key.revenueCatAPIKey] = "appl_test"
        #expect(try #require(AppConfig(infoDictionary: info)).revenueCatAPIKey == "appl_test")
    }

    @Test(arguments: ["", "  ", "$(REVENUECAT_API_KEY)"])
    func missingKeyFallsBackToStoreKit(value: String) throws {
        var info = base
        info[AppConfig.Key.revenueCatAPIKey] = value
        #expect(try #require(AppConfig(infoDictionary: info)).revenueCatAPIKey == nil)
    }
}

struct AppConfigWebsiteTests {
    private let base = [AppConfig.Key.apiBaseURL: "https://api.example.invalid"]

    @Test func buildsPolicyLinks() throws {
        var info = base
        info[AppConfig.Key.websiteURL] = "https://example.invalid/"
        let config = try #require(AppConfig(infoDictionary: info))
        #expect(config.termsURL?.absoluteString == "https://example.invalid/terms/")
        #expect(config.privacyURL?.absoluteString == "https://example.invalid/privacy/")
        #expect(config.supportURL?.absoluteString == "https://example.invalid/support/")
    }

    @Test(arguments: ["", "$(WEBSITE_BASE_URL)", "http://example.invalid/", "not a url"])
    func hidesLinksWithoutAnHTTPSWebsite(value: String) throws {
        var info = base
        info[AppConfig.Key.websiteURL] = value
        let config = try #require(AppConfig(infoDictionary: info))
        #expect(config.websiteURL == nil)
        #expect(config.termsURL == nil)
        #expect(config.privacyURL == nil)
        #expect(config.supportURL == nil)
    }

    @Test func paywallTermsUseTheWebsiteWhenSet() throws {
        var info = base
        info[AppConfig.Key.websiteURL] = "https://example.invalid/"
        let config = try #require(AppConfig(infoDictionary: info))
        #expect(config.paywallTermsURL.absoluteString == "https://example.invalid/terms/")
    }

    @Test(arguments: ["", "$(WEBSITE_BASE_URL)", "http://example.invalid/"])
    func paywallTermsFallBackToAppleEULA(value: String) throws {
        var info = base
        info[AppConfig.Key.websiteURL] = value
        let config = try #require(AppConfig(infoDictionary: info))
        #expect(config.paywallTermsURL == AppConfig.appleStandardEULA)
        #expect(config.paywallTermsURL.absoluteString.hasPrefix("https://www.apple.com/legal/"))
    }

    @Test func paywallTermsWithoutAnyConfig() {
        #expect(AppConfig.paywallTermsURL(for: nil) == AppConfig.appleStandardEULA)
    }

    @Test func versionTextShowsVersionAndBuild() {
        let info = ["CFBundleShortVersionString": "1.2", "CFBundleVersion": "34"]
        #expect(AppConfig.versionText(infoDictionary: info) == "1.2 (34)")
        #expect(AppConfig.versionText(infoDictionary: [:]) == nil)
    }
}
