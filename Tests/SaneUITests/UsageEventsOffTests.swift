import Foundation
@testable import SaneUI
import Testing

// Owner decision, 17 Dec 2026: usage events are off in every channel (direct, App Store, Setapp).
// These tests prove SaneUI sends nothing to dist.saneapps.com and writes no "sent already" marker,
// whatever the channel, through the licence flows that used to send events and through every
// EventTracker entry point an app might still call.

/// Catches every request to dist.saneapps.com made anywhere in this test process, including
/// `URLSession.shared`, which is what the old EventTracker used. Answers 204 so nothing leaves the Mac.
private final class UsageEndpointSpy: URLProtocol, @unchecked Sendable {
    private static let lock = NSLock()
    private nonisolated(unsafe) static var seen: [URL] = []

    static var requests: [URL] {
        lock.lock()
        defer { lock.unlock() }
        return seen
    }

    static func reset() {
        lock.lock()
        seen = []
        lock.unlock()
    }

    override class func canInit(with request: URLRequest) -> Bool {
        request.url?.host == "dist.saneapps.com"
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

    override func startLoading() {
        Self.lock.lock()
        if let url = request.url { Self.seen.append(url) }
        Self.lock.unlock()
        let response = HTTPURLResponse(url: request.url!, statusCode: 204, httpVersion: "HTTP/1.1", headerFields: nil)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

/// Stands in for license.saneapps.com: every key is valid.
private final class AlwaysValidLicenseServer: URLProtocol, @unchecked Sendable {
    override class func canInit(with _: URLRequest) -> Bool {
        true
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

    override func startLoading() {
        let response = HTTPURLResponse(
            url: request.url ?? URL(fileURLWithPath: "/"),
            statusCode: 200,
            httpVersion: "HTTP/1.1",
            headerFields: ["Content-Type": "application/json"]
        )!
        let body = #"{"valid":true,"meta":{"product_name":"SaneClick","variant_name":"Default","customer_email":"test@example.com"}}"#
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(body.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

private final class UsageOffKeychain: KeychainServiceProtocol, @unchecked Sendable {
    private var strings: [String: String] = [:]
    private var bools: [String: Bool] = [:]
    func bool(forKey key: String) throws -> Bool? { bools[key] }
    func set(_ value: Bool, forKey key: String) throws { bools[key] = value }
    func string(forKey key: String) throws -> String? { strings[key] }
    func set(_ value: String, forKey key: String) throws { strings[key] = value }
    func delete(_ key: String) throws { strings[key] = nil; bools[key] = nil }
}

@Suite("Usage events are off in every channel", .serialized)
@MainActor
struct UsageEventsOffTests {
    nonisolated enum Channel: String, CaseIterable, Sendable {
        case direct, appStore, setapp

        var backend: LicenseService.PurchaseBackend {
            switch self {
            case .direct: .direct(checkoutURL: URL(string: "https://example.com/buy")!)
            case .appStore: .appStore(productID: "com.saneapps.usageoff.pro")
            case .setapp: .setapp
            }
        }
    }

    nonisolated private static func trackerKeys(in defaults: UserDefaults) -> [String] {
        defaults.dictionaryRepresentation().keys.filter { $0.hasPrefix("SaneApps.EventTracker") }
    }

    /// The old EventTracker sent from `Task.detached`; give any such task time to run.
    nonisolated private func settle() async {
        try? await Task.sleep(nanoseconds: 400_000_000)
    }

    @Test("Control: the spy does catch a URLSession.shared request to dist.saneapps.com")
    func spyCatchesSharedSessionRequests() async throws {
        URLProtocol.registerClass(UsageEndpointSpy.self)
        defer { URLProtocol.unregisterClass(UsageEndpointSpy.self) }
        UsageEndpointSpy.reset()

        var request = try URLRequest(url: #require(URL(string: "https://dist.saneapps.com/api/event?app=control")))
        request.httpMethod = "POST"
        _ = try? await URLSession.shared.data(for: request)

        #expect(UsageEndpointSpy.requests.count == 1)
    }

    @Test("Licence flows send no usage event and write no marker", arguments: Channel.allCases)
    func licenceFlowsSendNothing(channel: Channel) async throws {
        URLProtocol.registerClass(UsageEndpointSpy.self)
        defer { URLProtocol.unregisterClass(UsageEndpointSpy.self) }
        UsageEndpointSpy.reset()
        let standardBefore = Set(Self.trackerKeys(in: .standard))

        let suite = "UsageEventsOffTests.\(channel.rawValue).\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let keysBefore = Set(defaults.dictionaryRepresentation().keys)

        setenv("SANEAPPS_FORCE_LICENSE_CHECK", "1", 1)
        let service = LicenseService(
            appName: "SaneClick",
            purchaseBackend: channel.backend,
            keychain: UsageOffKeychain(),
            proTrial: .init(durationDays: 14, automaticallyStarts: true),
            userDefaults: defaults
        )
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [AlwaysValidLicenseServer.self]
        service.validationSession = URLSession(configuration: configuration)

        // Used to send "pro_trial_started" (direct trial start) and "license_activated".
        service.checkCachedLicense()
        setenv("SANEAPPS_FORCE_LICENSE_CHECK", "1", 1)
        await service.activate(key: "GOOD-\(UUID().uuidString.replacingOccurrences(of: "-", with: ""))")
        await settle()

        #expect(UsageEndpointSpy.requests.isEmpty, "\(channel): \(UsageEndpointSpy.requests)")
        #expect(Self.trackerKeys(in: defaults).isEmpty)
        let newKeys = Set(defaults.dictionaryRepresentation().keys).subtracting(keysBefore)
        #expect(newKeys.allSatisfy { !$0.lowercased().contains("eventtracker") }, "\(newKeys)")
        #expect(Set(Self.trackerKeys(in: .standard)) == standardBefore)
    }

    @Test("Every EventTracker entry point is a no-op: no request, no UserDefaults write", arguments: Channel.allCases)
    @available(*, deprecated)
    nonisolated func everyEntryPointIsNoOp(channel: Channel) async throws {
        URLProtocol.registerClass(UsageEndpointSpy.self)
        defer { URLProtocol.unregisterClass(UsageEndpointSpy.self) }
        UsageEndpointSpy.reset()
        let standardBefore = Set(UserDefaults.standard.dictionaryRepresentation().keys)

        let suite = "UsageEventsOffTests.api.\(channel.rawValue).\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let suiteBefore = Set(defaults.dictionaryRepresentation().keys)

        let app = "sane\(channel.rawValue.lowercased())"
        #expect(!EventTracker.sendsUsageEvents)
        await EventTracker.log(.onboardingStarted, app: app)
        await EventTracker.log("app_launch_pro", app: app)
        await EventTracker.log("update_available", app: app, tier: "pro", targetVersion: "9.9.9", targetBuild: "999")
        await EventTracker.logOnce(.onboardingCompleted, app: app, defaults: defaults)
        await EventTracker.logOnce("first_value_action", app: app, defaults: defaults)
        await EventTracker.logOnce(.firstValueAction, app: app)
        await EventTracker.logOnce("new_free_user", app: app)
        await settle()

        #expect(UsageEndpointSpy.requests.isEmpty)
        #expect(Set(defaults.dictionaryRepresentation().keys) == suiteBefore)
        let standardNew = Set(UserDefaults.standard.dictionaryRepresentation().keys).subtracting(standardBefore)
        #expect(standardNew.allSatisfy { !$0.contains("EventTracker") && !$0.contains(app) }, "\(standardNew)")
    }

    @Test("SaneUI sources hold no usage endpoint, no marker key and no EventTracker call")
    func sourcesHoldNoUsageCode() throws {
        let sources = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Sources")
        let files = FileManager.default.enumerator(at: sources, includingPropertiesForKeys: nil)?
            .compactMap { $0 as? URL }
            .filter { $0.pathExtension == "swift" } ?? []
        #expect(files.count > 10)
        for file in files {
            let text = try String(contentsOf: file, encoding: .utf8)
            #expect(!text.contains("dist.saneapps.com"), "\(file.lastPathComponent)")
            #expect(!text.contains("/api/event"), "\(file.lastPathComponent)")
            #expect(!text.contains("SaneApps.EventTracker.logged"), "\(file.lastPathComponent)")
            // Customer-facing copy must not promise or describe usage events either.
            for claim in ["product events", "aggregate counts", "usage events may", "anonymous counts"] {
                #expect(!text.localizedCaseInsensitiveContains(claim), "\(file.lastPathComponent): \(claim)")
            }
            if file.lastPathComponent == "EventTracker.swift" {
                #expect(!text.contains("URLSession"))
                #expect(!text.contains("UserDefaults.standard.set"))
                #expect(!text.contains(".set("))
            } else {
                #expect(!text.contains("EventTracker"), "\(file.lastPathComponent)")
            }
        }
    }
}
