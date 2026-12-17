import Foundation

/// Usage events are switched off in every channel: direct download, Mac App Store, iOS App Store
/// and Setapp (owner decision, 17 Dec 2026). Setapp review guideline 7.1 and the EU reading of
/// ePrivacy Art. 5(3) both need prior permission for them, and the App Store privacy labels say
/// "Data Not Collected".
///
/// This type stays only so apps pinned to SaneUI keep compiling while they remove their calls.
/// Every method does nothing: it makes no network request, writes nothing to UserDefaults and
/// reads nothing. SaneUI itself no longer calls it. Do not add calls; remove the ones you find.
@available(*, deprecated, message: "Usage events are off in every channel. Remove this call; it does nothing.")
public enum EventTracker: Sendable {
    /// Always false. Apps that keep their own once-only markers can check this, but should delete them.
    public static var sendsUsageEvents: Bool {
        false
    }

    /// Former funnel event names, kept so existing call sites still compile.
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

    /// Does nothing.
    public static func log(_: FunnelEvent, app _: String) async {}

    /// Does nothing. Writes no marker to `defaults`.
    public static func logOnce(_: FunnelEvent, app _: String, defaults _: UserDefaults = .standard) async {}

    /// Does nothing. Writes no marker to `defaults`.
    public static func logOnce(_: String, app _: String, defaults _: UserDefaults = .standard) async {}

    /// Does nothing.
    public static func log(_: String, app _: String) async {}

    /// Does nothing.
    public static func log(
        _: String,
        app _: String,
        tier _: String? = nil,
        targetVersion _: String? = nil,
        targetBuild _: String? = nil
    ) async {}
}
