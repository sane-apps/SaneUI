import SwiftUI
#if canImport(AppKit)
    import AppKit
#elseif canImport(UIKit)
    import UIKit
#endif

enum WelcomeGateCopy {
    static func coreSubtitle(appSlug: String) -> String {
        switch appSlug {
        case "sanehosts":
            "One-click protection: choose level, activate, done"
        case "saneclick":
            "Useful Finder actions, one right-click away"
        case "sanevideo":
            "Record, polish, and export in one local workflow"
        default:
            "Capture, find, and paste in seconds"
        }
    }

    static func proLead(appSlug: String) -> String {
        switch appSlug {
        case "sanehosts":
            "Advanced features for power users who need deeper control."
        case "saneclick":
            "Set it once, then useful Finder actions stay one right-click away."
        case "sanevideo":
            "Record, polish, and export with every local creator tool included."
        default:
            "Set once, then copy/paste stays clean and consistent."
        }
    }

    static func proTitle(appSlug: String) -> String {
        switch appSlug {
        case "sanehosts": "Advanced Features"
        case "saneclick": "More Finder Actions"
        case "sanevideo": "Creator Tools"
        default: "Power Features"
        }
    }

    /// Page 2 line. Setapp customers never see a trial, so that build names what is included instead.
    static func walkthroughDetail(appName: String, channel: SaneDistributionChannel) -> String {
        switch channel {
        case .setapp:
            "See how \(appName) works, what's included,\nand what stays on your device."
        case .direct, .appStore:
            "See how \(appName) works, what your trial includes,\nand what stays on your device."
        }
    }

    /// Final-page title once access is unlocked. Setapp access is a membership, not a purchase.
    static func activatedTitle(
        channel: SaneDistributionChannel,
        usesDonationSupport: Bool,
        isTrialActive: Bool
    ) -> String {
        if channel == .setapp || usesDonationSupport {
            return "You're all set"
        }
        return isTrialActive ? "Enjoy Your Trial" : "Purchase Complete"
    }

    static func proSubtitle(appSlug: String) -> String {
        switch appSlug {
        case "sanehosts":
            "Profiles, presets, merge, import, and bulk tools"
        case "saneclick":
            "OCR, PDFs, images, folders, and more"
        case "sanevideo":
            "Captions, templates, smart polish, and flexible export"
        default:
            "Automation, privacy, and control"
        }
    }
}

enum WelcomeGateDirectTrialCopy {
    static let trialTitle = "14-Day Trial"
    static let purchaseTitle = "Buy once"
    static let expiredTitle = "Your trial has ended"

    static func title(
        isLicensed: Bool,
        isTrialActive: Bool,
        hasExpiredTrial: Bool
    ) -> String {
        if hasExpiredTrial {
            return expiredTitle
        }
        if isLicensed, !isTrialActive {
            return "You're all set"
        }
        return trialTitle
    }

    static func message(
        isLicensed: Bool,
        isTrialActive: Bool,
        hasExpiredTrial: Bool,
        daysRemaining: Int?,
        appName: String = "SaneHosts"
    ) -> String {
        if hasExpiredTrial {
            return "Buy once to keep using every feature."
        }
        if isLicensed, !isTrialActive {
            return "All features are unlocked. Thanks for supporting independent software."
        }
        if isTrialActive, let daysRemaining {
            let dayText = daysRemaining == 1 ? "1 day" : "\(daysRemaining) days"
            return "\(dayText) remaining. After that, \(appName) stops until you buy once."
        }
        return "Every feature is included. After 14 days \(appName) stops until you buy once."
    }

    static func purchaseLabel(price: String) -> String {
        "\(purchaseTitle) — \(price)"
    }

    static func completionLabel(
        isLicensed: Bool,
        isTrialActive: Bool,
        hasExpiredTrial: Bool,
        appName: String
    ) -> String {
        if hasExpiredTrial {
            return purchaseTitle
        }
        if isTrialActive {
            return "Continue Trial"
        }
        if isLicensed {
            return "Start Using \(appName)"
        }
        return "Continue"
    }

    static func summaryFeatures(
        _ features: [(icon: String, text: String)]
    ) -> [(icon: String, text: String)] {
        Array(features.prefix(4))
    }
}

public enum WelcomeGateLayoutPolicy {
    public static func frameSize(appSlug: String) -> CGSize {
        switch appSlug {
        case "saneclip":
            CGSize(width: 700, height: 620)
        case "sanevideo":
            CGSize(width: 800, height: 700)
        default:
            CGSize(width: 700, height: 520)
        }
    }
}

// Onboarding palette and controls aligned with SaneBar.
private let cardBg = Color(red: 0.08, green: 0.10, blue: 0.18)
private let saneAccentDeep = Color.saneAccentDeep
private let saneAccent = Color.saneAccent
private let saneAccentSoft = Color.saneAccentSoft
private let saneAccentGradient = LinearGradient(
    colors: [saneAccentSoft, saneAccent],
    startPoint: .leading,
    endPoint: .trailing
)
private let goldenRatio: CGFloat = 1.618
private let goldenBase: CGFloat = 13
private let goldenGap: CGFloat = goldenBase
private let goldenPad: CGFloat = goldenBase * goldenRatio

enum Tier { case free, pro }
enum WelcomeGatePrimaryAction {
    case complete
    case purchasePro
    case openCheckout
}

public struct WelcomeGatePermissionConfig {
    public struct Section {
        public let title: String
        public let bullets: [(icon: String, text: String)]
        public let grantedMessage: String?
        public let actionLabel: String?
        public let actionHint: String?
        public let initiallyGranted: Bool
        public let refreshGranted: (() -> Bool)?
        public let action: (() -> Void)?

        public init(
            title: String,
            bullets: [(icon: String, text: String)],
            grantedMessage: String? = nil,
            actionLabel: String? = nil,
            actionHint: String? = nil,
            initiallyGranted: Bool = false,
            refreshGranted: (() -> Bool)? = nil,
            action: (() -> Void)? = nil
        ) {
            self.title = title
            self.bullets = bullets
            self.grantedMessage = grantedMessage
            self.actionLabel = actionLabel
            self.actionHint = actionHint
            self.initiallyGranted = initiallyGranted
            self.refreshGranted = refreshGranted
            self.action = action
        }
    }

    public let title: String
    public let sections: [Section]
    public let bullets: [(icon: String, text: String)]
    public let grantedMessage: String?
    public let actionLabel: String?
    public let actionHint: String?
    public let initiallyGranted: Bool
    public let refreshGranted: (() -> Bool)?
    public let action: (() -> Void)?

    public init(
        title: String,
        bullets: [(icon: String, text: String)],
        grantedMessage: String? = nil,
        actionLabel: String? = nil,
        actionHint: String? = nil,
        initiallyGranted: Bool = false,
        refreshGranted: (() -> Bool)? = nil,
        action: (() -> Void)? = nil
    ) {
        self.title = title
        let section = Section(
            title: title,
            bullets: bullets,
            grantedMessage: grantedMessage,
            actionLabel: actionLabel,
            actionHint: actionHint,
            initiallyGranted: initiallyGranted,
            refreshGranted: refreshGranted,
            action: action
        )
        sections = [section]
        self.bullets = bullets
        self.grantedMessage = grantedMessage
        self.actionLabel = actionLabel
        self.actionHint = actionHint
        self.initiallyGranted = initiallyGranted
        self.refreshGranted = refreshGranted
        self.action = action
    }

    public init(title: String, sections: [Section]) {
        self.title = title
        self.sections = sections
        let first = sections.first ?? Section(title: title, bullets: [])
        bullets = first.bullets
        grantedMessage = first.grantedMessage
        actionLabel = first.actionLabel
        actionHint = first.actionHint
        initiallyGranted = sections.allSatisfy(\.initiallyGranted)
        refreshGranted = nil
        action = first.action
    }
}

enum WelcomeGateFlowPolicy {
    static func finalPrimaryAction(
        isPro: Bool,
        selectedTier: Tier,
        channel: SaneDistributionChannel
    ) -> WelcomeGatePrimaryAction {
        guard !isPro else { return .complete }
        guard selectedTier == .pro else { return .complete }
        switch channel {
        case .appStore:
            return .purchasePro
        case .direct:
            return .openCheckout
        case .setapp:
            return .complete
        }
    }

    static func finalPrimaryAction(
        isPro: Bool,
        selectedTier: Tier,
        usesAppStorePurchase: Bool
    ) -> WelcomeGatePrimaryAction {
        finalPrimaryAction(
            isPro: isPro,
            selectedTier: selectedTier,
            channel: usesAppStorePurchase ? .appStore : .direct
        )
    }

    static func finalPrimaryButtonLabel(
        isPro: Bool,
        selectedTier: Tier,
        channel: SaneDistributionChannel
    ) -> String {
        switch finalPrimaryAction(isPro: isPro, selectedTier: selectedTier, channel: channel) {
        case .purchasePro:
            "Buy Once"
        case .openCheckout, .complete:
            "Get Started"
        }
    }

    static func finalPrimaryButtonLabel(
        isPro: Bool,
        selectedTier: Tier,
        usesAppStorePurchase: Bool
    ) -> String {
        finalPrimaryButtonLabel(
            isPro: isPro,
            selectedTier: selectedTier,
            channel: usesAppStorePurchase ? .appStore : .direct
        )
    }
}

private struct OnboardingPrimaryButtonStyle: ButtonStyle {
    let cornerRadius: CGFloat
    let horizontalPadding: CGFloat
    let verticalPadding: CGFloat

    init(cornerRadius: CGFloat = 9, horizontalPadding: CGFloat = 16, verticalPadding: CGFloat = 8) {
        self.cornerRadius = cornerRadius
        self.horizontalPadding = horizontalPadding
        self.verticalPadding = verticalPadding
    }

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(.white)
            .padding(.horizontal, horizontalPadding)
            .padding(.vertical, verticalPadding)
            .background(
                SaneGlassRoundedBackground(
                    cornerRadius: cornerRadius,
                    tint: SanePanelChrome.accentTeal,
                    edgeTint: SanePanelChrome.accentHighlight,
                    tintStrength: 0.60,
                    glowOpacity: 0.22,
                    interactive: true,
                    shadowOpacity: 0.18,
                    shadowRadius: 7,
                    shadowY: 3
                )
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .stroke(Color.white.opacity(0.18), lineWidth: 0.9)
            )
            .shadow(
                color: saneAccentDeep.opacity(configuration.isPressed ? 0.20 : 0.30),
                radius: configuration.isPressed ? 3 : 8,
                x: 0,
                y: configuration.isPressed ? 1 : 3
            )
            .scaleEffect(configuration.isPressed ? 0.99 : 1.0)
            .animation(.easeInOut(duration: 0.14), value: configuration.isPressed)
    }
}

private struct OnboardingSecondaryButtonStyle: ButtonStyle {
    let cornerRadius: CGFloat

    init(cornerRadius: CGFloat = 9) {
        self.cornerRadius = cornerRadius
    }

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(.white)
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(Color.white.opacity(configuration.isPressed ? 0.14 : 0.08))
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .stroke(Color.white.opacity(0.22), lineWidth: 0.9)
            )
            .scaleEffect(configuration.isPressed ? 0.99 : 1.0)
            .animation(.easeInOut(duration: 0.14), value: configuration.isPressed)
    }
}

/// First-install onboarding flow with channel-appropriate access choices.
/// Shown once on first launch.
public struct WelcomeGateView: View {
    private struct CompanionApp: Identifiable {
        let name: String
        let detail: String
        let iconResourceName: String
        let accent: Color
        let url: URL

        var id: String {
            name
        }
    }

    private struct CompanionAppCard: View {
        let app: CompanionApp
        let action: () -> Void

        @State private var isHovered = false

        var body: some View {
            Button(action: action) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .center, spacing: 8) {
                        CompanionIconImage(resourceName: app.iconResourceName)
                            .scaledToFit()
                            .clipShape(RoundedRectangle(cornerRadius: 9))
                            .overlay(
                                RoundedRectangle(cornerRadius: 9)
                                    .stroke(Color.white.opacity(0.24), lineWidth: 1)
                            )
                            .shadow(color: Color.black.opacity(0.18), radius: 3, x: 0, y: 2)
                            .frame(width: 38, height: 38)

                        Spacer(minLength: 0)

                        Image(systemName: "arrow.up.forward")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 24, height: 24)
                            .background(Circle().fill(Color.white.opacity(0.12)))
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        Text(app.name)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.white)
                            .lineLimit(1)

                        Text(app.detail)
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(.white)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    HStack(spacing: 4) {
                        Text("Open")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.white)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(.white)
                    }
                    .padding(.top, 1)
                }
                .frame(maxWidth: .infinity, minHeight: 126, alignment: .topLeading)
                .padding(10)
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(isHovered ? 0.13 : 0.09),
                                    app.accent.opacity(isHovered ? 0.18 : 0.10)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(app.accent.opacity(isHovered ? 0.58 : 0.28), lineWidth: 1)
                )
                .shadow(color: app.accent.opacity(isHovered ? 0.20 : 0.10), radius: isHovered ? 10 : 6, x: 0, y: 4)
                .scaleEffect(isHovered ? 1.015 : 1)
                .animation(.easeInOut(duration: 0.14), value: isHovered)
            }
            .buttonStyle(.plain)
            .onHover { isHovered = $0 }
            .accessibilityLabel("\(app.name): \(app.detail)")
        }
    }

    private struct CompanionIconImage: View {
        let resourceName: String

        var body: some View {
            #if canImport(AppKit)
                if let url = Bundle.module.url(forResource: resourceName, withExtension: "png"),
                   let image = NSImage(contentsOf: url) {
                    Image(nsImage: image)
                        .resizable()
                } else {
                    Color.white.opacity(0.08)
                }
            #elseif canImport(UIKit)
                if let url = Bundle.module.url(forResource: resourceName, withExtension: "png"),
                   let data = try? Data(contentsOf: url),
                   let image = UIImage(data: data) {
                    Image(uiImage: image)
                        .resizable()
                } else {
                    Color.white.opacity(0.08)
                }
            #else
                Color.white.opacity(0.08)
            #endif
        }
    }

    let appName: String
    /// SF Symbol on iOS, or an asset-catalog image name on macOS.
    let appIcon: String
    let freeFeatures: [(icon: String, text: String)]
    let proFeatures: [(icon: String, text: String)]
    let freeTierTitle: String
    let freeTierPrice: String?
    let proTierTitleOverride: String?
    let proTierPriceOverride: String?
    let permissionConfig: WelcomeGatePermissionConfig
    let sinceTrialUpdates: [String]
    @Bindable var licenseService: LicenseService
    private let donationURL: URL?
    @Environment(\.dismiss) private var dismiss

    private var directSupport: SaneDirectSupportCopy? {
        guard donationURL != nil else { return nil }
        return SaneDirectSupportCopy.current
    }

    private var usesDonationSupport: Bool { directSupport != nil }
    private var supportURL: URL? { donationURL ?? licenseService.checkoutURL }

    @State private var currentPage = 0
    @State private var navigateForward = true
    @State private var selectedTier: Tier = .pro
    private enum StoreAction { case purchase, restore }
    private struct StoreFeedback: Identifiable {
        let id = UUID()
        let message: String
        let action: StoreAction
        let reviewedPrice: String?
    }

    @State private var storeFeedback: StoreFeedback?
    @State private var showingLicenseEntry = false
    @State private var permissionGrantedStates: [Bool]
    @State private var outboundActionInFlight = false
    private let autoDismissOnPro: Bool
    private let secondaryCompletionActionLabel: String?
    private let secondaryCompletionAccessibilityIdentifier: String?
    private let onSecondaryCompletion: (() -> Void)?
    private let onPageChange: ((Int) -> Void)?
    private let onComplete: (() -> Void)?

    // Canonical onboarding flow across all apps.
    private static let pageCount = 7
    private let totalPages = Self.pageCount

    private var usesDirectTrialFlow: Bool {
        licenseService.distributionChannel == .direct
    }

    /// Setapp is a subscription service: its build names no price, trial, tier, or upgrade.
    private var usesSetappCopy: Bool {
        licenseService.usesSetappPurchase
    }

    private var resolvedProTierTitle: String {
        proTierTitleOverride
            ?? (licenseService.usesSetappPurchase ? "Included with Setapp" : "Full Access — \(licenseService.displayPriceLabel)")
    }

    private var resolvedProTierPrice: String {
        proTierPriceOverride
            ?? (licenseService.usesSetappPurchase ? "Included with your Setapp install" : "One-time — yours forever")
    }

    public init(
        appName: String,
        appIcon: String,
        freeFeatures: [(icon: String, text: String)],
        proFeatures: [(icon: String, text: String)],
        freeTierTitle: String = "Included",
        freeTierPrice: String? = "$0 forever",
        proTierTitleOverride: String? = nil,
        proTierPriceOverride: String? = nil,
        permissionConfig: WelcomeGatePermissionConfig? = nil,
        licenseService: LicenseService,
        donationURL: URL? = nil,
        initialPage: Int = 0,
        autoDismissOnPro: Bool = true,
        secondaryCompletionActionLabel: String? = nil,
        secondaryCompletionAccessibilityIdentifier: String? = nil,
        onSecondaryCompletion: (() -> Void)? = nil,
        onPageChange: ((Int) -> Void)? = nil,
        onComplete: (() -> Void)? = nil,
        sinceTrialUpdates: [String] = []
    ) {
        self.appName = appName
        self.appIcon = appIcon
        self.freeFeatures = freeFeatures
        self.proFeatures = proFeatures
        self.freeTierTitle = freeTierTitle
        self.freeTierPrice = freeTierPrice
        self.proTierTitleOverride = proTierTitleOverride
        self.proTierPriceOverride = proTierPriceOverride
        self.permissionConfig = permissionConfig ?? WelcomeGatePermissionConfig(
            title: "Privacy First",
            bullets: [
                ("video.slash.fill", "No screen recording or screenshots."),
                ("doc.text.magnifyingglass", "Your files, scripts, clipboard, and other personal content are not captured."),
                ("chart.bar.xaxis", "Anonymous aggregate product events may be sent as described in the privacy policy.")
            ],
            grantedMessage: "Your personal content stays on your device. No extra access is required here."
        )
        self.licenseService = licenseService
        self.donationURL = donationURL
        self.autoDismissOnPro = autoDismissOnPro
        self.secondaryCompletionActionLabel = secondaryCompletionActionLabel
        self.secondaryCompletionAccessibilityIdentifier = secondaryCompletionAccessibilityIdentifier
        self.onSecondaryCompletion = onSecondaryCompletion
        self.onPageChange = onPageChange
        self.onComplete = onComplete
        self.sinceTrialUpdates = sinceTrialUpdates
        _currentPage = State(initialValue: max(0, min(initialPage, Self.pageCount - 1)))
        _permissionGrantedStates = State(initialValue: self.permissionConfig.sections.map(\.initiallyGranted))
    }

    public var body: some View {
        let frameSize = WelcomeGateLayoutPolicy.frameSize(appSlug: appSlug)
        VStack(spacing: 0) {
            ZStack {
                pageContent
                    .id(currentPage)
                    .transition(.asymmetric(
                        insertion: .move(edge: navigateForward ? .trailing : .leading).combined(with: .opacity),
                        removal: .move(edge: navigateForward ? .leading : .trailing).combined(with: .opacity)
                    ))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()

            HStack(spacing: 4) {
                ForEach(0 ..< totalPages, id: \.self) { index in
                    Capsule()
                        .fill(index <= currentPage ? saneAccent : Color.white.opacity(0.15))
                        .frame(height: 4)
                        .animation(.easeInOut(duration: 0.3), value: currentPage)
                }
            }
            .padding(.horizontal, 60)
            .padding(.bottom, 16)

            bottomControls
                .padding(.horizontal, 40)
                .padding(.bottom, 30)
        }
        .frame(width: frameSize.width, height: frameSize.height)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(onboardingBackground)
        .saneWindowContentSize(frameSize)
        .alert(item: $storeFeedback) { feedback in
            if feedback.message == LicenseService.pendingApproval {
                return Alert(title: Text("Awaiting approval"), message: Text(feedback.message))
            }
            let restoring = feedback.action == .restore
            return Alert(
                title: Text(restoring ? "Couldn’t restore purchases" : "Purchase not completed"),
                message: Text(feedback.message),
                primaryButton: .default(Text(restoring ? "Retry Restore" : "Retry Purchase")) {
                    runStoreAction(feedback.action, retry: feedback)
                },
                secondaryButton: .cancel()
            )
        }
        .sheet(isPresented: $showingLicenseEntry) {
            LicenseEntryView(licenseService: licenseService)
        }
        .onAppear {
            onPageChange?(currentPage)
            Task.detached {
                await EventTracker.logOnce(.onboardingStarted, app: appName.lowercased())
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: SanePlatform.didBecomeActiveNotification)) { _ in
            permissionGrantedStates = permissionConfig.sections.enumerated().map { index, section in
                guard let refreshGranted = section.refreshGranted else {
                    return permissionGrantedStates.indices.contains(index) ? permissionGrantedStates[index] : section.initiallyGranted
                }
                return refreshGranted()
            }
        }
        .onChange(of: currentPage) { _, newValue in
            onPageChange?(newValue)
        }
        .onChange(of: licenseService.isPro) { _, newValue in
            guard autoDismissOnPro, newValue else { return }
            guard !licenseService.isProTrialActive else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                Task.detached {
                    await EventTracker.logOnce(.onboardingCompleted, app: appName.lowercased())
                }
                onComplete?()
                dismiss()
            }
        }
        .task {
            if licenseService.usesAppStorePurchase {
                await licenseService.preloadAppStoreProduct()
            }
        }
    }

    private func runStoreAction(_ action: StoreAction, retry: StoreFeedback? = nil) {
        let price = retry == nil ? licenseService.appStoreDisplayPrice : retry?.reviewedPrice
        Task {
            guard !licenseService.isPurchasing else { return }
            switch action {
            case .purchase: await licenseService.purchasePro(reviewedPrice: price)
            case .restore: await licenseService.restorePurchases()
            }
            if let message = licenseService.purchaseError {
                storeFeedback = StoreFeedback(message: message, action: action, reviewedPrice: licenseService.appStoreDisplayPrice)
            }
        }
    }

    // MARK: - Content Pages

    @ViewBuilder
    private var pageContent: some View {
        switch currentPage {
        case 0:
            welcomePage
        case 1:
            dontSkipPage
        case 2:
            coreFeaturesPage
        case 3:
            if usesDirectTrialFlow {
                directTrialFeaturesPage
            } else {
                proWorkflowPage
            }
        case 4:
            sanePromisePage
        case 5:
            permissionPage
        case 6:
            finalTierPage
        default:
            welcomePage
        }
    }

    private var setupCoreFeatures: [(icon: String, text: String)] {
        if appName.lowercased() == "saneclip" {
            return [
                ("doc.on.doc", "Search saved copies in your clipboard history."),
                ("magnifyingglass", "Search by content, source app, or date."),
                ("keyboard", "Open history from the menu bar or press Control+Shift+Command+Y by default."),
                ("cursorarrow.motionlines", "Choose where history opens: menu bar icon or mouse cursor."),
                ("app.fill", "Source-app labels and colors help you scan quickly."),
                ("iphone", "Use the iPhone companion with iCloud sync.")
            ]
        }
        if appSlug == "sanehosts" {
            return [
                ("shield.checkered", "Choose your protection level."),
                ("checkmark.circle.fill", "Click Activate once."),
                ("gearshape.2.fill", "SaneHosts safely updates your hosts file."),
                ("bolt.horizontal.circle", "System-wide blocking starts immediately.")
            ]
        }
        return freeFeatures
    }

    private var setupPowerFeatures: [(icon: String, text: String)] {
        if appName.lowercased() == "saneclip" {
            return [
                ("wand.and.stars", "Smart paste cleans tracking URLs and handles code safely."),
                ("textformat", "Transform text while pasting: upper, lower, title, trimmed, and more."),
                ("square.stack.3d.up", "Queue clips in Paste Stack and paste FIFO or LIFO."),
                ("text.quote", "Save snippets with placeholders like {{date}}, {{time}}, and {{clipboard}}."),
                ("ruler", "Apply clipboard rules: strip trackers, trim whitespace, normalize text."),
                ("lock.shield.fill", "Protect history at rest with AES-256-GCM encryption."),
                ("exclamationmark.shield.fill", "Detect sensitive data and auto-purge on your schedule."),
                ("arrow.up.arrow.down.circle", "Export and import history when moving devices or backing up."),
                ("link.badge.plus", "Use Integrations, Shortcuts, and webhooks for automation.")
            ]
        }
        if appSlug == "sanehosts" {
            return [
                ("doc.on.doc", "Create multiple profiles for different environments."),
                ("arrow.down.circle", "Install downloadable presets in one click."),
                ("arrow.triangle.merge", "Merge profiles into a single ruleset."),
                ("checklist", "Run bulk operations across large entry sets."),
                ("square.and.arrow.down", "Import profiles from files or URLs.")
            ]
        }
        return proFeatures.filter { !$0.text.localizedCaseInsensitiveContains("everything in basic") }
    }

    private var appSlug: String {
        appName.lowercased().replacingOccurrences(of: " ", with: "")
    }

    private var welcomeSummary: String {
        switch appSlug {
        case "sanehosts":
            "Block ads, trackers, malware, and distractions across your Mac."
        case "saneclick":
            "Run useful Finder actions from right-click, without leaving your workflow."
        case "sanesales":
            "Track revenue, orders, products, and trends across any date range."
        case "saneclip":
            usesSetappCopy
                ? "Private clipboard history for your Mac, with every feature included."
                : usesDirectTrialFlow
                ? "Private clipboard history for your Mac, with every feature included during your trial."
                : """
                Private clipboard history for your Mac. Start with the free core, then unlock deeper paste and \
                capture tools if you need them.
                """
        case "sanebar":
            "Take control of your menu bar so your Mac stays clean and focused."
        default:
            "A calm setup to get productive fast."
        }
    }

    private var setupGuidance: String {
        switch appSlug {
        case "sanehosts":
            "Pick, Click, Protected."
        case "saneclick":
            "In under 60 seconds: enable Finder extension, pick scripts, then right-click to run."
        case "sanesales":
            "Connect your sales platforms, then review history, exports, widgets, and multi-provider views."
        case "saneclip":
            usesSetappCopy
                ? "A short walkthrough of history, capture, paste tools, and privacy."
                : usesDirectTrialFlow
                ? "A short walkthrough of history, capture, paste tools, privacy, and your 14-day trial."
                : """
                A short walkthrough: Basic, Pro, the Sane Promise, and the optional access behind capture and \
                fast paste.
                """
        default:
            "This takes about a minute. Follow each step in order."
        }
    }

    private var welcomeChips: [(icon: String, text: String)] {
        switch appSlug {
        case "sanehosts":
            [("checkmark.seal", "Choose Profile"), ("shield.checkered", "Activate"), ("arrow.right.circle", "Done")]
        case "saneclick":
            [("checkmark.seal", "Enable"), ("cursorarrow.click.2", "Right-Click"), ("arrow.right.circle", "Run")]
        case "sanesales":
            [("checkmark.seal", "Connect"), ("chart.xyaxis.line", "Review"), ("arrow.right.circle", "Track")]
        case "saneclip":
            [("magnifyingglass", "Search Fast"), ("pin.fill", "Pin Important"), ("lock.shield", "Private by Default")]
        default:
            [("checkmark.seal", "Set Up"), ("sparkles", "Learn"), ("arrow.right.circle", "Launch")]
        }
    }

    private var welcomeHighlights: [(icon: String, text: String)] {
        if appSlug == "saneclip" {
            if usesSetappCopy {
                return [
                    ("clipboard", "Keep clipboard history searchable, pinnable, and easy to recover."),
                    ("cursorarrow.motionlines", "Open history where you work, at the menu bar or right at the cursor."),
                    ("text.viewfinder", "OCR capture, smarter paste, snippets, rules, and privacy controls are all included.")
                ]
            }
            if usesDirectTrialFlow {
                return [
                    ("clipboard", "Keep clipboard history searchable, pinnable, and easy to recover."),
                    ("cursorarrow.motionlines", "Open history where you work, at the menu bar or right at the cursor."),
                    (
                        "text.viewfinder",
                        "OCR capture, smarter paste, snippets, rules, and privacy controls are included during the trial."
                    )
                ]
            }
            return [
                ("clipboard", "SaneClip keeps your last 50 clips searchable, pinnable, and easy to recover."),
                ("cursorarrow.motionlines", "Open history where you work, at the menu bar or right at the cursor."),
                ("text.viewfinder", "Full access adds OCR capture, smarter paste, snippets, rules, and stronger privacy controls.")
            ]
        }
        if appSlug == "sanehosts" {
            return []
        }
        return Array(freeFeatures.prefix(3))
    }

    private var coreLeadText: String {
        if usesDirectTrialFlow {
            return "Set it up once, then let it work quietly in the background."
        }
        switch appSlug {
        case "sanehosts":
            return "Set up once, then protection runs quietly in the background."
        default:
            return "Daily workflow, in order."
        }
    }

    private var coreCardTitle: String {
        usesDirectTrialFlow || appSlug != "sanehosts" ? "Core Workflow" : "Core Setup"
    }

    private var coreCardSubtitle: String {
        WelcomeGateCopy.coreSubtitle(appSlug: appSlug)
    }

    private var proLeadText: String {
        WelcomeGateCopy.proLead(appSlug: appSlug)
    }

    private var proCardTitle: String {
        WelcomeGateCopy.proTitle(appSlug: appSlug)
    }

    private var proCardSubtitle: String {
        WelcomeGateCopy.proSubtitle(appSlug: appSlug)
    }

    private var welcomePage: some View {
        VStack(spacing: 20) {
            #if os(macOS)
                if let bundledIcon = NSImage(named: NSImage.Name(appIcon)) {
                    Image(nsImage: bundledIcon)
                        .resizable()
                        .frame(width: 80, height: 80)
                        .shadow(color: .black.opacity(0.15), radius: 10, x: 0, y: 5)
                } else if let nsIcon = NSApp.applicationIconImage {
                    Image(nsImage: nsIcon)
                        .resizable()
                        .frame(width: 80, height: 80)
                        .shadow(color: .black.opacity(0.15), radius: 10, x: 0, y: 5)
                } else {
                    Image(systemName: appIcon)
                        .font(.system(size: 56))
                        .foregroundStyle(saneAccentSoft)
                }
            #else
                Image(systemName: appIcon)
                    .font(.system(size: 56))
                    .foregroundStyle(saneAccentSoft)
            #endif

            Text("Welcome to \(appName)")
                .font(.system(size: 30, weight: .bold, design: .serif))
                .foregroundStyle(.white)

            Text(welcomeSummary)
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            Text(setupGuidance)
                .font(.system(size: 14))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 10) {
                ForEach(Array(welcomeChips.enumerated()), id: \.offset) { _, chip in
                    quickChip(icon: chip.icon, text: chip.text, accented: appSlug == "sanehosts")
                }
            }

            if !welcomeHighlights.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(Array(welcomeHighlights.enumerated()), id: \.offset) { _, item in
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: item.icon)
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(saneAccentSoft)
                                .frame(width: 14)
                            Text(item.text)
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(.white)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 8)
            }

            Text("This setup takes under 60 seconds.")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.white)
        }
        .padding(32)
    }

    private var dontSkipPage: some View {
        VStack(spacing: 24) {
            Spacer()

            Image(systemName: "hand.wave.fill")
                .font(.system(size: 48))
                .foregroundStyle(saneAccent)

            Text("One quick walkthrough.")
                .font(.system(size: 28, weight: .bold, design: .serif))
                .foregroundStyle(.white)

            Text(WelcomeGateCopy.walkthroughDetail(appName: appName, channel: licenseService.distributionChannel))
                .font(.system(size: 17))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            Text("Takes under a minute.")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(.white)

            Spacer()
        }
        .padding(.horizontal, 40)
    }

    @ViewBuilder
    private var coreFeaturesPage: some View {
        if appSlug == "sanehosts" {
            saneHostsCorePage
        } else if appSlug == "saneclip", !usesDirectTrialFlow {
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: goldenGap) {
                    VStack(spacing: goldenBase * 0.62) {
                        (Text("Included ").foregroundStyle(.white) + Text("Overview").foregroundStyle(saneAccentGradient))
                            .font(.system(size: 30, weight: .bold, design: .serif))

                        Text("The included clipboard workflow covers history, search, pinning, screenshots, and optional private sync.")
                            .font(.system(size: 17, weight: .medium))
                            .foregroundStyle(.white)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, goldenBase * 0.35)

                    VStack(spacing: goldenBase * 0.62) {
                        featureCard(
                            title: "What Is Included",
                            subtitle: "History, search, screenshots, the companion app, and private defaults",
                            features: freeFeatures,
                            columns: 1,
                            compact: false
                        )
                    }
                }
                .frame(maxWidth: .infinity, alignment: .top)
                .padding(.horizontal, goldenPad)
                .padding(.top, goldenBase)
                .padding(.bottom, goldenBase * 1.4)
            }
        } else {
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: goldenGap) {
                    VStack(spacing: goldenBase * 0.62) {
                        (Text("How ").foregroundStyle(.white) + Text(appName).foregroundStyle(saneAccentGradient) + Text(" Works").foregroundStyle(.white))
                            .font(.system(size: 30, weight: .bold, design: .serif))

                        Text(coreLeadText)
                            .font(.system(size: 17, weight: .medium))
                            .foregroundStyle(.white)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, goldenBase * 0.35)

                    VStack(spacing: goldenBase * 0.62) {
                        featureCard(
                            title: coreCardTitle,
                            subtitle: coreCardSubtitle,
                            features: setupCoreFeatures,
                            columns: 1,
                            compact: false
                        )

                        if appName.lowercased() == "saneclip" {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Default paste modes")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(.white)
                                Text("Original keeps formatting. Plain strips formatting. Smart auto-cleans URLs and code pastes.")
                                    .font(.system(size: 14))
                                    .foregroundStyle(.white)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(12)
                            .background(
                                RoundedRectangle(cornerRadius: 10)
                                    .fill(cardBg)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 10)
                                            .stroke(saneAccent.opacity(0.2), lineWidth: 1)
                                    )
                            )
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .top)
                .padding(.horizontal, goldenPad)
                .padding(.top, goldenBase)
                .padding(.bottom, goldenBase * 1.4)
            }
        }
    }

    private var directTrialFeaturesPage: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: goldenGap) {
                VStack(spacing: goldenBase * 0.62) {
                    (Text("Everything ").foregroundStyle(.white) + Text("Included").foregroundStyle(saneAccentGradient))
                        .font(.system(size: 30, weight: .bold, design: .serif))

                    Text(directSupport?.welcomeIncludedDetail
                        ?? "Try every feature for 14 days. Buy once if it works for you.")
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.top, goldenBase * 0.35)

                featureCard(
                    title: usesDonationSupport ? "Everything Included" : "14-Day Trial",
                    subtitle: usesDonationSupport
                        ? "No account, paywall, or credit card required"
                        : "No account, subscription, or credit card required",
                    features: directTrialFeatures,
                    columns: 1,
                    compact: false
                )
            }
            .frame(maxWidth: .infinity, alignment: .top)
            .padding(.horizontal, goldenPad)
            .padding(.top, goldenBase)
            .padding(.bottom, goldenBase * 1.4)
        }
    }

    private var directTrialFeatures: [(icon: String, text: String)] {
        let neutralFeatures = proFeatures.filter { feature in
            let words = feature.text
                .lowercased()
                .split { !$0.isLetter }
            return !words.contains("basic") && !words.contains("pro")
        }
        return Array((neutralFeatures.isEmpty ? setupCoreFeatures : neutralFeatures).prefix(6))
    }

    @ViewBuilder
    private var proWorkflowPage: some View {
        if appSlug == "sanehosts" {
            saneHostsAdvancedPage
        } else if appSlug == "saneclip" {
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: goldenGap) {
                    VStack(spacing: goldenBase * 0.62) {
                        (Text(usesSetappCopy ? "Power Tools " : "Full Access ").foregroundStyle(.white) + Text("Overview").foregroundStyle(saneAccentGradient))
                            .font(.system(size: 30, weight: .bold, design: .serif))

                        Text(usesSetappCopy
                            ? "OCR capture, smarter paste, deeper organization, and stronger privacy controls are all included."
                            : "Upgrade for OCR capture, smarter paste, deeper organization, and stronger privacy controls.")
                            .font(.system(size: 17, weight: .medium))
                            .foregroundStyle(.white)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, goldenBase * 0.35)

                    VStack(spacing: goldenBase * 0.62) {
                        featureCard(
                            title: usesSetappCopy ? "Power Tools" : "What Full Access Adds",
                            subtitle: "OCR capture, smarter paste, reusable text, and stronger control",
                            features: proFeatures.filter { !$0.text.localizedCaseInsensitiveContains("everything in basic") },
                            columns: 1,
                            compact: false
                        )

                        VStack(alignment: .leading, spacing: 8) {
                            Text("Paste modes")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(.white)
                            Text("Original keeps formatting. Plain strips formatting. Smart auto-cleans URLs and code pastes.")
                                .font(.system(size: 14))
                                .foregroundStyle(.white)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        .background(
                            RoundedRectangle(cornerRadius: 10)
                                .fill(cardBg)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10)
                                        .stroke(saneAccent.opacity(0.2), lineWidth: 1)
                                )
                        )
                    }
                }
                .frame(maxWidth: .infinity, alignment: .top)
                .padding(.horizontal, goldenPad)
                .padding(.top, goldenBase)
                .padding(.bottom, goldenBase * 1.4)
            }
        } else {
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: goldenGap) {
                    VStack(spacing: goldenBase * 0.62) {
                        (Text("Advanced ").foregroundStyle(.white) + Text("Workflow").foregroundStyle(saneAccentGradient) + Text(" Tools").foregroundStyle(.white))
                            .font(.system(size: 30, weight: .bold, design: .serif))

                        Text(proLeadText)
                            .font(.system(size: 17, weight: .medium))
                            .foregroundStyle(.white)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, goldenBase * 0.35)

                    featureCard(
                        title: proCardTitle,
                        subtitle: proCardSubtitle,
                        features: setupPowerFeatures,
                        columns: 1,
                        compact: false
                    )
                }
                .frame(maxWidth: .infinity, alignment: .top)
                .padding(.horizontal, goldenPad)
                .padding(.top, goldenBase)
                .padding(.bottom, goldenBase * 1.4)
            }
        }
    }

    private var saneHostsCorePage: some View {
        VStack(spacing: 18) {
            VStack(spacing: 8) {
                (Text("How ").foregroundStyle(.white) + Text("SaneHosts").foregroundStyle(saneAccentGradient) + Text(" Works").foregroundStyle(.white))
                    .font(.system(size: 30, weight: .bold, design: .serif))

                Text("One click, then you're protected.")
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)

            HStack(alignment: .top, spacing: 16) {
                onboardingStepCard(
                    title: "Setup",
                    rows: [
                        ("1", "Choose protection level"),
                        ("2", "Click Enable Protection"),
                        ("3", "Done")
                    ]
                )
                .frame(maxWidth: .infinity, minHeight: 188, maxHeight: .infinity, alignment: .topLeading)

                onboardingResultCard(
                    title: "After you enable",
                    bullets: [
                        "System-wide blocking starts",
                        "Hosts file updates safely",
                        "DNS cache flushes automatically"
                    ]
                )
                .frame(maxWidth: .infinity, minHeight: 188, maxHeight: .infinity, alignment: .topLeading)
            }
            .frame(maxWidth: 720)
            .frame(maxWidth: .infinity)
            .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 6) {
                Image(systemName: "checkmark.seal.fill")
                    .foregroundStyle(saneAccentSoft)
                Text("Protection status updates in real time.")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.white)
            }
        }
        .padding(.horizontal, goldenPad)
        .padding(.vertical, goldenBase)
    }

    private var saneHostsAdvancedPage: some View {
        VStack(spacing: goldenBase * 1.2) {
            VStack(spacing: goldenBase * 0.62) {
                (Text("Advanced ").foregroundStyle(.white) + Text("Features").foregroundStyle(saneAccentGradient))
                    .font(.system(size: 30, weight: .bold, design: .serif))

                Text("More control when you need it.")
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)

            LazyVGrid(columns: [GridItem(.flexible(), spacing: goldenGap), GridItem(.flexible(), spacing: goldenGap)], spacing: goldenGap) {
                advancedFeatureTile(
                    title: "Multiple Profiles",
                    subtitle: "Create separate setups for different needs."
                )
                advancedFeatureTile(
                    title: "Downloadable Presets",
                    subtitle: "Install curated blocklists in one click."
                )
                advancedFeatureTile(
                    title: "Merge Profiles",
                    subtitle: "Combine rule sets into one unified profile."
                )
                advancedFeatureTile(
                    title: "Import from File / URL",
                    subtitle: "Bring in external sources quickly."
                )
            }
        }
        .padding(.horizontal, goldenPad)
        .padding(.vertical, goldenBase)
    }

    // MARK: - Page 5: Sane Philosophy

    private var sanePromisePage: some View {
        VStack(spacing: 20) {
            Text("Our Sane Philosophy")
                .font(.system(size: 28, weight: .bold, design: .serif))
                .foregroundStyle(.white)

            VStack(spacing: 6) {
                Text("\"For God has not given us a spirit of fear,")
                    .font(.system(size: 15, design: .serif))
                    .foregroundStyle(.white)
                Text("but of power and of love and of a sound mind.\"")
                    .font(.system(size: 15, design: .serif))
                    .foregroundStyle(.white)
                Text("— 2 Timothy 1:7")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.white)
            }

            HStack(spacing: goldenBase) {
                PromisePillarCard(
                    icon: "bolt.fill", color: .yellow, title: "Power",
                    lines: ["Your data stays on your device.", "100% transparent code.", "Actively maintained."]
                )
                PromisePillarCard(
                    icon: "heart.fill", color: .red, title: "Love",
                    lines: SanePromiseView.loveLines(for: licenseService.distributionChannel)
                )
                PromisePillarCard(
                    icon: "brain.head.profile", color: .cyan, title: "Sound Mind",
                    lines: ["Calm and focused.", "Does one thing well.", "No clutter."]
                )
            }
            .padding(.horizontal, goldenBase)
            .padding(.top, 4)
        }
        .padding(.horizontal, goldenPad)
        .padding(.vertical, goldenBase)
    }

    // MARK: - Page 6: Permissions

    private var permissionPage: some View {
        ScrollView(.vertical, showsIndicators: true) {
            VStack(spacing: 14) {
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 38))
                    .foregroundStyle(saneAccent)

                Text(permissionConfig.title)
                    .font(.system(size: 26, weight: .bold, design: .serif))
                    .foregroundStyle(.white)

                Text("Turn on only the access \(appName) needs for its optional workflows.")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)

                VStack(spacing: 10) {
                    ForEach(Array(permissionConfig.sections.enumerated()), id: \.offset) { index, section in
                        permissionSection(
                            section,
                            isGranted: permissionGrantedStates.indices.contains(index) ? permissionGrantedStates[index] : section.initiallyGranted
                        )
                    }
                }
                .frame(maxWidth: .infinity, alignment: .top)
                .padding(.horizontal, 40)
                .padding(.top, 14)
                .padding(.bottom, 8)
            }
            .padding(.top, 12)
            .padding(.bottom, 32)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func permissionSection(_ section: WelcomeGatePermissionConfig.Section, isGranted: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(section.title)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(.white)

            ForEach(Array(section.bullets.enumerated()), id: \.offset) { _, bullet in
                permissionLine(icon: bullet.icon, text: bullet.text)
            }

            if isGranted, let grantedMessage = section.grantedMessage {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                    Text(grantedMessage)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.top, 2)
            } else if let actionLabel = section.actionLabel,
                      let action = section.action {
                Button {
                    action()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "lock.open.fill")
                            .font(.system(size: 14))
                        Text(actionLabel)
                            .font(.system(size: 14, weight: .semibold))
                    }
                }
                .buttonStyle(OnboardingPrimaryButtonStyle(cornerRadius: 10, horizontalPadding: 16, verticalPadding: 8))

                if let actionHint = section.actionHint {
                    Text(actionHint)
                        .font(.system(size: 14))
                        .foregroundStyle(.white)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } else if let grantedMessage = section.grantedMessage {
                Text(grantedMessage)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.white.opacity(0.05))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(Color.white.opacity(0.08), lineWidth: 1)
        )
    }

    // MARK: - Page 7: Plan / Upgrade

    @ViewBuilder
    private var finalTierPage: some View {
        if usesDirectTrialFlow {
            directTrialSummaryView
                .padding(.horizontal, 24)
                .padding(.vertical, 8)
        } else if licenseService.isPro || licenseService.usesSetappPurchase {
            // Setapp grants access through its membership, so that build never shows a plan picker or price.
            proActivatedView
                .padding(.horizontal, 24)
                .padding(.vertical, 8)
        } else if licenseService.hasExpiredProTrial {
            expiredTrialView
                .padding(.horizontal, 24)
                .padding(.vertical, 8)
        } else {
            selectionView
                .padding(.horizontal, 24)
                .padding(.vertical, 8)
        }
    }

    private var directTrialSummaryView: some View {
        VStack(spacing: 12) {
            Spacer()

            Image(
                systemName: licenseService.hasExpiredProTrial
                    ? "clock.badge.exclamationmark.fill"
                    : "checkmark.seal.fill"
            )
            .font(.system(size: 42))
            .foregroundStyle(
                licenseService.hasExpiredProTrial
                    ? AnyShapeStyle(saneAccentGradient)
                    : AnyShapeStyle(Color.green)
            )

            Text(usesDonationSupport
                ? "You're all set"
                : WelcomeGateDirectTrialCopy.title(
                    isLicensed: licenseService.isPro,
                    isTrialActive: licenseService.isProTrialActive,
                    hasExpiredTrial: licenseService.hasExpiredProTrial
                )
            )
            .font(.system(size: 28, weight: .bold, design: .serif))
            .foregroundStyle(.white)

            Text(directSupport?.welcomeIncludedDetail
                ?? WelcomeGateDirectTrialCopy.message(
                    isLicensed: licenseService.isPro,
                    isTrialActive: licenseService.isProTrialActive,
                    hasExpiredTrial: licenseService.hasExpiredProTrial,
                    daysRemaining: licenseService.proTrialDaysRemaining,
                    appName: appName
                )
            )
            .font(.system(size: 15))
            .foregroundStyle(.white)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)

            if licenseService.hasExpiredProTrial, !usesDonationSupport {
                trialOutcomeCard(
                    title: WelcomeGateDirectTrialCopy.purchaseTitle,
                    subtitle: "One payment — yours forever",
                    features: WelcomeGateDirectTrialCopy.summaryFeatures(directTrialFeatures),
                    isHighlighted: true
                )
                .padding(.horizontal, 20)
                .frame(maxWidth: 420)

                Button(WelcomeGateDirectTrialCopy.purchaseLabel(price: licenseService.displayPriceLabel)) {
                    runSingleOutboundAction {
                        if let url = supportURL {
                            SanePlatform.open(url)
                        }
                        Task.detached {
                            await EventTracker.log(.checkoutClicked, app: appName.lowercased())
                            await EventTracker.log("upsell_clicked_buy", app: appName.lowercased())
                        }
                    }
                }
                .buttonStyle(
                    OnboardingPrimaryButtonStyle(cornerRadius: 10, horizontalPadding: 18, verticalPadding: 9)
                )
                .disabled(outboundActionInFlight)

                Button(licenseService.alternateEntryLabel) {
                    showingLicenseEntry = true
                }
                .buttonStyle(OnboardingSecondaryButtonStyle())
                .font(.system(size: 14))
            }

            Spacer()
        }
    }

    private var proActivatedView: some View {
        VStack(spacing: 10) {
            Spacer()

            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 44))
                .foregroundStyle(.green)

            Text(WelcomeGateCopy.activatedTitle(
                channel: licenseService.distributionChannel,
                usesDonationSupport: usesDonationSupport,
                isTrialActive: licenseService.isProTrialActive
            ))
                .font(.system(size: 28, weight: .bold, design: .serif))
                .foregroundStyle(.white)

            Text(proActivatedMessage)
                .font(.system(size: 15))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            if licenseService.isProTrialActive, !usesDonationSupport {
                Button("Buy Once — \(licenseService.displayPriceLabel)") {
                    runSingleOutboundAction {
                        if let url = supportURL {
                            SanePlatform.open(url)
                        }
                        Task.detached {
                            await EventTracker.log("checkout_clicked", app: appName.lowercased())
                        }
                    }
                }
                .buttonStyle(OnboardingPrimaryButtonStyle(cornerRadius: 10, horizontalPadding: 18, verticalPadding: 9))
                .disabled(outboundActionInFlight)
                .padding(.top, 4)

                if shouldShowCompanionApps {
                    companionAppsView
                        .padding(.top, 6)
                }
            } else {
                Text("— Mr. Sane")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.white)
                    .padding(.top, 2)
            }

            Spacer()
        }
    }

    private var proActivatedMessage: String {
        if let days = licenseService.proTrialDaysRemaining {
            let dayText = days == 1 ? "1 day" : "\(days) days"
            return "\(dayText) remain in your trial. No credit card required.\nA one-time purchase is required after the trial."
        }
        return "All features unlocked.\nI couldn't do this without you."
    }

    private var expiredTrialView: some View {
        VStack(spacing: 12) {
            Spacer()

            Image(systemName: "clock.badge.exclamationmark.fill")
                .font(.system(size: 42))
                .foregroundStyle(saneAccentGradient)

            Text("Your Trial Ended")
                .font(.system(size: 28, weight: .bold, design: .serif))
                .foregroundStyle(.white)

            Text(directSupport?.expiredOpenSourceDetail
                ?? "Your trial has ended. A one-time purchase is required to keep using these tools.")
                .font(.system(size: 15))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            ExpiredTrialSinceUpdateList(updates: sinceTrialUpdates)
                .padding(.horizontal, 20)
                .frame(maxWidth: 420)

            trialOutcomeCard(
                title: directSupport?.expiredCardTitle ?? "Buy Once",
                subtitle: directSupport?.expiredCardSubtitle ?? "One-time — yours forever",
                features: expiredTrialProFeatures,
                isHighlighted: true
            )
            .padding(.horizontal, 20)
            .frame(maxWidth: 420)

            if !licenseService.usesSetappPurchase {
                Button(directSupport?.buttonTitle ?? "Buy \(appName) — \(licenseService.displayPriceLabel)") {
                    runSingleOutboundAction {
                        if let donationURL {
                            SanePlatform.open(donationURL)
                            Task.detached {
                                await EventTracker.log("donate_clicked", app: appName.lowercased())
                            }
                        } else if licenseService.usesAppStorePurchase {
                            Task.detached {
                                await EventTracker.log("app_store_purchase_clicked", app: appName.lowercased())
                            }
                            runStoreAction(.purchase)
                        } else if let url = licenseService.checkoutURL {
                            SanePlatform.open(url)
                            Task.detached {
                                await EventTracker.log(.checkoutClicked, app: appName.lowercased())
                                await EventTracker.log("upsell_clicked_buy", app: appName.lowercased())
                            }
                        }
                    }
                }
                .buttonStyle(OnboardingPrimaryButtonStyle(cornerRadius: 10, horizontalPadding: 18, verticalPadding: 9))
                .disabled(licenseService.isPurchasing || outboundActionInFlight)
            }

            Spacer()
        }
    }

    private var expiredTrialProFeatures: [(icon: String, text: String)] {
        Array(
            proFeatures
                .filter { feature in
                    let text = feature.text.lowercased()
                    return !text.contains("14 days") && !text.contains("everything in basic")
                }
                .prefix(5)
        )
    }

    private func trialOutcomeCard(
        title: String,
        subtitle: String,
        features: [(icon: String, text: String)],
        isHighlighted: Bool
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(isHighlighted ? saneAccentSoft : .white)
                Text(subtitle)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.white)
            }

            Rectangle()
                .fill(Color.white.opacity(0.15))
                .frame(height: 0.5)

            VStack(alignment: .leading, spacing: 4) {
                ForEach(Array(features.enumerated()), id: \.offset) { _, feature in
                    HStack(alignment: .top, spacing: 7) {
                        Image(systemName: feature.icon)
                            .font(.system(size: 14))
                            .foregroundStyle(isHighlighted ? saneAccentSoft : .white)
                            .frame(width: 14)
                        Text(feature.text)
                            .font(.system(size: 14))
                            .foregroundStyle(.white)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, minHeight: 164, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(cardBg)
                .shadow(color: isHighlighted ? saneAccent.opacity(0.18) : .clear, radius: 10, x: 0, y: 4)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(isHighlighted ? saneAccentSoft : saneAccent.opacity(0.2), lineWidth: isHighlighted ? 2 : 1)
        )
    }

    private var shouldShowCompanionApps: Bool {
        !licenseService.usesAppStorePurchase && !licenseService.usesSetappPurchase && !companionApps.isEmpty
    }

    private var companionApps: [CompanionApp] {
        switch appName.lowercased() {
        case "saneclick":
            [
                companion("SaneBar", "Hide menu bar clutter fast", "https://sanebar.com?ref=saneclick-app"),
                companion("SaneClip", "Save clipboard history privately", "https://saneclip.com?ref=saneclick-app"),
                companion("SaneHosts", "Block ads and trackers across your Mac", "https://sanehosts.com?ref=saneclick-app")
            ]
        case "saneclip":
            [
                companion("SaneBar", "Hide menu bar clutter fast", "https://sanebar.com?ref=saneclip-app"),
                companion("SaneClick", "Add useful right-click actions", "https://saneclick.com?ref=saneclip-app"),
                companion("SaneHosts", "Block ads and trackers across your Mac", "https://sanehosts.com?ref=saneclip-app")
            ]
        case "sanehosts":
            [
                companion("SaneBar", "Hide menu bar clutter fast", "https://sanebar.com?ref=sanehosts-app"),
                companion("SaneClick", "Add useful right-click actions", "https://saneclick.com?ref=sanehosts-app"),
                companion("SaneClip", "Save clipboard history privately", "https://saneclip.com?ref=sanehosts-app")
            ]
        default:
            []
        }
    }

    private func companion(_ name: String, _ detail: String, _ url: String) -> CompanionApp {
        let theme = companionTheme(for: name)
        return CompanionApp(
            name: name,
            detail: detail,
            iconResourceName: theme.iconResourceName,
            accent: theme.accent,
            url: URL(string: url)!
        )
    }

    private func companionTheme(for name: String) -> (iconResourceName: String, accent: Color) {
        switch name.lowercased() {
        case "sanebar":
            ("SaneBarIcon", Color(red: 0.22, green: 0.78, blue: 0.92))
        case "saneclick":
            ("SaneClickIcon", Color(red: 0.38, green: 0.70, blue: 1.00))
        case "saneclip":
            ("SaneClipIcon", Color(red: 0.63, green: 0.66, blue: 1.00))
        case "sanehosts":
            ("SaneHostsIcon", Color(red: 0.37, green: 0.86, blue: 0.58))
        default:
            ("SaneBarIcon", saneAccent)
        }
    }

    private var companionAppsView: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("More helpful SaneApps")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)

                Text("for this Mac")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.white)
            }

            HStack(spacing: 8) {
                ForEach(companionApps) { app in
                    CompanionAppCard(app: app) {
                        runSingleOutboundAction {
                            SanePlatform.open(app.url)
                        }
                    }
                }
            }
        }
        .frame(maxWidth: 560)
    }

    private var selectionView: some View {
        VStack(spacing: 10) {
            (Text("Choose").foregroundStyle(saneAccentGradient) + Text(" Your Plan"))
                .font(.system(size: 28, weight: .bold, design: .serif))
                .foregroundStyle(.white)

            HStack(alignment: .top, spacing: 14) {
                selectableTierCard(
                    tier: .pro,
                    title: resolvedProTierTitle,
                    price: resolvedProTierPrice,
                    features: proFeatures,
                    actions: {
                        AnyView(proTierActions)
                    }
                )

                selectableTierCard(
                    tier: .free,
                    title: freeTierTitle,
                    price: freeTierPrice,
                    features: freeFeatures
                )
            }
            .padding(.horizontal, 20)
        }
    }

    private var proTierActions: some View {
        VStack(spacing: 6) {
            if licenseService.usesSetappPurchase {
                Text("Included with Setapp")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
            } else {
                Button {
                    runSingleOutboundAction {
                        if licenseService.usesAppStorePurchase {
                            Task.detached {
                                await EventTracker.log("app_store_purchase_clicked", app: appName.lowercased())
                            }
                            runStoreAction(.purchase)
                        } else if let url = licenseService.checkoutURL {
                            SanePlatform.open(url)
                            Task.detached {
                                await EventTracker.log(.checkoutClicked, app: appName.lowercased())
                                await EventTracker.log("upsell_clicked_buy", app: appName.lowercased())
                            }
                        }
                    }
                } label: {
                    Text(licenseService.isPurchasing ? "Processing..." : "Buy \(appName) — \(licenseService.displayPriceLabel)")
                        .font(.system(size: 14, weight: .semibold))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(OnboardingPrimaryButtonStyle(cornerRadius: 9, horizontalPadding: 14, verticalPadding: 7))
                .disabled(licenseService.isPurchasing || outboundActionInFlight)
            }

            if licenseService.usesAppStorePurchase {
                Button("Restore Purchases") {
                    runStoreAction(.restore)
                }
                .buttonStyle(OnboardingSecondaryButtonStyle())
                .font(.system(size: 14))
                .disabled(licenseService.isPurchasing)
            } else if licenseService.usesSetappPurchase {
                Text("Access is managed by Setapp.")
                    .font(.system(size: 14))
                    .foregroundStyle(.white)
            } else {
                Button(licenseService.alternateEntryLabel) {
                    showingLicenseEntry = true
                }
                .buttonStyle(OnboardingSecondaryButtonStyle())
                .font(.system(size: 14))
            }
        }
    }

    private func selectableTierCard(
        tier: Tier,
        title: String,
        price: String? = nil,
        features: [(icon: String, text: String)],
        actions: (() -> AnyView)? = nil
    ) -> some View {
        let isSelected = selectedTier == tier
        let isPro = tier == .pro

        return VStack(spacing: 8) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(isPro ? saneAccentSoft : .white)
                    if let price {
                        Text(price)
                            .font(.system(size: 14))
                            .foregroundStyle(.white)
                    }
                }
                Spacer()
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 18))
                    .foregroundStyle(isSelected ? (isPro ? saneAccentSoft : .white) : .white)
            }

            Rectangle()
                .fill(Color.white.opacity(0.15))
                .frame(height: 0.5)

            VStack(alignment: .leading, spacing: 4) {
                ForEach(Array(features.enumerated()), id: \.offset) { _, feature in
                    HStack(alignment: .top, spacing: 7) {
                        Image(systemName: feature.icon)
                            .font(.system(size: 14))
                            .foregroundStyle(isPro ? saneAccentSoft : .white)
                            .frame(width: 14)
                        Text(feature.text)
                            .font(.system(size: 14))
                            .foregroundStyle(.white)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            if let actions {
                Rectangle()
                    .fill(Color.white.opacity(0.1))
                    .frame(height: 0.5)
                    .padding(.top, 4)

                actions()
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .top)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(cardBg)
                .shadow(color: isSelected ? saneAccent.opacity(0.18) : .clear, radius: 10, x: 0, y: 4)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(
                    isSelected
                        ? (isPro ? saneAccentSoft : Color.white.opacity(0.8))
                        : saneAccent.opacity(0.2),
                    lineWidth: isSelected ? 2 : 1
                )
        )
        .contentShape(Rectangle())
        .onTapGesture {
            withAnimation(.easeInOut(duration: 0.2)) {
                selectedTier = tier
            }
        }
    }

    // MARK: - Controls

    private var bottomControls: some View {
        HStack {
            if currentPage > 0 {
                Button("Back") {
                    navigateForward = false
                    withAnimation(.easeInOut(duration: 0.3)) {
                        currentPage = max(0, currentPage - 1)
                    }
                }
                .buttonStyle(.plain)
                .foregroundStyle(.white)
                .font(.system(size: 14))
            }

            Spacer()

            if currentPage < totalPages - 1 {
                Button("Next") {
                    navigateForward = true
                    withAnimation(.easeInOut(duration: 0.3)) {
                        currentPage = min(totalPages - 1, currentPage + 1)
                    }
                }
                .buttonStyle(OnboardingPrimaryButtonStyle())
                .accessibilityLabel("Next")
                .accessibilityIdentifier("welcome-next")
                .accessibilityAddTraits(.isButton)
            } else {
                HStack(spacing: 10) {
                    if let secondaryCompletionActionLabel {
                        Button(secondaryCompletionActionLabel) {
                            completeOnboarding(useSecondaryAction: true)
                        }
                        .buttonStyle(SaneActionButtonStyle())
                        .controlSize(.regular)
                        .font(.system(size: 14, weight: .medium))
                        .disabled(licenseService.isPurchasing)
                        .accessibilityIdentifier(secondaryCompletionAccessibilityIdentifier ?? "")
                    }

                    Button(finalPrimaryButtonLabel) {
                        completeOnboarding()
                    }
                    .buttonStyle(OnboardingPrimaryButtonStyle(cornerRadius: 10, horizontalPadding: 20, verticalPadding: 9))
                    .disabled(licenseService.isPurchasing)
                }
            }
        }
    }

    private var finalPrimaryButtonLabel: String {
        if usesDonationSupport {
            return "Start Using \(appName)"
        }
        if usesDirectTrialFlow {
            return WelcomeGateDirectTrialCopy.completionLabel(
                isLicensed: licenseService.isPro,
                isTrialActive: licenseService.isProTrialActive,
                hasExpiredTrial: licenseService.hasExpiredProTrial,
                appName: appName
            )
        }
        if !licenseService.isPro, licenseService.hasExpiredProTrial {
            return "Buy \(appName)"
        }
        return WelcomeGateFlowPolicy.finalPrimaryButtonLabel(
            isPro: licenseService.isPro,
            selectedTier: selectedTier,
            channel: licenseService.distributionChannel
        )
    }

    private func runSingleOutboundAction(_ action: @escaping () -> Void) {
        guard !outboundActionInFlight else { return }
        outboundActionInFlight = true
        action()
        Task {
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            await MainActor.run {
                outboundActionInFlight = false
            }
        }
    }

    private func completeOnboarding(useSecondaryAction: Bool = false) {
        if useSecondaryAction {
            onSecondaryCompletion?()
            Task.detached {
                await EventTracker.logOnce(.onboardingCompleted, app: appName.lowercased())
            }
            onComplete?()
            dismiss()
            return
        }

        if usesDirectTrialFlow {
            if !usesDonationSupport, licenseService.hasExpiredProTrial, let url = supportURL {
                runSingleOutboundAction {
                    SanePlatform.open(url)
                    Task.detached {
                        await EventTracker.log("checkout_clicked", app: appName.lowercased())
                        await EventTracker.log("upsell_clicked_buy", app: appName.lowercased())
                    }
                }
                return
            }
            Task.detached {
                await EventTracker.logOnce(.onboardingCompleted, app: appName.lowercased())
            }
            onComplete?()
            dismiss()
            return
        }

        switch WelcomeGateFlowPolicy.finalPrimaryAction(
            isPro: licenseService.isPro,
            selectedTier: selectedTier,
            channel: licenseService.distributionChannel
        ) {
        case _ where !licenseService.isPro && licenseService.hasExpiredProTrial:
            break
        case .purchasePro:
            if licenseService.usesAppStorePurchase {
                runSingleOutboundAction {
                    Task.detached {
                        await EventTracker.log("app_store_purchase_clicked", app: appName.lowercased())
                    }
                    runStoreAction(.purchase)
                }
                return
            }
        case .openCheckout:
            if let url = supportURL {
                runSingleOutboundAction {
                    SanePlatform.open(url)
                    Task.detached {
                        await EventTracker.log(usesDonationSupport ? "donate_clicked" : "checkout_clicked", app: appName.lowercased())
                        await EventTracker.log(usesDonationSupport ? "donate_clicked" : "upsell_clicked_buy", app: appName.lowercased())
                    }
                }
            }
        case .complete:
            break
        }
        Task.detached {
            await EventTracker.logOnce(.onboardingCompleted, app: appName.lowercased())
        }
        onComplete?()
        dismiss()
    }

    // MARK: - Shared UI Helpers

    private func onboardingStepCard(
        title: String,
        rows: [(String, String)]
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            gradientLeadingWordText(title)
                .font(.system(size: 16, weight: .semibold))

            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    HStack(alignment: .top, spacing: 8) {
                        Text(row.0)
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 19, height: 19)
                            .background(
                                Circle()
                                    .fill(saneAccentDeep.opacity(0.8))
                                    .overlay(
                                        Circle()
                                            .stroke(saneAccent.opacity(0.7), lineWidth: 1)
                                    )
                            )
                        Text(row.1)
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(.white)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(cardBg)
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(saneAccent.opacity(0.24), lineWidth: 1)
                )
                .shadow(color: saneAccentDeep.opacity(0.16), radius: 8, x: 0, y: 3)
        )
    }

    private func onboardingResultCard(
        title: String,
        bullets: [String]
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            gradientLeadingWordText(title)
                .font(.system(size: 16, weight: .semibold))

            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(bullets.enumerated()), id: \.offset) { _, bullet in
                    HStack(alignment: .top, spacing: 8) {
                        Circle()
                            .fill(saneAccentSoft)
                            .frame(width: 5, height: 5)
                            .padding(.top, 5)
                        Text(bullet)
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(.white)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(cardBg)
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(saneAccent.opacity(0.24), lineWidth: 1)
                )
                .shadow(color: saneAccentDeep.opacity(0.16), radius: 8, x: 0, y: 3)
        )
    }

    private func gradientLeadingWordText(_ title: String) -> Text {
        let parts = title.split(separator: " ", maxSplits: 1, omittingEmptySubsequences: true)
        if parts.count == 2 {
            return Text(String(parts[0])).foregroundStyle(saneAccentGradient) + Text(" \(parts[1])").foregroundStyle(.white)
        }
        return Text(title).foregroundStyle(saneAccentGradient)
    }

    private func advancedFeatureTile(
        title: String,
        subtitle: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "sparkles")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(saneAccentSoft)
                gradientLeadingWordText(title)
                    .font(.system(size: 16, weight: .semibold))
            }

            Text(subtitle)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, minHeight: 98, alignment: .topLeading)
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(cardBg)
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(saneAccent.opacity(0.24), lineWidth: 1)
                )
                .shadow(color: saneAccentDeep.opacity(0.14), radius: 6, x: 0, y: 2)
        )
    }

    private func quickChip(icon: String, text: String, accented: Bool = false) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
            Text(text)
                .font(.system(size: 14, weight: .semibold))
        }
        .foregroundStyle(accented ? saneAccentSoft : .white)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(accented ? saneAccentDeep.opacity(0.4) : cardBg)
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(accented ? saneAccent.opacity(0.55) : saneAccent.opacity(0.2), lineWidth: 1)
                )
        )
    }

    private func featureCard(
        title: String,
        subtitle: String,
        features: [(icon: String, text: String)],
        columns: Int = 1,
        compact: Bool = true
    ) -> some View {
        let titleSize: CGFloat = compact ? 16 : 19
        let subtitleSize: CGFloat = compact ? 14 : 15
        let bodySize: CGFloat = compact ? 14 : 16
        let iconSize: CGFloat = compact ? 12 : 14
        let rowSpacing: CGFloat = compact ? 8 : 12

        return VStack(alignment: .leading, spacing: compact ? 10 : 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: titleSize, weight: .semibold))
                    .foregroundStyle(.white)
                Text(subtitle)
                    .font(.system(size: subtitleSize, weight: .medium))
                    .foregroundStyle(.white)
            }

            if columns <= 1 {
                ForEach(Array(features.enumerated()), id: \.offset) { _, feature in
                    HStack(alignment: .top, spacing: rowSpacing) {
                        Image(systemName: feature.icon)
                            .font(.system(size: iconSize, weight: .semibold))
                            .foregroundStyle(saneAccentSoft)
                            .frame(width: compact ? 14 : 16)
                        Text(feature.text)
                            .font(.system(size: bodySize, weight: .medium))
                            .foregroundStyle(.white)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            } else {
                let chunkSize = max(1, (features.count + columns - 1) / columns)
                HStack(alignment: .top, spacing: compact ? 18 : 24) {
                    ForEach(0 ..< columns, id: \.self) { col in
                        VStack(alignment: .leading, spacing: rowSpacing) {
                            ForEach(Array(features.dropFirst(col * chunkSize).prefix(chunkSize).enumerated()), id: \.offset) { _, feature in
                                HStack(alignment: .top, spacing: rowSpacing) {
                                    Image(systemName: feature.icon)
                                        .font(.system(size: iconSize, weight: .semibold))
                                        .foregroundStyle(saneAccentSoft)
                                        .frame(width: compact ? 14 : 16)
                                    Text(feature.text)
                                        .font(.system(size: bodySize, weight: .medium))
                                        .foregroundStyle(.white)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(compact ? 14 : 18)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(cardBg)
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(saneAccent.opacity(0.24), lineWidth: 1)
                )
                .shadow(color: saneAccentDeep.opacity(0.16), radius: 8, x: 0, y: 3)
        )
    }

    private func permissionLine(icon: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 18))
                .foregroundStyle(saneAccent)
                .frame(width: 28)
            Text(text)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var onboardingBackground: some View {
        ZStack {
            SaneGradientBackground()

            RadialGradient(
                colors: [saneAccentDeep.opacity(0.14), Color.clear],
                center: .top,
                startRadius: 50,
                endRadius: 400
            )

            LinearGradient(
                colors: [
                    Color.blue.opacity(0.06),
                    Color.indigo.opacity(0.04),
                    Color.clear
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }
}

private struct PromisePillarCard: View {
    let icon: String
    let color: Color
    let title: String
    let lines: [String]

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 30))
                .foregroundStyle(color)
            Text(title)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(.white)

            VStack(alignment: .leading, spacing: 8) {
                ForEach(lines, id: \.self) { line in
                    HStack(alignment: .top, spacing: 5) {
                        Image(systemName: "checkmark")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(.green)
                            .frame(width: 12)
                            .padding(.top, 2)
                        Text(line)
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(.white)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, minHeight: 188, alignment: .top)
        .padding(.vertical, 12)
        .padding(.horizontal, 12)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(cardBg)
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(saneAccent.opacity(0.24), lineWidth: 1)
                )
                .shadow(color: saneAccentDeep.opacity(0.16), radius: 8, x: 0, y: 3)
        )
    }
}

// MARK: - Welcome Window (standalone for menu bar apps)

// Creates a standalone NSWindow for the welcome screen.
// Used by menu bar apps (SaneClip, etc.) that don't have a main WindowGroup.
#if os(macOS)
    @MainActor
    public enum WelcomeWindow {
        private static var window: NSWindow?
        private static var delegate: WindowDelegate?
        private static var priorActivationPolicy: NSApplication.ActivationPolicy?

        public static func show(
            appName: String,
            appIcon: String,
            freeFeatures: [(icon: String, text: String)],
            proFeatures: [(icon: String, text: String)],
            permissionConfig: WelcomeGatePermissionConfig? = nil,
            licenseService: LicenseService,
            initialPage: Int = 0,
            onPageChange: ((Int) -> Void)? = nil,
            onDismiss: @escaping () -> Void = {}
        ) {
            if let existingWindow = window {
                if existingWindow.isMiniaturized {
                    existingWindow.deminiaturize(nil)
                }
                existingWindow.collectionBehavior = existingWindow.collectionBehavior.union([.moveToActiveSpace])
                existingWindow.orderFrontRegardless()
                existingWindow.makeKeyAndOrderFront(nil)
                NSApp.activate(ignoringOtherApps: true)
                return
            }

            if NSApp.activationPolicy() != .regular {
                priorActivationPolicy = NSApp.activationPolicy()
                NSApp.setActivationPolicy(.regular)
            }

            NSApp.activate(ignoringOtherApps: true)

            let welcomeView = WelcomeGateView(
                appName: appName,
                appIcon: appIcon,
                freeFeatures: freeFeatures,
                proFeatures: proFeatures,
                permissionConfig: permissionConfig,
                licenseService: licenseService,
                initialPage: initialPage,
                onPageChange: onPageChange
            )

            let hostingView = NSHostingView(rootView: welcomeView)

            let appSlug = appName.lowercased().replacingOccurrences(of: " ", with: "")
            let frameSize = WelcomeGateLayoutPolicy.frameSize(appSlug: appSlug)

            let win = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: frameSize.width, height: frameSize.height),
                styleMask: [.titled, .closable, .fullSizeContentView],
                backing: .buffered,
                defer: false
            )
            win.contentView = hostingView
            win.appearance = NSAppearance(named: .darkAqua)
            win.title = "Welcome to \(appName)"
            win.titleVisibility = .hidden
            win.titlebarAppearsTransparent = true
            win.isMovableByWindowBackground = true
            win.backgroundColor = SaneWindowContentSync.fillColor
            win.isReleasedWhenClosed = false
            win.collectionBehavior = win.collectionBehavior.union([.moveToActiveSpace])
            win.center()

            let windowDelegate = WindowDelegate(onClose: {
                window = nil
                WelcomeWindow.delegate = nil
                if let priorPolicy = priorActivationPolicy {
                    NSApp.setActivationPolicy(priorPolicy)
                    priorActivationPolicy = nil
                }
                onDismiss()
            })
            win.delegate = windowDelegate
            WelcomeWindow.delegate = windowDelegate

            win.orderFrontRegardless()
            win.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)

            window = win
        }

        public static func close() {
            window?.close()
            window = nil
            delegate = nil
        }

        private final class WindowDelegate: NSObject, NSWindowDelegate, @unchecked Sendable {
            let onClose: () -> Void
            init(onClose: @escaping () -> Void) {
                self.onClose = onClose
            }

            func windowWillClose(_: Notification) {
                DispatchQueue.main.async { self.onClose() }
            }
        }
    }
#endif
