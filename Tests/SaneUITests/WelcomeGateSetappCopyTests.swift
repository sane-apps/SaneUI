#if os(macOS)
    import AppKit
    import Foundation
    @testable import SaneUI
    import SwiftUI
    import Testing
import Vision

    /// Setapp is a subscription service. Its review rejects apps that talk about paying once, having no
    /// subscription, trials, prices, or other ways to buy. These tests mount the real onboarding view on
    /// every page, read back the text it renders through accessibility, and fail if the Setapp build
    /// shows any of that. The direct build must keep its current wording, which also proves the text
    /// reader works (an empty read would fail the direct checks).
    @Suite("Welcome gate — Setapp shows no pricing or subscription claims", .serialized)
    @MainActor
    struct WelcomeGateSetappCopyTests {
        /// Lower-cased fragments a Setapp customer must never see in onboarding.
        static let bannedInSetapp = [
            "pay once", "yours forever", "subscription", "buy", "purchase", "donat", "sponsor",
            "license key", "licence key", "trial", "$", "price", "app store", "free", "one-time",
            "one payment", "checkout", "upgrade"
        ]

        static let apps = ["SaneHosts", "SaneClick", "SaneVideo", "SaneClip"]

        // MARK: - Copy functions

        @Test("Direct and App Store copy fits paid and free apps")
        func directCopyFitsPaidAndFreeApps() {
            #expect(WelcomeGateCopy.walkthroughDetail(appName: "SaneHosts")
                == "See how SaneHosts works, what's included,\nand what stays on your device.")
            for channel in [SaneDistributionChannel.direct, .appStore] {
                #expect(SanePromiseView.loveLines(for: channel, isFree: true)
                    == ["Built to serve you.", "Free. Every feature included.", "No subscriptions. No ads."])
                #expect(SanePromiseView.loveLines(for: channel, isFree: false)
                    == ["Built to serve you.", "Pay once, yours forever.", "No subscriptions. No ads."])
                #expect(WelcomeGateCopy.activatedTitle(channel: channel, usesDonationSupport: false, isTrialActive: false)
                    == "You're all set")
                #expect(WelcomeGateCopy.activatedTitle(channel: channel, usesDonationSupport: false, isTrialActive: true)
                    == "Enjoy Your Trial")
                #expect(WelcomeGateCopy.activatedTitle(channel: channel, usesDonationSupport: true, isTrialActive: false)
                    == "You're all set")
            }
        }

        @Test("Setapp copy is neutral")
        func setappCopyNeutral() {
            let lines = SanePromiseView.loveLines(for: .setapp, isFree: true)
            #expect(lines == ["Built to serve you.", "Every feature included.", "No ads."])
            var texts = lines
            texts.append(WelcomeGateCopy.walkthroughDetail(appName: "SaneHosts"))
            for trial in [false, true] {
                texts.append(WelcomeGateCopy.activatedTitle(channel: .setapp, usesDonationSupport: false, isTrialActive: trial))
            }
            #expect(Self.bannedHits(in: texts).isEmpty, "Setapp copy hit: \(Self.bannedHits(in: texts))")
        }

        @Test("SanePromiseView default lines follow the runtime channel (test bundle is direct)")
        func promiseDefaultIsDirectOutsideSetapp() {
            #expect(LicenseService.runtimeDistributionChannel() != .setapp)
            #expect(SanePromiseView.loveLines(for: LicenseService.runtimeDistributionChannel() ?? .direct)
                .contains("Pay once, yours forever."))
        }

        // MARK: - Rendered pages

        @Test("Every Setapp onboarding page renders without pricing, trial, or subscription text")
        func setappPagesRenderNeutral() async {
            for app in Self.apps {
                let service = Self.setappService(app)
                #expect(service.isPro)
                var allText: [String] = []
                for page in 0 ..< 7 {
                    let text = await Self.renderedText(app: app, service: service, page: page)
                    #expect(!text.isEmpty, "\(app) page \(page) rendered no readable text")
                    let hits = Self.bannedHits(in: text)
                    #expect(hits.isEmpty, "\(app) Setapp page \(page) shows: \(hits)")
                    allText += text
                }
                let joined = allText.joined(separator: "\n")
                #expect(joined.lowercased().contains("every feature included"), "\(app): Setapp promise line missing: \(joined)")
                #expect(joined.lowercased().contains("all set"), "\(app): Setapp final title missing")
                #expect(joined.lowercased().contains("what's included"), "\(app): Setapp walkthrough line missing")
            }
        }

        @Test("Direct onboarding still renders its current wording")
        func directPagesKeepWording() async {
            let service = Self.directService("SaneHosts")
            #expect(service.distributionChannel == .direct)
            let walkthrough = await Self.renderedText(app: "SaneHosts", service: service, page: 1).joined(separator: "\n")
            // Most direct apps are free, so page 1 says what is included and never promises a trial.
            #expect(walkthrough.lowercased().contains("what's included"), "direct page 1 read: \(walkthrough)")
            #expect(!walkthrough.lowercased().contains("trial"), "direct page 1 read: \(walkthrough)")
            let promise = await Self.renderedText(app: "SaneHosts", service: service, page: 4).joined(separator: "\n")
            #expect(promise.contains("Pay once, yours forever"), "direct page 4 read: \(promise)")
            #expect(promise.contains("No subscriptions"), "direct page 4 read: \(promise)")
        }

        // MARK: - Helpers

        static func bannedHits(in texts: [String]) -> [String] {
            texts.flatMap { text -> [String] in
                let lower = text.lowercased()
                return bannedInSetapp.filter { lower.contains($0) }.map { "\($0) ← \(text)" }
            }
        }

        static func setappService(_ app: String) -> LicenseService {
            let service = LicenseService(appName: app, purchaseBackend: .setapp, keychain: CopyTestKeychain())
            service.checkCachedLicense()
            return service
        }

        static func directService(_ app: String) -> LicenseService {
            LicenseService(
                appName: app,
                purchaseBackend: .direct(checkoutURL: URL(string: "https://example.com/checkout")!),
                keychain: CopyTestKeychain()
            )
        }

        /// Mounts the real view in a window, draws it to a bitmap, and reads the drawn text back with
        /// Vision. This sees exactly what a customer sees, including text inside scroll views.
        static func renderedText(app: String, service: LicenseService, page: Int) async -> [String] {
            _ = NSApplication.shared
            let view = WelcomeGateView(
                appName: app,
                appIcon: "star",
                freeFeatures: [("star", "Core workflow one"), ("bolt", "Core workflow two"), ("gear", "Core workflow three")],
                proFeatures: [("wand.and.stars", "Power tool one"), ("square.stack", "Power tool two")],
                licenseService: service,
                initialPage: page,
                autoDismissOnPro: false
            )
            let size = WelcomeGateLayoutPolicy.frameSize(appSlug: app.lowercased())
            let window = NSWindow(
                contentRect: NSRect(x: 80, y: 80, width: size.width, height: size.height),
                styleMask: [.titled],
                backing: .buffered,
                defer: false
            )
            window.isReleasedWhenClosed = false
            let host = NSHostingView(rootView: view)
            host.frame = NSRect(origin: .zero, size: size)
            window.contentView = host
            window.orderFront(nil)
            defer {
                window.contentView = nil
                window.close()
            }

            var lines: [String] = []
            for _ in 0 ..< 8 {
                try? await Task.sleep(for: .milliseconds(150))
                host.layoutSubtreeIfNeeded()
                lines = recognizedLines(in: host)
                if lines.count > 2 { break }
            }
            return lines
        }

        private static func recognizedLines(in view: NSView) -> [String] {
            guard let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return [] }
            view.cacheDisplay(in: view.bounds, to: rep)
            guard let image = rep.cgImage else { return [] }
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = false
            try? VNImageRequestHandler(cgImage: image).perform([request])
            return (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }
                .map { $0.replacingOccurrences(of: "\u{2019}", with: "'") }
        }
    }

    private final class CopyTestKeychain: KeychainServiceProtocol, @unchecked Sendable {
        private var strings: [String: String] = [:]
        private var bools: [String: Bool] = [:]
        func bool(forKey key: String) throws -> Bool? { bools[key] }
        func set(_ value: Bool, forKey key: String) throws { bools[key] = value }
        func string(forKey key: String) throws -> String? { strings[key] }
        func set(_ value: String, forKey key: String) throws { strings[key] = value }
        func delete(_ key: String) throws { strings[key] = nil; bools[key] = nil }
    }
#endif
