import Foundation
@testable import SaneUI
import Testing

/// Setapp review guideline 7.1: no data about a user leaves the Mac without prior permission.
/// These tests build real bundles whose Info.plist names the channel, because an app target's
/// `SETAPP` compile flag never reaches this package. A Setapp bundle must send nothing and store
/// nothing; direct and App Store bundles keep sending exactly as before.
@Suite("EventTracker — Setapp sends nothing", .serialized)
struct EventTrackerSetappTests {
    private actor RequestLog {
        private(set) var requests: [URLRequest] = []
        func append(_ request: URLRequest) { requests.append(request) }
    }

    private static func makeBundle(channel: String?, extra: [String: Any] = [:]) throws -> Bundle {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("EventTrackerSetappTests-\(UUID().uuidString)")
            .appendingPathComponent("Fixture.app")
        let contents = root.appendingPathComponent("Contents")
        try FileManager.default.createDirectory(at: contents, withIntermediateDirectories: true)
        var plist: [String: Any] = [
            "CFBundleIdentifier": "com.saneapps.eventtracker-fixture",
            "CFBundleShortVersionString": "9.9.9",
            "CFBundleVersion": "999",
            "CFBundlePackageType": "APPL"
        ]
        if let channel { plist["SaneDistributionChannel"] = channel }
        plist.merge(extra) { _, new in new }
        let data = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
        try data.write(to: contents.appendingPathComponent("Info.plist"))
        return try #require(Bundle(url: root))
    }

    private static func freshDefaults() -> (UserDefaults, String) {
        let suite = "EventTrackerSetappTests.\(UUID().uuidString)"
        return (UserDefaults(suiteName: suite)!, suite)
    }

    private static func eventKeys(in defaults: UserDefaults) -> [String] {
        defaults.dictionaryRepresentation().keys.filter { $0.hasPrefix("SaneApps.EventTracker") }
    }

    @Test("A Setapp Info.plist is read as the Setapp channel")
    func setappBundleIsSetappChannel() throws {
        let bundle = try Self.makeBundle(channel: "setapp")
        #expect(LicenseService.runtimeDistributionChannel(bundle: bundle) == .setapp)
        #expect(!EventTracker.sendsUsageEvents(bundle: bundle))
        #expect(EventTracker.distributionChannel(bundle: bundle) == "setapp")
    }

    @Test("Setapp: log and logOnce make no request and write no UserDefaults key")
    func setappSendsAndStoresNothing() async throws {
        let bundle = try Self.makeBundle(channel: "setapp")
        let (defaults, suite) = Self.freshDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let log = RequestLog()
        let transport: EventTracker.Transport = { await log.append($0) }

        for event in ["onboarding_started", "onboarding_completed", "first_value_action", "app_launch_pro"] {
            await EventTracker.logOnce(event, app: "sanehosts", defaults: defaults, bundle: bundle, transport: transport)
            await EventTracker.send(
                event, app: "sanehosts", tier: nil, targetVersion: nil, targetBuild: nil,
                bundle: bundle, transport: transport
            )
        }

        #expect(await log.requests.isEmpty)
        #expect(Self.eventKeys(in: defaults).isEmpty)
        #expect(defaults.dictionaryRepresentation().keys.allSatisfy { !$0.contains("sanehosts") })
    }

    @Test("Direct: unchanged — one request per logOnce, marker written, channel=direct")
    func directStillSends() async throws {
        let bundle = try Self.makeBundle(channel: nil)
        let (defaults, suite) = Self.freshDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let log = RequestLog()
        let transport: EventTracker.Transport = { await log.append($0) }

        #expect(EventTracker.sendsUsageEvents(bundle: bundle))
        await EventTracker.logOnce("onboarding_started", app: "sanehosts", defaults: defaults, bundle: bundle, transport: transport)
        await EventTracker.logOnce("onboarding_started", app: "sanehosts", defaults: defaults, bundle: bundle, transport: transport)

        let requests = await log.requests
        #expect(requests.count == 1)
        let url = try #require(requests.first?.url)
        #expect(url.host == "dist.saneapps.com")
        #expect(requests.first?.httpMethod == "POST")
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        #expect(items.first { $0.name == "channel" }?.value == "direct")
        #expect(items.first { $0.name == "event" }?.value == "onboarding_started")
        #expect(items.first { $0.name == "app_version" }?.value == "9.9.9")
        #expect(Self.eventKeys(in: defaults) == ["SaneApps.EventTracker.logged.sanehosts.onboarding_started"])
    }

    @Test("App Store: unchanged — sends with channel=app_store")
    func appStoreStillSends() async throws {
        let bundle = try Self.makeBundle(channel: "appStore")
        let log = RequestLog()
        await EventTracker.send(
            "app_launch_pro", app: "saneclick", tier: nil, targetVersion: nil, targetBuild: nil,
            bundle: bundle, transport: { await log.append($0) }
        )
        let requests = await log.requests
        #expect(requests.count == 1)
        let url = try #require(requests.first?.url)
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        #expect(items.first { $0.name == "channel" }?.value == "app_store")
        #expect(items.first { $0.name == "tier" }?.value == "pro")
    }

    @Test("SaneUI source has no compile-time SETAPP checks (they never reach a package)")
    func noCompileTimeSetappFlagInPackage() throws {
        let sources = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Sources")
        let files = FileManager.default.enumerator(at: sources, includingPropertiesForKeys: nil)?
            .compactMap { $0 as? URL }
            .filter { $0.pathExtension == "swift" } ?? []
        #expect(!files.isEmpty)
        for file in files {
            let lines = try String(contentsOf: file, encoding: .utf8).components(separatedBy: .newlines)
            for line in lines {
                let code = line.trimmingCharacters(in: .whitespaces)
                if code.hasPrefix("#if") || code.hasPrefix("#elseif") {
                    #expect(!code.contains("SETAPP"), "\(file.lastPathComponent): \(code)")
                }
            }
        }
    }
}
