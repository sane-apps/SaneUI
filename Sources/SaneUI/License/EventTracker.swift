import Foundation
import os.log

private let eventLogger = Logger(subsystem: "com.saneapps", category: "EventTracker")

/// Anonymous aggregate event tracking via sane-dist Worker.
/// Fire-and-forget, silent failure — must never affect app behavior.
///
/// Setapp builds send nothing. Setapp review guideline 7.1 bars sending data about a user without
/// prior permission, so when the app's Info.plist says `SaneDistributionChannel = setapp` every call
/// is a no-op: no request, and no "already sent" marker in UserDefaults. This is decided at run time
/// from the Info.plist, because an app target's `SETAPP` compile flag never reaches this package.
///
/// ```swift
/// Task.detached { await EventTracker.log("upsell_shown", app: "saneclick") }
/// ```
public enum EventTracker: Sendable {
    private static let endpoint = "https://dist.saneapps.com/api/event"

    /// Sends one prepared request. Tests swap this to observe requests without touching the network.
    typealias Transport = @Sendable (URLRequest) async -> Void

    static let networkTransport: Transport = { request in
        _ = try? await URLSession.shared.data(for: request)
    }

    /// False in Setapp builds: they send no usage events and store no event markers.
    /// Apps that keep their own once-only markers must check this before writing one.
    public static var sendsUsageEvents: Bool {
        sendsUsageEvents(bundle: .main)
    }

    static func sendsUsageEvents(bundle: Bundle) -> Bool {
        LicenseService.runtimeDistributionChannel(bundle: bundle) != .setapp
    }

    /// Shared funnel events that stay aggregate-only.
    public enum FunnelEvent: String, Sendable {
        case onboardingStarted = "onboarding_started"
        case onboardingCompleted = "onboarding_completed"
        case demoStarted = "demo_started"
        case providerConnectStarted = "provider_connect_started"
        case providerConnectSuccess = "provider_connect_success"
        case providerConnectFailed = "provider_connect_failed"
        case paywallSeen = "paywall_seen"
        case checkoutClicked = "checkout_clicked"
        case paywallDismissed = "paywall_dismissed"
        case paywallQuit = "paywall_quit"
        case firstValueAction = "first_value_action"
    }

    /// Log a standard funnel event. Call from `Task.detached` so it never blocks the calling actor.
    public static func log(_ event: FunnelEvent, app: String) async {
        await log(event.rawValue, app: app)
    }

    /// Log a standard funnel event once per local install.
    ///
    /// This stores only a local boolean marker. It does not create or send any user, device, or session ID.
    public static func logOnce(
        _ event: FunnelEvent,
        app: String,
        defaults: UserDefaults = .standard
    ) async {
        await logOnce(event.rawValue, app: app, defaults: defaults)
    }

    /// Log an event once per local install.
    ///
    /// This stores only a local boolean marker. It does not create or send any user, device, or session ID.
    public static func logOnce(
        _ event: String,
        app: String,
        defaults: UserDefaults = .standard
    ) async {
        await logOnce(event, app: app, defaults: defaults, bundle: .main, transport: networkTransport)
    }

    static func logOnce(
        _ event: String,
        app: String,
        defaults: UserDefaults,
        bundle: Bundle,
        transport: Transport
    ) async {
        guard sendsUsageEvents(bundle: bundle) else {
            logSkipped(event, app: app)
            return
        }
        let key = onceKey(app: app, event: event)
        guard !defaults.bool(forKey: key) else { return }
        defaults.set(true, forKey: key)
        await send(event, app: app, tier: nil, targetVersion: nil, targetBuild: nil, bundle: bundle, transport: transport)
    }

    /// Log an event. Call from `Task.detached` so it never blocks the calling actor.
    public static func log(_ event: String, app: String) async {
        await log(event, app: app, tier: nil, targetVersion: nil, targetBuild: nil)
    }

    /// Log an event with privacy-safe aggregate dimensions for version adoption and update health.
    public static func log(
        _ event: String,
        app: String,
        tier: String? = nil,
        targetVersion: String? = nil,
        targetBuild: String? = nil
    ) async {
        await send(
            event,
            app: app,
            tier: tier,
            targetVersion: targetVersion,
            targetBuild: targetBuild,
            bundle: .main,
            transport: networkTransport
        )
    }

    static func send(
        _ event: String,
        app: String,
        tier: String?,
        targetVersion: String?,
        targetBuild: String?,
        bundle: Bundle,
        transport: Transport
    ) async {
        guard sendsUsageEvents(bundle: bundle) else {
            logSkipped(event, app: app)
            return
        }
        var components = URLComponents(string: endpoint)
        components?.queryItems = queryItems(for: telemetryPayload(
            app: app,
            event: event,
            tier: tier,
            targetVersion: targetVersion,
            targetBuild: targetBuild,
            appVersion: appVersion(bundle: bundle),
            build: buildVersion(bundle: bundle),
            channel: distributionChannel(bundle: bundle)
        ))
        guard let url = components?.url else { return }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 10
        await transport(request)
        eventLogger.debug("Event logged: \(event) for \(app)")
    }

    private static func logSkipped(_ event: String, app: String) {
        eventLogger.notice(
            "EventTracker skipped \(event, privacy: .public) for \(app, privacy: .public): Setapp build sends no usage data"
        )
    }

    static func telemetryPayload(
        app: String,
        event: String,
        tier: String?,
        targetVersion: String?,
        targetBuild: String?,
        appVersion: String = appVersion(bundle: .main),
        build: String = buildVersion(bundle: .main),
        osVersion: String = osVersion(),
        platform: String = platform(),
        channel: String = distributionChannel(bundle: .main)
    ) -> [String: String] {
        var payload = [
            "app": app,
            "event": event,
            "app_version": appVersion,
            "build": build,
            "os_version": osVersion,
            "platform": platform,
            "channel": channel
        ]

        if let resolvedTier = resolvedTier(explicitTier: tier, event: event) {
            payload["tier"] = resolvedTier
        }
        if let targetVersion, !targetVersion.isEmpty {
            payload["target_version"] = targetVersion
        }
        if let targetBuild, !targetBuild.isEmpty {
            payload["target_build"] = targetBuild
        }

        return payload
    }

    static func queryItems(for payload: [String: String]) -> [URLQueryItem] {
        payload
            .sorted { $0.key < $1.key }
            .map { URLQueryItem(name: $0.key, value: $0.value) }
    }

    static func onceKey(app: String, event: String) -> String {
        let normalizedApp = app.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let normalizedEvent = event.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return "SaneApps.EventTracker.logged.\(normalizedApp).\(normalizedEvent)"
    }

    static func appVersion(bundle: Bundle) -> String {
        (bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .nonEmpty ?? "unknown"
    }

    static func buildVersion(bundle: Bundle) -> String {
        (bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .nonEmpty ?? "unknown"
    }

    static func osVersion() -> String {
        let version = ProcessInfo.processInfo.operatingSystemVersion
        return "\(version.majorVersion).\(version.minorVersion).\(version.patchVersion)"
    }

    static func platform() -> String {
        #if os(macOS)
            "macos"
        #elseif os(iOS)
            "ios"
        #elseif os(tvOS)
            "tvos"
        #elseif os(watchOS)
            "watchos"
        #elseif os(visionOS)
            "visionos"
        #else
            "unknown"
        #endif
    }

    /// Reads the channel at run time. A `#if SETAPP` here never fired: Xcode does not pass an app
    /// target's compile flags to Swift packages, so Setapp builds reported "direct".
    static func distributionChannel(bundle: Bundle) -> String {
        if LicenseService.runtimeDistributionChannel(bundle: bundle) == .setapp {
            return "setapp"
        }
        return LicenseService.isRuntimeAppStoreBuild(bundle: bundle) ? "app_store" : "direct"
    }

    static func resolvedTier(explicitTier: String?, event: String) -> String? {
        if let explicitTier = explicitTier?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
           !explicitTier.isEmpty {
            return explicitTier
        }

        switch event {
        case "license_activated":
            return "pro"
        case "new_free_user":
            return "free"
        default:
            if event.hasSuffix("_pro") {
                return "pro"
            }
            if event.hasSuffix("_free") {
                return "free"
            }
            return nil
        }
    }
}

private extension String {
    var nonEmpty: String? {
        isEmpty ? nil : self
    }
}
