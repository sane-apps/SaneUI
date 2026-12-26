import Foundation
import Observation
import os.log
import os.lock
#if canImport(StoreKit)
    import StoreKit
#endif
#if canImport(UIKit)
    import UIKit
#elseif canImport(AppKit)
    import AppKit
#endif

public enum SaneDistributionChannel: Sendable {
    case direct
    case appStore
    case setapp

    public var showsSupportSection: Bool {
        self == .direct
    }

    public var supportsInAppUpdates: Bool {
        self == .direct
    }

    public var managementLabel: String? {
        switch self {
        case .direct:
            nil
        case .appStore:
            "Managed by App Store"
        case .setapp:
            "Managed by Setapp"
        }
    }

    public var unlockExplanation: String {
        switch self {
        case .direct:
            "This only checks whether your unlock is valid. It does not upload your files, profiles, or app content."
        case .appStore:
            "This build unlocks the full app through the App Store. It does not upload your files, profiles, or app content."
        case .setapp:
            "This build unlocks through Setapp. It does not upload your files, profiles, or app content."
        }
    }

    public var purchaseManagementMessage: String {
        switch self {
        case .direct:
            "This build uses direct purchase."
        case .appStore:
            "This App Store build uses an in-app purchase."
        case .setapp:
            "This Setapp build manages access through Setapp."
        }
    }
}

@MainActor
public protocol LicenseSettingsServiceProtocol: AnyObject, Observable {
    var isPro: Bool { get }
    var isProTrialActive: Bool { get }
    var hasExpiredProTrial: Bool { get }
    var licenseEmail: String? { get }
    var isValidating: Bool { get }
    var isPurchasing: Bool { get }
    var validationError: String? { get set }
    var purchaseError: String? { get set }
    var appStoreDisplayPrice: String? { get }
    var displayPriceLabel: String { get }
    var alternateEntryLabel: String { get }
    var accessManagementLabel: String { get }
    var alternateEntryInstruction: String { get }
    var checkoutURL: URL? { get }
    var distributionChannel: SaneDistributionChannel { get }
    var usesAppStorePurchase: Bool { get }
    var usesSetappPurchase: Bool { get }
    var proAccessBadgeTitle: String { get }
    var proAccessDetail: String? { get }

    func checkCachedLicense()
    func preloadAppStoreProduct() async
    func purchasePro() async
    func restorePurchases() async
    func activate(key: String) async
    func deactivate()
}

/// Manages purchase status for paid SaneApps. Validates with the SaneApps licence server, caches in Keychain,
/// and can start a direct-download Pro trial before the expired-trial gate asks to buy.
///
/// App Store and Setapp builds use their platform purchase state instead of direct trials.
/// Initialize with app-specific name and checkout URL.
///
/// ```swift
/// let licenseService = LicenseService(
///     appName: "SaneClick",
///     checkoutURL: LicenseService.directCheckoutURL(appSlug: "saneclick")
/// )
/// licenseService.checkCachedLicense()
/// ```
@MainActor @Observable
public final class LicenseService: LicenseSettingsServiceProtocol {
    public struct DirectCopy: Sendable {
        public let alternateUnlockLabel: String
        public let alternateEntryLabel: String
        public let accessManagementLabel: String
        public let alternateEntryInstruction: String

        public init(
            alternateUnlockLabel: String,
            alternateEntryLabel: String,
            accessManagementLabel: String,
            alternateEntryInstruction: String
        ) {
            self.alternateUnlockLabel = alternateUnlockLabel
            self.alternateEntryLabel = alternateEntryLabel
            self.accessManagementLabel = accessManagementLabel
            self.alternateEntryInstruction = alternateEntryInstruction
        }
    }

    public enum PurchaseBackend: Sendable {
        case direct(checkoutURL: URL)
        case appStore(productID: String)
        case setapp
    }

    public struct ProTrialConfiguration: Sendable {
        public let durationDays: Int
        public let automaticallyStarts: Bool
        public let storageKeyPrefix: String?

        public init(durationDays: Int = 14, automaticallyStarts: Bool = true, storageKeyPrefix: String? = nil) {
            self.durationDays = max(1, durationDays)
            self.automaticallyStarts = automaticallyStarts
            self.storageKeyPrefix = storageKeyPrefix
        }
    }

    // MARK: - Public State

    // A dismissed alert or cancelled restore must not start another purchase.
    private var awaitingStoreApproval = false
    public private(set) var isLicensed: Bool = false {
        didSet {
            if isLicensed { awaitingStoreApproval = false }
        }
    }
    public private(set) var licenseEmail: String?
    public private(set) var isValidating: Bool = false
    public private(set) var isPurchasing: Bool = false
    public private(set) var hasCompletedPurchaseStateRefresh: Bool = false
    /// A read error cannot establish that the customer has no stored license.
    public private(set) var credentialUnreadable = false
    public private(set) var proTrialStartedAt: Date?
    private var proTrialLastSeenAt: Date?
    public var validationError: String?
    public var purchaseError: String?
    public private(set) var appStoreDisplayPrice: String?

    /// Freemium alias — matches SaneBar convention. Apps use `isPro` in feature guards.
    public var isPro: Bool { !isForceFreeMode && (isLicensed || isProTrialActive) }
    public var isProTrialActive: Bool {
        guard !isForceFreeMode,
              !isLicensed,
              let proTrial,
              let startedAt = proTrialStartedAt
        else { return false }
        return effectiveTrialNow() < trialEndDate(startedAt: startedAt, durationDays: proTrial.durationDays)
    }

    public var hasExpiredProTrial: Bool {
        guard !isForceFreeMode,
              !isLicensed,
              let proTrial,
              let startedAt = proTrialStartedAt
        else { return false }
        return effectiveTrialNow() >= trialEndDate(startedAt: startedAt, durationDays: proTrial.durationDays)
    }

    /// Session-only. Close or Not now hides the expired-trial gate without granting Pro.
    public private(set) var dismissedExpiredTrialGate = false

    public var shouldShowExpiredTrialGate: Bool {
        hasExpiredProTrial && !dismissedExpiredTrialGate
    }

    public func continueWithoutPurchase() {
        dismissedExpiredTrialGate = true
    }

    public var proTrialDaysRemaining: Int? {
        guard isProTrialActive,
              let proTrialStartedAt,
              let proTrial
        else { return nil }
        let remaining = trialEndDate(
            startedAt: proTrialStartedAt,
            durationDays: proTrial.durationDays
        ).timeIntervalSince(effectiveTrialNow())
        return max(1, Int(ceil(remaining / 86400)))
    }

    public var proAccessBadgeTitle: String {
        isProTrialActive ? "Trial" : "Licensed"
    }

    public var proAccessDetail: String? {
        if let days = proTrialDaysRemaining {
            return days == 1 ? "1 day left" : "\(days) days left"
        }
        if hasExpiredProTrial {
            return "Trial ended"
        }
        return nil
    }

    public var displayPriceLabel: String {
        usesAppStorePurchase ? (appStoreDisplayPrice ?? "See price") : defaultDisplayPrice
    }

    // MARK: - Configuration

    public let appName: String
    public let purchaseBackend: PurchaseBackend
    public let directCopy: DirectCopy?
    public let proTrial: ProTrialConfiguration?
    private nonisolated static let appStoreProductIDInfoPlistKey = "AppStoreProductID"
    private nonisolated static let distributionChannelInfoPlistKey = "SaneDistributionChannel"
    private nonisolated static let sparkleFeedURLInfoPlistKey = "SUFeedURL"
    private nonisolated static let fallbackLogCategory = "License"
    private nonisolated static func ascii(_ bytes: [UInt8]) -> String {
        String(decoding: bytes, as: UTF8.self)
    }

    public var alternateUnlockLabel: String {
        directCopy?.alternateUnlockLabel ?? "Buy \(appName)"
    }

    public var alternateEntryLabel: String {
        directCopy?.alternateEntryLabel ?? "Enter License Key"
    }

    public var accessManagementLabel: String {
        directCopy?.accessManagementLabel ?? "Deactivate License"
    }

    public var alternateEntryInstruction: String {
        directCopy?.alternateEntryInstruction ?? "Follow the instructions from your email."
    }

    public nonisolated static func directCheckoutURL(appSlug: String, ref: String? = nil) -> URL {
        var components = URLComponents()
        components.scheme = ascii([104, 116, 116, 112, 115])
        components.host = [ascii([103, 111]), ascii([115, 97, 110, 101, 97, 112, 112, 115]), ascii([99, 111, 109])].joined(separator: ".")
        components.path = "/" + [ascii([98, 117, 121]), appSlug].joined(separator: "/")
        if let ref, !ref.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            components.queryItems = [URLQueryItem(name: "ref", value: ref)]
        }
        guard let url = components.url else {
            preconditionFailure("Failed to construct direct checkout URL for \(appSlug)")
        }
        return url
    }

    public var checkoutURL: URL? {
        if case let .direct(url) = purchaseBackend {
            return url
        }
        return nil
    }

    private var defaultDisplayPrice: String {
        appName.lowercased() == "sanesales" ? "$9.99" : "$14.99"
    }

    public var distributionChannel: SaneDistributionChannel {
        switch purchaseBackend {
        case .direct:
            .direct
        case .appStore:
            .appStore
        case .setapp:
            .setapp
        }
    }

    public var usesAppStorePurchase: Bool {
        distributionChannel == .appStore
    }

    public var usesSetappPurchase: Bool {
        distributionChannel == .setapp
    }

    // MARK: - Keychain Keys

    private enum Keys {
        static let licenseKey = "license_key"
        static let licenseEmail = "license_email"
        static let lastValidation = "last_validation"
        static let stickyUnlock = "sane.license.unlocked"
        static let stickyUnlockAt = "sane.license.unlocked_at"
        static let stickyUnlockEmail = "sane.license.unlocked_email"
    }

    private nonisolated static func infoPlistString(_ key: String, bundle: Bundle = .main) -> String? {
        guard let rawValue = bundle.object(forInfoDictionaryKey: key) as? String else { return nil }
        let trimmed = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    public nonisolated static func runtimeAppStoreProductID(bundle: Bundle = .main) -> String? {
        infoPlistString(appStoreProductIDInfoPlistKey, bundle: bundle)
    }

    public nonisolated static func runtimeDistributionChannel(bundle: Bundle = .main) -> SaneDistributionChannel? {
        guard let rawValue = infoPlistString(distributionChannelInfoPlistKey, bundle: bundle) else { return nil }
        switch rawValue.lowercased() {
        case "direct":
            return .direct
        case "appstore", "app-store", "app_store":
            return .appStore
        case "setapp":
            return .setapp
        default:
            return nil
        }
    }

    private nonisolated static func hasSparkleFramework(bundle: Bundle = .main) -> Bool {
        let candidatePaths = [
            bundle.privateFrameworksPath.map { "\($0)/Sparkle.framework" },
            bundle.bundleURL.appendingPathComponent("Contents/Frameworks/Sparkle.framework").path
        ].compactMap { $0 }

        return candidatePaths.contains { FileManager.default.fileExists(atPath: $0) }
    }

    public nonisolated static func isRuntimeAppStoreBuild(bundle: Bundle = .main) -> Bool {
        if let explicitChannel = runtimeDistributionChannel(bundle: bundle) {
            return explicitChannel == .appStore
        }
        guard runtimeAppStoreProductID(bundle: bundle) != nil else { return false }
        if hasSparkleFramework(bundle: bundle) { return false }
        let sparkleFeedURL = infoPlistString(sparkleFeedURLInfoPlistKey, bundle: bundle)
        return sparkleFeedURL == nil
    }

    /// The SaneApps licence server (license.saneapps.com). It took over from the payment provider's
    /// own endpoint in November 2026 and answers in the same JSON shape. Never change the host:
    /// shipped apps depend on it.
    nonisolated static func licenseValidationURL() -> URL {
        var components = URLComponents()
        components.scheme = ascii([104, 116, 116, 112, 115])
        components.host = [
            ascii([108, 105, 99, 101, 110, 115, 101]),
            ascii([115, 97, 110, 101, 97, 112, 112, 115]),
            ascii([99, 111, 109])
        ].joined(separator: ".")
        components.path = "/" + [
            ascii([118, 49]),
            ascii([108, 105, 99, 101, 110, 115, 101, 115]),
            ascii([118, 97, 108, 105, 100, 97, 116, 101])
        ].joined(separator: "/")
        guard let url = components.url else {
            preconditionFailure("Failed to construct license validation URL")
        }
        return url
    }

    public nonisolated static func inferredPurchaseBackend(
        appName: String,
        directCheckoutURL: URL,
        bundle: Bundle = .main
    ) -> PurchaseBackend {
        if isRuntimeAppStoreBuild(bundle: bundle), let productID = runtimeAppStoreProductID(bundle: bundle) {
            return .appStore(productID: productID)
        }

        if let productID = runtimeAppStoreProductID(bundle: bundle) {
            Logger(
                subsystem: bundle.bundleIdentifier ?? "com.saneapps.saneui",
                category: fallbackLogCategory
            ).notice("AppStoreProductID \(productID, privacy: .public) present for \(appName, privacy: .public), but Sparkle feed is also configured. Using direct purchase flow.")
        }

        return .direct(checkoutURL: directCheckoutURL)
    }

    /// Offline grace period in days.
    private let offlineGraceDays: TimeInterval = 30

    private let keychain: KeychainServiceProtocol
    private let userDefaults: UserDefaults
    private let logger: Logger
    private var isForceFreeMode = false
    /// Session used for licence checks. Tests swap in a stubbed session.
    @ObservationIgnored package var validationSession: URLSession = .shared

    // Background recheck bookkeeping, shared by every LicenseService in the process and keyed by
    // the stored key (SaneClick makes a new service for each Finder action).
    /// Keys a background recheck is asking about right now (one recheck per key at a time).
    private static var recheckInFlightKeys: Set<String> = []
    /// Keys the licence server explicitly called not valid during this run. Only a clear
    /// "not valid" answer goes here; no answer, an error page or a 5xx never does.
    private static var recheckRefusedKeys: Set<String> = []
    /// When the last background recheck of each key started.
    private static var recheckLastStartedAt: [String: Date] = [:]
    /// Minimum time between background rechecks of the same key, whatever calls this.
    package static let minimumRecheckInterval: TimeInterval = 300

    /// Test hook: pretend the minimum gap has passed for every key.
    package static func forgetRecheckStartTimesForTesting() {
        recheckLastStartedAt.removeAll()
    }

    private static func forgetRecheckState(forKey key: String) {
        recheckRefusedKeys.remove(key)
        recheckLastStartedAt[key] = nil
    }
    #if canImport(StoreKit)
        @ObservationIgnored private var hasConfiguredAppStoreObservation = false
        @ObservationIgnored private var appStoreTransactionUpdatesTask: Task<Void, Never>?
        @ObservationIgnored private var appStoreDidBecomeActiveTask: Task<Void, Never>?
        @ObservationIgnored private var storefrontUpdatesTask: Task<Void, Never>?
        @ObservationIgnored private var quoteRequest = 0
        @ObservationIgnored var syncAppStore: @MainActor () async throws -> Void = { try await AppStore.sync() }

        // Keep the product and its localized price together. Only a verified
        // StoreKit transaction can unlock access, even with a test offer.
        enum StoreOfferError: Error { case storefrontChanged }

        struct StoreOffer {
            let displayPrice: String
            let purchase: @MainActor () async throws -> Product.PurchaseResult
        }

        @ObservationIgnored var loadStoreOffer: @MainActor (String) async throws -> StoreOffer? = { id in
            guard let product = try await Product.products(for: [id]).first(where: { $0.id == id }) else {
                return nil
            }
            return StoreOffer(displayPrice: product.displayPrice) {
                // An account change may cancel the sheet before Storefront.updates
                // arrives. Distinguish that cancellation from the customer's own.
                let switched = OSAllocatedUnfairLock(initialState: false)
                let result: Product.PurchaseResult
                do {
                    result = try await product.purchase(options: [.onStorefrontChange { _ in
                        switched.withLock { $0 = true }
                        return false
                    }])
                } catch {
                    if switched.withLock({ $0 }) { throw StoreOfferError.storefrontChanged }
                    throw error
                }
                if case .userCancelled = result, switched.withLock({ $0 }) {
                    throw StoreOfferError.storefrontChanged
                }
                return result
            }
        }
    #endif

    public convenience init(
        appName: String,
        checkoutURL: URL,
        keychain: KeychainServiceProtocol? = nil,
        directCopy: DirectCopy? = nil,
        proTrial: ProTrialConfiguration? = nil,
        userDefaults: UserDefaults = .standard
    ) {
        self.init(
            appName: appName,
            purchaseBackend: Self.inferredPurchaseBackend(appName: appName, directCheckoutURL: checkoutURL),
            directCopy: directCopy,
            keychain: keychain,
            proTrial: proTrial,
            userDefaults: userDefaults
        )
    }

    public init(
        appName: String,
        purchaseBackend: PurchaseBackend,
        directCopy: DirectCopy? = nil,
        keychain: KeychainServiceProtocol? = nil,
        proTrial: ProTrialConfiguration? = nil,
        userDefaults: UserDefaults = .standard
    ) {
        self.appName = appName
        self.purchaseBackend = purchaseBackend
        self.directCopy = directCopy
        self.proTrial = proTrial
        self.keychain = keychain ?? KeychainService(service: Bundle.main.bundleIdentifier ?? "com.saneapps.\(appName.lowercased())")
        self.userDefaults = userDefaults
        let trialStartedAtKey = Self.trialStartedAtKey(appName: appName, configuration: proTrial)
        let now = Date()
        self.proTrialStartedAt = Self.storedTrialDate(
            userDefaults: userDefaults,
            keychain: self.keychain,
            key: trialStartedAtKey,
            now: now,
            rejectsFutureDate: true
        )
        self.proTrialLastSeenAt = Self.storedTrialDate(
            userDefaults: userDefaults,
            keychain: self.keychain,
            key: Self.trialLastSeenAtKey(startedAtKey: trialStartedAtKey),
            now: now,
            rejectsFutureDate: false
        )
        logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "com.saneapps.\(appName.lowercased())", category: "License")
    }

    deinit {
        #if canImport(StoreKit)
            appStoreTransactionUpdatesTask?.cancel()
            appStoreDidBecomeActiveTask?.cancel()
            storefrontUpdatesTask?.cancel()
        #endif
    }

    // MARK: - Startup

    /// Check cached purchase on launch. Call from `applicationDidFinishLaunching` or app init.
    public func checkCachedLicense() {
        credentialUnreadable = false
        let environment = ProcessInfo.processInfo.environment
        let arguments = ProcessInfo.processInfo.arguments
        isForceFreeMode = false
        debugLog(
            "checkCachedLicense backend=\(String(describing: distributionChannel)) " +
                "forceFree=\(environment["SANEAPPS_FORCE_FREE_MODE"] == "1" || arguments.contains("--force-free-mode")) " +
                "forcePro=\(environment["SANEAPPS_FORCE_PRO_MODE"] == "1" || arguments.contains("--force-pro-mode"))"
        )
        // Review override: force free mode regardless of build type or stored license.
        if environment["SANEAPPS_FORCE_FREE_MODE"] == "1" || arguments.contains("--force-free-mode") {
            isForceFreeMode = true
            isLicensed = false
            licenseEmail = nil
            hasCompletedPurchaseStateRefresh = true
            validationError = nil
            purchaseError = nil
            debugLog("forced free mode")
            logger.info("License forced to free mode via SANEAPPS_FORCE_FREE_MODE")
            return
        }

        if isForcedProModeEnabled() {
            isLicensed = true
            licenseEmail = nil
            hasCompletedPurchaseStateRefresh = true
            validationError = nil
            purchaseError = nil
            debugLog("forced pro mode")
            logger.info("License forced to pro mode via SANEAPPS_FORCE_PRO_MODE")
            return
        }

        if usesAppStorePurchase {
            hasCompletedPurchaseStateRefresh = false
            configureAppStoreObservationIfNeeded()
            Task {
                await preloadAppStoreProduct()
                await refreshAppStoreEntitlement()
            }
            return
        }

        if usesSetappPurchase {
            isLicensed = true
            licenseEmail = nil
            hasCompletedPurchaseStateRefresh = true
            validationError = nil
            purchaseError = nil
            logger.info("Setapp purchase backend selected; access is managed by Setapp.")
            return
        }

        #if DEBUG
            // Debug builds: auto-grant so dev builds aren't blocked by license checks.
            // Skip when running under test host to preserve test expectations.
            // Set SANEAPPS_FORCE_LICENSE_CHECK=1 to test the gate in Debug builds.
            if !SaneRuntimeEnvironment.isTestRun(),
               ProcessInfo.processInfo.environment["SANEAPPS_FORCE_LICENSE_CHECK"] != "1" {
                isLicensed = true
                licenseEmail = nil
                hasCompletedPurchaseStateRefresh = true
                logger.info("DEBUG build — auto-granted license")
                return
            }
        #endif

        let storedKey: String?
        do {
            storedKey = try keychain.string(forKey: Keys.licenseKey)
        } catch {
            credentialUnreadable = true
            if applyStickyUnlockIfValid() {
                debugLog("sticky unlock from defaults after keychain error")
                return
            }
            isLicensed = false
            licenseEmail = nil
            hasCompletedPurchaseStateRefresh = true
            debugLog("keychain unavailable")
            logger.info("Unlock credential unreadable — not starting a new trial")
            return
        }

        guard let storedKey, !storedKey.isEmpty else {
            if applyStickyUnlockIfValid() {
                debugLog("sticky unlock from defaults")
                return
            }
            isLicensed = false
            licenseEmail = nil
            hasCompletedPurchaseStateRefresh = true
            startProTrialIfNeeded()
            updateTrialLastSeenAt()
            debugLog("no cached key")
            logger.info("\(self.isProTrialActive ? "No cached unlock credential — trial active" : "No cached unlock credential — locked", privacy: .public)")
            return
        }

        // Apps call this from view onAppear. A refusal locks the app, which swaps the window to the
        // expired-trial gate, whose onAppear called this again; each call unlocked optimistically
        // and asked again: about 12 requests a second to the licence server (SaneClick, 18 Nov
        // 2026). A key the server explicitly refused this run stays locked without a new request.
        if Self.recheckRefusedKeys.contains(storedKey) {
            isLicensed = false
            hasCompletedPurchaseStateRefresh = true
            debugLog("cached key already refused this session")
            return
        }

        licenseEmail = try? keychain.string(forKey: Keys.licenseEmail)
        debugLog("cached key found email=\(licenseEmail ?? "nil")")

        // Check offline grace
        if let lastDateString = try? keychain.string(forKey: Keys.lastValidation),
           let lastDate = ISO8601DateFormatter().date(from: lastDateString) {
            let daysSince = Date().timeIntervalSince(lastDate) / 86400
            if daysSince <= offlineGraceDays {
                isLicensed = true
                hasCompletedPurchaseStateRefresh = true
                persistStickyUnlock(email: licenseEmail, at: lastDate)
                debugLog("offline grace hit daysSince=\(Int(daysSince))")
                logger.info("License valid (offline grace, \(Int(daysSince))d since check)")
                return
            }
        }

        // Grace expired or no date — attempt background revalidation
        isLicensed = true // Optimistic while validating
        hasCompletedPurchaseStateRefresh = true
        persistStickyUnlock(email: licenseEmail)
        if Self.recheckInFlightKeys.contains(storedKey) {
            debugLog("recheck already running for cached key")
            return
        }
        if let startedAt = Self.recheckLastStartedAt[storedKey],
           Date().timeIntervalSince(startedAt) < Self.minimumRecheckInterval {
            debugLog("recheck for cached key started recently; not asking again yet")
            return
        }
        Self.recheckInFlightKeys.insert(storedKey)
        Self.recheckLastStartedAt[storedKey] = Date()
        Task {
            await revalidate(key: storedKey)
        }
    }

    private nonisolated static func trialStartedAtKey(appName: String, configuration: ProTrialConfiguration?) -> String? {
        guard let configuration else { return nil }
        let prefix = configuration.storageKeyPrefix ?? "saneui.\(appName.lowercased()).pro_trial"
        return "\(prefix).started_at"
    }

    private nonisolated static func trialLastSeenAtKey(startedAtKey: String?) -> String? {
        guard let startedAtKey else { return nil }
        return startedAtKey.replacingOccurrences(of: ".started_at", with: ".last_seen_at")
    }

    private nonisolated static func storedTrialDate(userDefaults: UserDefaults, keychain: KeychainServiceProtocol, key: String?, now: Date, rejectsFutureDate: Bool) -> Date? {
        guard let key else { return nil }
        if let stored = try? keychain.string(forKey: key),
           let timestamp = TimeInterval(stored),
           let date = saneTrialDate(timestamp: timestamp, now: now, rejectsFutureDate: rejectsFutureDate) {
            return date
        }
        guard userDefaults.object(forKey: key) != nil else { return nil }
        guard let date = saneTrialDate(timestamp: userDefaults.double(forKey: key), now: now, rejectsFutureDate: rejectsFutureDate) else { return nil }
        if SaneRuntimeEnvironment.isTestRun() {
            return date
        }
        do {
            try keychain.set(String(date.timeIntervalSince1970), forKey: key)
            return date
        } catch {
            return nil
        }
    }

    private nonisolated static func saneTrialDate(timestamp: TimeInterval, now: Date, rejectsFutureDate: Bool) -> Date? {
        guard timestamp.isFinite, timestamp > 0 else { return nil }
        let date = Date(timeIntervalSince1970: timestamp)
        // ponytail: tolerate clock skew; future starts reset instead of granting endless Pro.
        if rejectsFutureDate, date > now.addingTimeInterval(5 * 60) {
            return nil
        }
        return date
    }

    private func isForcedProModeEnabled() -> Bool {
        if userDefaults.bool(forKey: "SANEAPPS_OPEN_SOURCE") {
            return true
        }
        if let value = getenv("SANEAPPS_FORCE_PRO_MODE"), String(cString: value) == "1" {
            return true
        }
        let environment = ProcessInfo.processInfo.environment
        let arguments = ProcessInfo.processInfo.arguments
        return environment["SANEAPPS_FORCE_PRO_MODE"] == "1" || arguments.contains("--force-pro-mode")
    }

    private func persistStickyUnlock(email: String?, at date: Date = Date()) {
        userDefaults.set(true, forKey: Keys.stickyUnlock)
        userDefaults.set(ISO8601DateFormatter().string(from: date), forKey: Keys.stickyUnlockAt)
        if let email, !email.isEmpty {
            userDefaults.set(email, forKey: Keys.stickyUnlockEmail)
        }
    }

    private func clearStickyUnlock() {
        userDefaults.removeObject(forKey: Keys.stickyUnlock)
        userDefaults.removeObject(forKey: Keys.stickyUnlockAt)
        userDefaults.removeObject(forKey: Keys.stickyUnlockEmail)
    }

    @discardableResult
    private func applyStickyUnlockIfValid() -> Bool {
        guard userDefaults.bool(forKey: Keys.stickyUnlock) else { return false }
        guard let raw = userDefaults.string(forKey: Keys.stickyUnlockAt),
              let date = ISO8601DateFormatter().date(from: raw)
        else { return false }
        let daysSince = Date().timeIntervalSince(date) / 86400
        guard daysSince <= offlineGraceDays else { return false }
        isLicensed = true
        licenseEmail = userDefaults.string(forKey: Keys.stickyUnlockEmail)
        hasCompletedPurchaseStateRefresh = true
        validationError = nil
        logger.info("License valid (sticky defaults, \(Int(daysSince))d since check)")
        return true
    }

    private func trialEndDate(startedAt: Date, durationDays: Int) -> Date {
        startedAt.addingTimeInterval(TimeInterval(durationDays) * 86400)
    }

    private func startProTrialIfNeeded(now: Date = Date()) {
        guard let proTrial,
              proTrial.automaticallyStarts,
              case .direct = purchaseBackend,
              let startedAtKey = Self.trialStartedAtKey(appName: appName, configuration: proTrial)
        else { return }

        if proTrialStartedAt == nil {
            proTrialStartedAt = now
            try? keychain.set(String(now.timeIntervalSince1970), forKey: startedAtKey)
            userDefaults.set(now.timeIntervalSince1970, forKey: startedAtKey)
            updateTrialLastSeenAt(now: now)
        }
    }

    private func effectiveTrialNow() -> Date {
        let now = Date()
        guard let proTrialLastSeenAt else { return now }
        return max(now, proTrialLastSeenAt)
    }

    private func updateTrialLastSeenAt(now: Date = Date()) {
        guard let key = Self.trialLastSeenAtKey(startedAtKey: Self.trialStartedAtKey(appName: appName, configuration: proTrial)) else { return }
        let effectiveNow = max(now, proTrialLastSeenAt ?? now)
        proTrialLastSeenAt = effectiveNow
        try? keychain.set(String(effectiveNow.timeIntervalSince1970), forKey: key)
        userDefaults.set(effectiveNow.timeIntervalSince1970, forKey: key)
    }

    private func debugLog(_ message: String) {
        guard ProcessInfo.processInfo.environment["SANEAPPS_DEBUG_LICENSE"] == "1" else { return }
        let line = "[LicenseService] \(message)\n"
        let url = URL(fileURLWithPath: "/tmp/saneapps-license-debug.log")
        let data = Data(line.utf8)
        if FileManager.default.fileExists(atPath: url.path) {
            if let handle = try? FileHandle(forWritingTo: url) {
                defer { try? handle.close() }
                _ = try? handle.seekToEnd()
                try? handle.write(contentsOf: data)
                return
            }
        }
        try? data.write(to: url)
    }

    static let pendingApproval = "Your purchase is awaiting approval. Access will unlock automatically after approval."
    private static let regionChanged = "Your App Store region changed. Review the new price before buying."
    private static let priceUnavailable = "The App Store couldn’t load the price. Check your connection and try again."

    #if canImport(StoreKit)
        // A late startup response must never replace a newer storefront or checkout quote.
        private func refreshOffer(productID: String) async -> StoreOffer? {
            quoteRequest += 1
            let request = quoteRequest
            let offer: StoreOffer?
            do {
                offer = try await loadStoreOffer(productID)
            } catch {
                logger.error("StoreKit price lookup failed: \(error.localizedDescription)")
                offer = nil
            }
            guard request == quoteRequest else { return nil }
            appStoreDisplayPrice = offer?.displayPrice
            if purchaseError == Self.priceUnavailable || (purchaseError == nil && !isLicensed) {
                purchaseError = offer == nil ? Self.priceUnavailable : nil
            }
            return offer
        }

        func storefrontChanged() async {
            guard case let .appStore(id) = purchaseBackend else { return }
            awaitingStoreApproval = false
            if purchaseError == Self.pendingApproval { purchaseError = nil }
            appStoreDisplayPrice = nil
            _ = await refreshOffer(productID: id)
        }

        private static func wasCancelled(_ error: Error) -> Bool {
            if error is CancellationError { return true }
            if case StoreKitError.userCancelled = error { return true }
            return (error as? SKError)?.code == .paymentCancelled
        }
    #endif

    public func preloadAppStoreProduct() async {
        guard case let .appStore(productID) = purchaseBackend, !isPurchasing else { return }
        #if canImport(StoreKit)
            _ = await refreshOffer(productID: productID)
        #else
            purchaseError = "App Store purchases are not available on this platform."
        #endif
    }

    public func purchasePro() async {
        await purchasePro(reviewedPrice: appStoreDisplayPrice)
    }

    func purchasePro(reviewedPrice: String?) async {
        guard case let .appStore(productID) = purchaseBackend else {
            purchaseError = distributionChannel.purchaseManagementMessage
            return
        }

        #if canImport(StoreKit)
            guard !isPurchasing, !isLicensed else { return }
            guard !awaitingStoreApproval else {
                purchaseError = Self.pendingApproval
                return
            }
            isPurchasing = true
            defer { isPurchasing = false }
            purchaseError = nil
            validationError = nil

            // Never purchase from a cached Product after a failed refresh.
            let shownPrice = reviewedPrice
            guard let offer = await refreshOffer(productID: productID) else {
                if purchaseError == nil, !isLicensed {
                    purchaseError = Self.regionChanged
                }
                return
            }
            guard !Task.isCancelled, !isLicensed else { return }
            guard let shownPrice else {
                purchaseError = "The App Store price is \(offer.displayPrice). Review it before buying."
                return
            }
            if shownPrice != offer.displayPrice {
                purchaseError = "The price changed to \(offer.displayPrice). Review the new price before buying."
                return
            }

            do {
                let result = try await offer.purchase()
                switch result {
                case let .success(verification):
                    guard case let .verified(transaction) = verification else {
                        purchaseError = "Purchase verification failed. Please try again."
                        return
                    }

                    if transaction.productID != productID {
                        purchaseError = "Unexpected product received from App Store."
                        return
                    }

                    await transaction.finish()
                    isLicensed = true
                    licenseEmail = nil
                    purchaseError = nil
                    validationError = nil
                    logger.info("App Store purchase completed for \(productID)")
                case .pending:
                    guard !isLicensed else { return }
                    awaitingStoreApproval = true
                    purchaseError = Self.pendingApproval
                case .userCancelled:
                    break
                @unknown default:
                    purchaseError = "Purchase was not completed."
                }
            } catch StoreOfferError.storefrontChanged {
                await storefrontChanged()
                if !isLicensed, purchaseError == nil {
                    purchaseError = Self.regionChanged
                }
            } catch {
                guard !Self.wasCancelled(error), !isLicensed else { return }
                purchaseError = "The App Store couldn’t confirm your purchase. Try again or restore if you already paid."
                logger.error("StoreKit purchase failed: \(error.localizedDescription)")
            }
        #else
            purchaseError = "App Store purchases are not available on this platform."
        #endif
    }

    public func restorePurchases() async {
        guard case let .appStore(productID) = purchaseBackend else { return }
        #if canImport(StoreKit)
            guard !isPurchasing else { return }
            isPurchasing = true
            defer {
                isPurchasing = false
                if awaitingStoreApproval, !isLicensed, purchaseError == nil { purchaseError = Self.pendingApproval }
            }
            purchaseError = nil
            do {
                try await syncAppStore()
                let restoredFromUnfinished = await processUnfinishedAppStoreTransactions(productID: productID)
                await refreshAppStoreEntitlement()
                if restoredFromUnfinished && !isLicensed {
                    isLicensed = true
                    purchaseError = nil
                    validationError = nil
                } else if !isLicensed, !awaitingStoreApproval {
                    purchaseError = "No prior purchase was found for this Apple ID."
                }
            } catch {
                guard !Self.wasCancelled(error) else { return }
                purchaseError = "Restore failed. Please try again."
                logger.error("StoreKit restore failed: \(error.localizedDescription)")
            }
        #else
            purchaseError = "App Store purchases are not available on this platform."
        #endif
    }

    // MARK: - Activation

    /// Validate a purchase key with the licence server and unlock the app.
    public func activate(key: String) async {
        if usesAppStorePurchase {
            validationError = "Use in-app purchase to unlock the full app in this App Store build."
            return
        }

        if usesSetappPurchase {
            validationError = distributionChannel.purchaseManagementMessage
            return
        }

        let trimmed = Self.normalizedLicenseKeyInput(key)
        guard !trimmed.isEmpty else {
            validationError = "Please enter your code."
            return
        }

        isValidating = true
        validationError = nil

        do {
            let result = try await validateLicense(key: trimmed)
            if result.valid {
                guard Self.licenseProductMatchesApp(appName: appName, productName: result.productName, variantName: result.variantName) else {
                    validationError = "This code is for a different SaneApps product."
                    logger.info("License validation rejected because product did not match \(self.appName, privacy: .public)")
                    isValidating = false
                    return
                }
                try keychain.set(trimmed, forKey: Keys.licenseKey)
                if let email = result.email {
                    try keychain.set(email, forKey: Keys.licenseEmail)
                    licenseEmail = email
                }
                try keychain.set(ISO8601DateFormatter().string(from: Date()), forKey: Keys.lastValidation)
                Self.forgetRecheckState(forKey: trimmed)
                credentialUnreadable = false
                isLicensed = true
                persistStickyUnlock(email: licenseEmail)
                validationError = nil
                logger.info("License activated successfully")
            } else {
                validationError = result.error ?? "Invalid code."
                logger.info("License validation failed: \(result.error ?? "invalid")")
            }
        } catch {
            validationError = ["Could not reach", "purchase server. Check your connection and try again."].joined(separator: " ")
            logger.error("License validation error: \(error.localizedDescription)")
        }

        isValidating = false
    }

    /// Remove stored license and lock the app.
    public func deactivate() {
        credentialUnreadable = false
        if usesAppStorePurchase {
            purchaseError = "App Store purchases are managed by Apple. Use Restore Purchases if needed."
            return
        }
        if usesSetappPurchase {
            purchaseError = "This Setapp build is managed by Setapp."
            return
        }
        if let storedKey = try? keychain.string(forKey: Keys.licenseKey) {
            Self.forgetRecheckState(forKey: storedKey)
        }
        try? keychain.delete(Keys.licenseKey)
        try? keychain.delete(Keys.licenseEmail)
        try? keychain.delete(Keys.lastValidation)
        clearStickyUnlock()
        isLicensed = false
        licenseEmail = nil
        validationError = nil
        logger.info("License deactivated")
    }

    /// Deterministic package-scoped demo state for the catalog and previews.
    @MainActor
    package func applyDemoState(
        isLicensed: Bool,
        licenseEmail: String? = nil,
        appStoreDisplayPrice: String? = nil,
        validationError: String? = nil,
        purchaseError: String? = nil,
        isPurchasing: Bool = false,
        isValidating: Bool = false
    ) {
        self.isLicensed = isLicensed
        self.licenseEmail = licenseEmail
        self.appStoreDisplayPrice = appStoreDisplayPrice
        self.validationError = validationError
        self.purchaseError = purchaseError
        self.isPurchasing = isPurchasing
        self.isValidating = isValidating
    }

    // MARK: - Private

    #if canImport(StoreKit)
        private static var appDidBecomeActiveNotification: Notification.Name {
            #if canImport(UIKit)
                UIApplication.didBecomeActiveNotification
            #elseif canImport(AppKit)
                NSApplication.didBecomeActiveNotification
            #else
                Notification.Name("SaneAppsAppDidBecomeActive")
            #endif
        }

        private func configureAppStoreObservationIfNeeded() {
            guard case let .appStore(productID) = purchaseBackend else { return }
            guard !hasConfiguredAppStoreObservation else { return }

            hasConfiguredAppStoreObservation = true

            // Keep StoreKit entitlements current while the app is running, including cross-device redemptions.
            appStoreTransactionUpdatesTask = Task { [weak self] in
                for await result in Transaction.updates {
                    guard !Task.isCancelled else { return }
                    await self?.handleAppStoreTransactionUpdate(result, expectedProductID: productID)
                }
            }

            storefrontUpdatesTask = Task { [weak self] in
                for await _ in Storefront.updates {
                    guard !Task.isCancelled else { return }
                    await self?.storefrontChanged()
                }
            }

            appStoreDidBecomeActiveTask = Task { [weak self] in
                for await _ in NotificationCenter.default.notifications(named: Self.appDidBecomeActiveNotification) {
                    guard !Task.isCancelled else { return }
                    await self?.refreshAppStoreEntitlement()
                }
            }
        }

        private func handleAppStoreTransactionUpdate(
            _ result: VerificationResult<Transaction>,
            expectedProductID: String
        ) async {
            guard case let .verified(transaction) = result else {
                logger.error("Ignoring unverified App Store transaction update")
                return
            }

            guard transaction.productID == expectedProductID else { return }

            await transaction.finish()
            await refreshAppStoreEntitlement()
            logger.info("Processed App Store transaction update for \(expectedProductID, privacy: .public)")
        }

        private func processUnfinishedAppStoreTransactions(productID: String) async -> Bool {
            var unlocked = false
            for await result in Transaction.unfinished {
                guard case let .verified(transaction) = result else {
                    logger.error("Ignoring unverified unfinished App Store transaction")
                    continue
                }

                guard transaction.productID == productID else { continue }
                guard transaction.revocationDate == nil else { continue }

                isLicensed = true
                licenseEmail = nil
                purchaseError = nil
                validationError = nil
                await transaction.finish()
                unlocked = true
                logger.info("Processed unfinished App Store transaction for \(productID, privacy: .public)")
            }
            return unlocked
        }
    #else
        private func configureAppStoreObservationIfNeeded() {}
    #endif

    private func refreshAppStoreEntitlement() async {
        guard case let .appStore(productID) = purchaseBackend else { return }
        #if canImport(StoreKit)
            var unlocked = await processUnfinishedAppStoreTransactions(productID: productID)
            for await result in Transaction.currentEntitlements {
                guard case let .verified(transaction) = result else { continue }
                guard transaction.productID == productID else { continue }
                guard transaction.revocationDate == nil else { continue }
                unlocked = true
                break
            }
            if !unlocked,
               let latest = await Transaction.latest(for: productID),
               case let .verified(transaction) = latest,
               transaction.productID == productID,
               transaction.revocationDate == nil {
                unlocked = true
            }
            isLicensed = unlocked
            hasCompletedPurchaseStateRefresh = true
            if unlocked {
                validationError = nil
                purchaseError = nil
            }
            logger.info("App Store entitlement check: \(unlocked ? "pro" : "free")")
        #else
            hasCompletedPurchaseStateRefresh = true
        #endif
    }

    private func revalidate(key: String) async {
        defer { Self.recheckInFlightKeys.remove(key) }
        do {
            let result = try await validateLicense(key: key)
            if result.valid, Self.licenseProductMatchesApp(appName: appName, productName: result.productName, variantName: result.variantName) {
                try? keychain.set(ISO8601DateFormatter().string(from: Date()), forKey: Keys.lastValidation)
                Self.recheckRefusedKeys.remove(key)
                isLicensed = true
                persistStickyUnlock(email: licenseEmail)
                logger.info("Background revalidation succeeded")
            } else {
                Self.recheckRefusedKeys.insert(key)
                isLicensed = false
                logger.info("Background revalidation failed — locking app")
            }
        } catch {
            // No connection, or the licence server is in trouble — keep licensed. Only a definite
            // "this key is not valid" from the server locks a paying customer.
            logger.info("Background revalidation could not get an answer — maintaining license")
        }
    }

    private struct ValidationResult {
        let valid: Bool
        let email: String?
        let error: String?
        let productName: String?
        let variantName: String?
    }

    static func licenseProductMatchesApp(appName: String, productName: String?, variantName: String?) -> Bool {
        let appToken = normalizedProductToken(appName)
        guard !appToken.isEmpty else { return false }
        let productToken = productName.map(normalizedProductToken) ?? ""
        let variantToken = variantName.map(normalizedProductToken) ?? ""
        guard !productToken.isEmpty || !variantToken.isEmpty else { return false }
        let everythingBundleToken = "saneappseverythingbundle"
        if productToken == everythingBundleToken || variantToken == everythingBundleToken {
            let everythingBundleApps: Set = [
                "saneclick",
                "saneclip",
                "sanehosts",
                "sanesales",
                "sanevideo",
            ]
            return everythingBundleApps.contains(appToken)
        }
        return productToken.contains(appToken) ||
            variantToken.contains(appToken)
    }

    private static func normalizedProductToken(_ value: String) -> String {
        value
            .lowercased()
            .filter { $0.isLetter || $0.isNumber }
    }

    static func normalizedLicenseKeyInput(_ value: String) -> String {
        let dashNormalized = value
            .replacingOccurrences(of: "\u{2010}", with: "-")
            .replacingOccurrences(of: "\u{2011}", with: "-")
            .replacingOccurrences(of: "\u{2012}", with: "-")
            .replacingOccurrences(of: "\u{2013}", with: "-")
            .replacingOccurrences(of: "\u{2014}", with: "-")
            .replacingOccurrences(of: "\u{2212}", with: "-")
            .replacingOccurrences(of: "\u{200B}", with: "")
            .replacingOccurrences(of: "\u{200C}", with: "")
            .replacingOccurrences(of: "\u{200D}", with: "")
            .replacingOccurrences(of: "\u{FEFF}", with: "")

        let pattern = /[A-Fa-f0-9]{8}-[A-Fa-f0-9]{4}-[A-Fa-f0-9]{4}-[A-Fa-f0-9]{4}-[A-Fa-f0-9]{12}/
        if let match = dashNormalized.firstMatch(of: pattern) {
            return String(match.output).uppercased()
        }

        return dashNormalized
            .filter { !$0.isWhitespace && !$0.isNewline }
            .uppercased()
    }

    static func validationFailureMessage(statusCode: Int, mimeType: String?, body: String, json: [String: Any]?) -> String {
        let serverError = ["Could not reach", "purchase server. Check your connection and try again."].joined(separator: " ")
        if statusCode >= 500 || !(mimeType ?? "").lowercased().contains("json") || body.localizedCaseInsensitiveContains("just a moment") { return serverError }
        return json?["error"] as? String ?? "Invalid code."
    }

    /// The licence server gave no usable answer (an error page, a 5xx, a reply that is not the
    /// expected JSON). This is never the same as "the key is not valid".
    struct LicenseServerUnavailable: Error {}

    enum ValidationAnswer: Equatable {
        case valid(email: String?, productName: String?, variantName: String?)
        case invalid(message: String)
        case serverUnavailable
    }

    /// Reads the licence server's reply. A key is refused only when the server says so itself:
    /// JSON with `"valid": false` and a status below 500. Anything else that is not a clear yes is
    /// a server problem, which must not lock a customer who has paid. A rate limit (429) or a
    /// request timeout (408) is server trouble even when its body says `"valid": false`: a refusal
    /// is remembered for the rest of the run, so it must never come from a busy server.
    static func interpretValidationResponse(statusCode: Int, mimeType: String?, data: Data) -> ValidationAnswer {
        let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        guard statusCode < 500, statusCode != 429, statusCode != 408,
              let json, let valid = json["valid"] as? Bool else { return .serverUnavailable }
        if valid {
            guard statusCode == 200 else { return .serverUnavailable }
            let meta = json["meta"] as? [String: Any]
            return .valid(
                email: meta?["customer_email"] as? String,
                productName: meta?["product_name"] as? String,
                variantName: meta?["variant_name"] as? String
            )
        }
        let body = String(data: data, encoding: .utf8) ?? ""
        return .invalid(message: validationFailureMessage(statusCode: statusCode, mimeType: mimeType, body: body, json: json))
    }

    private func validateLicense(key: String) async throws -> ValidationResult {
        let url = Self.licenseValidationURL()
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let body: [String: String] = ["license_key": key]
        request.httpBody = try JSONEncoder().encode(body)
        request.timeoutInterval = 15

        let (data, response) = try await validationSession.data(for: request)

        guard let http = response as? HTTPURLResponse else { throw LicenseServerUnavailable() }

        switch Self.interpretValidationResponse(
            statusCode: http.statusCode,
            mimeType: http.value(forHTTPHeaderField: "Content-Type"),
            data: data
        ) {
        case let .valid(email, productName, variantName):
            return ValidationResult(valid: true, email: email, error: nil, productName: productName, variantName: variantName)
        case let .invalid(message):
            return ValidationResult(valid: false, email: nil, error: message, productName: nil, variantName: nil)
        case .serverUnavailable:
            throw LicenseServerUnavailable()
        }
    }
}
