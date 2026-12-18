#if os(macOS)
    import AppKit
    import SwiftUI

    /// Standardized About section for SaneApps settings views.
    ///
    /// Provides: app identity, trust messaging, and a compact action grid
    /// for the most common destinations.
    ///
    /// ```swift
    /// SaneAboutView(
    ///     appName: "SaneBar",
    ///     githubRepo: "SaneBar",
    ///     diagnosticsService: myDiagnosticsService,
    ///     licenses: [
    ///         .init(name: "Dependency Name", url: "https://example.com", text: "License summary..."),
    ///         .init(name: "Another Dependency", url: "https://example.com", text: "License summary...")
    ///     ]
    /// )
    /// ```
    public struct SaneAboutView: View {
        public struct ActionLink: Sendable {
            public let title: String
            public let url: URL

            public init(title: String, url: URL) {
                self.title = title
                self.url = url
            }
        }

        public struct Labels: Sendable {
            public let githubButtonTitle: String
            public let licensesButtonTitle: String
            public let reportBugButtonTitle: String
            public let viewIssuesButtonTitle: String
            public let trustPrefix: String
            public let trustSuffix: String
            public let secondaryTrustLine: String
            public let licenseSourceLabel: String
            public let openSourceButtonTitle: String
            public let licensesSheetTitle: String
            public let doneButtonTitle: String
            public let moreAppsButtonTitle: String

            public init(
                githubButtonTitle: String,
                licensesButtonTitle: String,
                reportBugButtonTitle: String,
                viewIssuesButtonTitle: String,
                trustPrefix: String,
                trustSuffix: String,
                secondaryTrustLine: String,
                licenseSourceLabel: String,
                openSourceButtonTitle: String,
                licensesSheetTitle: String,
                doneButtonTitle: String,
                moreAppsButtonTitle: String
            ) {
                self.githubButtonTitle = githubButtonTitle
                self.licensesButtonTitle = licensesButtonTitle
                self.reportBugButtonTitle = reportBugButtonTitle
                self.viewIssuesButtonTitle = viewIssuesButtonTitle
                self.trustPrefix = trustPrefix
                self.trustSuffix = trustSuffix
                self.secondaryTrustLine = secondaryTrustLine
                self.licenseSourceLabel = licenseSourceLabel
                self.openSourceButtonTitle = openSourceButtonTitle
                self.licensesSheetTitle = licensesSheetTitle
                self.doneButtonTitle = doneButtonTitle
                self.moreAppsButtonTitle = moreAppsButtonTitle
            }

            public static let `default` = Labels(
                githubButtonTitle: String(localized: "saneui.about.github_button_title", defaultValue: "GitHub", bundle: .module),
                licensesButtonTitle: String(localized: "saneui.about.licenses_button_title", defaultValue: "Licenses", bundle: .module),
                reportBugButtonTitle: String(localized: "saneui.about.report_bug_button_title", defaultValue: "Report a Bug", bundle: .module),
                viewIssuesButtonTitle: String(localized: "saneui.about.view_issues_button_title", defaultValue: "View Issues", bundle: .module),
                trustPrefix: SaneAboutViewPolicy.primaryTrustPrefix,
                trustSuffix: SaneAboutViewPolicy.primaryTrustSuffix,
                secondaryTrustLine: SaneAboutViewPolicy.secondaryTrustLine,
                licenseSourceLabel: String(localized: "saneui.about.license_source_label", defaultValue: "Source", bundle: .module),
                openSourceButtonTitle: String(localized: "saneui.about.open_source_button_title", defaultValue: "Open Source", bundle: .module),
                licensesSheetTitle: String(localized: "saneui.about.licenses_sheet_title", defaultValue: "Third-Party Licenses", bundle: .module),
                doneButtonTitle: String(localized: "saneui.about.done_button_title", defaultValue: "Done", bundle: .module),
                moreAppsButtonTitle: String(localized: "saneui.about.more_apps_button_title", defaultValue: "More Apps", bundle: .module)
            )
        }

        private let appName: String
        private let githubRepo: String
        private let diagnosticsService: SaneDiagnosticsService?
        private let licenses: [LicenseEntry]
        private let feedbackExtraAttachments: [(icon: String, label: String)]
        private let primaryAction: ActionLink?
        private let supportAction: ActionLink?
        private let labels: Labels
        private let versionLineText: String?
        private let identitySymbolName: String?
        private let identitySymbolColor: Color

        @State private var activeSheet: SheetDestination?

        private enum SheetDestination: String, Identifiable {
            case licenses
            case feedback

            var id: String {
                rawValue
            }
        }

        /// A third-party license entry shown in the Licenses popover.
        public struct LicenseEntry: Identifiable {
            public let id = UUID()
            public let name: String
            public let url: String
            public let text: String

            public init(name: String, url: String, text: String) {
                self.name = name
                self.url = url
                self.text = text
            }
        }

        /// Create a standardized About view.
        /// - Parameters:
        ///   - appName: Display name (e.g. "SaneBar")
        ///   - githubRepo: GitHub repo name under sane-apps org (e.g. "SaneBar")
        ///   - diagnosticsService: If provided, enables the "Report a Bug" button with full diagnostics.
        ///     If nil, "Report a Bug" links directly to GitHub Issues.
        ///   - licenses: Third-party licenses to display in the Licenses popover.
        ///   - feedbackExtraAttachments: Extra items for the feedback form's "We'll automatically attach" list.
        public init(
            appName: String,
            githubRepo: String,
            diagnosticsService: SaneDiagnosticsService? = nil,
            licenses: [LicenseEntry] = [],
            feedbackExtraAttachments: [(icon: String, label: String)] = [],
            primaryAction: ActionLink? = nil,
            supportAction: ActionLink? = nil,
            labels: Labels = .default,
            versionLineText: String? = nil,
            identitySymbolName: String? = nil,
            identitySymbolColor: Color = .saneAccent
        ) {
            self.appName = appName
            self.githubRepo = githubRepo
            self.diagnosticsService = diagnosticsService
            self.licenses = licenses
            self.feedbackExtraAttachments = feedbackExtraAttachments
            self.primaryAction = primaryAction
            self.supportAction = supportAction
            self.labels = labels
            self.versionLineText = versionLineText
            self.identitySymbolName = identitySymbolName
            self.identitySymbolColor = identitySymbolColor
        }

        public var body: some View {
            SaneSettingsPage {
                HStack(alignment: .center, spacing: 16) {
                    identityView

                    VStack(alignment: .leading, spacing: 8) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(appName)
                                .font(.system(size: 22, weight: .bold))
                                .foregroundStyle(.white)

                            Text(SaneAboutViewPolicy.versionLine(bundle: .main, override: versionLineText))
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(.white)
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            Text("\(labels.trustPrefix) ")
                                .fontWeight(.medium) +
                                Text(Image(systemName: "heart.fill"))
                                .foregroundStyle(.pink)
                                .fontWeight(.medium) +
                                Text(" \(labels.trustSuffix)")
                                .fontWeight(.medium)

                            Text(labels.secondaryTrustLine)
                        }
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.leading)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                CompactSection("Links") {
                    // Setapp review: no links that lead users outside Setapp
                    // (GitHub, saneapps.com, Issues). Keep in-app rows only.
                    let showsExternalLinks = SaneAboutViewPolicy.showsExternalLinks()
                    if showsExternalLinks {
                        CompactRow(primaryAction?.title ?? labels.githubButtonTitle, icon: "link") {
                            ActionButton("Open", icon: "arrow.up.right", style: .secondary) {
                                openURL(primaryAction?.url ?? SaneAboutViewPolicy.repositoryURL(githubRepo: githubRepo))
                            }
                        }
                        CompactDivider()
                        CompactRow(labels.moreAppsButtonTitle, icon: "square.grid.2x2") {
                            ActionButton("Open", icon: "arrow.up.right", style: .secondary) {
                                openURL(SaneAboutViewPolicy.moreAppsURL)
                            }
                        }
                        CompactDivider()
                    }
                    if !licenses.isEmpty {
                        CompactRow(labels.licensesButtonTitle, icon: "doc.text") {
                            ActionButton("View", icon: "doc.text", style: .secondary) {
                                activeSheet = .licenses
                            }
                        }
                        CompactDivider()
                    }
                    CompactRow(labels.reportBugButtonTitle, icon: "ladybug") {
                        ActionButton("Report", icon: "ladybug", style: .secondary) {
                            openBugReporter()
                        }
                    }
                    if showsExternalLinks {
                        CompactDivider()
                        CompactRow(supportAction?.title ?? labels.viewIssuesButtonTitle, icon: "arrow.up.right.square") {
                            ActionButton("Open", icon: "arrow.up.right", style: .secondary) {
                                openURL(supportAction?.url ?? SaneAboutViewPolicy.issuesURL(githubRepo: githubRepo))
                            }
                        }
                    }
                    if SaneAboutViewPolicy.showsDonate(), let support = SaneDirectSupportCopy.current {
                        CompactDivider()
                        CompactRow(support.aboutRowTitle, icon: "heart.fill", iconColor: .pink) {
                            SaneStickyDonateButton()
                        }
                    }
                }
            }
            .sheet(item: $activeSheet) { destination in
                switch destination {
                case .licenses:
                    licensesPopover
                case .feedback:
                    if let diagnosticsService {
                        SaneFeedbackView(
                            diagnosticsService: diagnosticsService,
                            extraAttachments: feedbackExtraAttachments
                        )
                    }
                }
            }
        }

        @ViewBuilder
        private var identityView: some View {
            if let identitySymbolName {
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [
                                    identitySymbolColor.opacity(0.82),
                                    identitySymbolColor.opacity(0.34)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 64, height: 64)
                        .overlay(
                            Circle()
                                .stroke(Color.white.opacity(0.18), lineWidth: 1)
                        )
                        .shadow(color: .black.opacity(0.18), radius: 8, x: 0, y: 4)

                    Image(systemName: identitySymbolName)
                        .font(.system(size: 26, weight: .semibold))
                        .foregroundStyle(.white)
                }
            } else {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .frame(width: 64, height: 64)
                    .shadow(color: .black.opacity(0.1), radius: 6, x: 0, y: 4)
            }
        }

        private func openBugReporter() {
            if diagnosticsService != nil {
                activeSheet = .feedback
                return
            }

            if !SaneAboutViewPolicy.showsExternalLinks() {
                openURL(SaneDiagnosticReport.supportEmailURL(subject: "\(appName) problem"))
                return
            }

            // Never fall back to supportAction. Bug reports go to Issues.
            openURL(SaneAboutViewPolicy.issuesURL(githubRepo: githubRepo))
        }

        private func openURL(_ url: URL?) {
            guard let url else { return }
            NSWorkspace.shared.open(url)
        }

        // MARK: - Licenses Popover

        private var licensesPopover: some View {
            ZStack {
                SaneGradientBackground(style: .panel)
                    .ignoresSafeArea()

                VStack(spacing: 0) {
                    HStack {
                        Text(labels.licensesSheetTitle)
                            .font(.headline)
                            .foregroundStyle(.white)
                        Spacer()
                        Button(labels.doneButtonTitle) {
                            activeSheet = nil
                        }
                        .buttonStyle(SaneActionButtonStyle())
                        .controlSize(.small)
                        .keyboardShortcut(.defaultAction)
                    }
                    .padding()

                    Divider()

                    ScrollView {
                        VStack(alignment: .leading, spacing: 16) {
                            ForEach(licenses) { license in
                                CompactSection(license.name, icon: "doc.text", iconColor: .cyan) {
                                    if SaneAboutViewPolicy.showsExternalLinks() {
                                        CompactRow(labels.licenseSourceLabel) {
                                            Button(labels.openSourceButtonTitle) {
                                                openURL(URL(string: license.url))
                                            }
                                            .buttonStyle(SaneActionButtonStyle())
                                            .controlSize(.small)
                                        }
                                        CompactDivider()
                                    }
                                    Text(license.text)
                                        .font(.system(size: 14, design: .monospaced))
                                        .foregroundStyle(.white)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 10)
                                        .textSelection(.enabled)
                                }
                            }
                        }
                        .padding()
                    }
                }
            }
            .frame(width: 540, height: 460)
        }
    }

    enum SaneAboutViewPolicy {
        static let primaryTrustPrefix = String(localized: "saneui.about.trust_prefix", defaultValue: "Made with", bundle: .module)
        static let primaryTrustSuffix = String(localized: "saneui.about.trust_suffix", defaultValue: "in the USA", bundle: .module)
        static let secondaryTrustLine = String(localized: "saneui.about.secondary_trust_line", defaultValue: "On-Device by Default · No Personal Data", bundle: .module)

        static func repositoryURL(githubRepo: String) -> URL? {
            URL(string: "https://github.com/sane-apps/\(githubRepo)")
        }

        static func issuesURL(githubRepo: String) -> URL? {
            URL(string: "https://github.com/sane-apps/\(githubRepo)/issues")
        }

        static let moreAppsURL = URL(string: "https://saneapps.com")!

        static func showsDonate(bundle: Bundle = .main) -> Bool {
            let channel = LicenseService.runtimeDistributionChannel(bundle: bundle) ?? .direct
            return channel == .direct
        }

        /// Setapp's review guidelines forbid leading users outside Setapp,
        /// so Setapp builds hide the GitHub, More Apps and Issues rows.
        static func showsExternalLinks(channel: SaneDistributionChannel) -> Bool {
            channel != .setapp
        }

        static func showsExternalLinks(bundle: Bundle = .main) -> Bool {
            showsExternalLinks(channel: LicenseService.runtimeDistributionChannel(bundle: bundle) ?? .direct)
        }

        static func showsSupportSection(channel: SaneDistributionChannel) -> Bool {
            channel.showsSupportSection
        }

        static func showsSupportSection(usesAppStoreBuild: Bool) -> Bool {
            showsSupportSection(channel: usesAppStoreBuild ? .appStore : .direct)
        }

        static func versionLine(bundle: Bundle = .main, override: String? = nil) -> String {
            if let override, !override.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return override
            }

            if let version = bundle.infoDictionary?["CFBundleShortVersionString"] as? String,
               !version.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                let format = String(localized: "saneui.about.version_line_format", defaultValue: "Version %@", bundle: .module)
                return String(format: format, version)
            }

            return String(localized: "saneui.about.shared_source_fallback", defaultValue: "Shared Source of Truth", bundle: .module)
        }
    }
#endif
