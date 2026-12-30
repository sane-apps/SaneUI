import Darwin
import Foundation
import OSLog
#if canImport(UIKit)
    import UIKit
#endif

// MARK: - SaneDiagnosticReport

/// Diagnostic information for issue reporting, shared across all SaneApps.
/// Each app provides its own settings summary via the `settingsCollector` closure.
public struct SaneDiagnosticReport: Sendable {
    public let appName: String
    public let appVersion: String
    public let buildNumber: String
    public let platformDescription: String
    public let deviceDescription: String
    public let recentLogs: [LogEntry]
    public let settingsSummary: String
    public let collectedAt: Date

    public struct LogEntry: Sendable {
        public let timestamp: Date
        public let level: String
        public let message: String

        public init(timestamp: Date, level: String, message: String) {
            self.timestamp = timestamp
            self.level = level
            self.message = message
        }
    }

    public init(
        appName: String,
        appVersion: String,
        buildNumber: String,
        platformDescription: String,
        deviceDescription: String,
        recentLogs: [LogEntry],
        settingsSummary: String,
        collectedAt: Date
    ) {
        self.appName = appName
        self.appVersion = appVersion
        self.buildNumber = buildNumber
        self.platformDescription = platformDescription
        self.deviceDescription = deviceDescription
        self.recentLogs = recentLogs
        self.settingsSummary = settingsSummary
        self.collectedAt = collectedAt
    }

    /// Generate markdown-formatted report for GitHub issue
    public func toMarkdown(userDescription: String) -> String {
        let safeDescription = Self.sanitizedForPublicDiagnostics(userDescription)
        let safeSettingsSummary = Self.sanitizedForPublicDiagnostics(settingsSummary)
        var md = """
        ## Issue Description
        \(safeDescription)

        ---

        ## Environment
        | Property | Value |
        |----------|-------|
        | App Version | \(appVersion) (\(buildNumber)) |
        | OS | \(platformDescription) |
        | Device | \(deviceDescription) |
        | Collected | \(ISO8601DateFormatter().string(from: collectedAt)) |

        """

        if !recentLogs.isEmpty {
            md += """

            ## Recent Logs (last 5 minutes)
            ```
            \(Self.sanitizedForPublicDiagnostics(formattedLogs))
            ```

            """
        }

        md += """

        ## Settings Summary
        ```
        \(safeSettingsSummary)
        ```

        ---
        *Submitted via \(appName)'s in-app feedback*
        """

        return md
    }

    public static func sanitizedForPublicDiagnostics(_ text: String) -> String {
        var sanitized = text

        let homeDir = NSHomeDirectory()
        if !homeDir.isEmpty {
            sanitized = sanitized.replacingOccurrences(of: homeDir, with: "~")
        }

        let replacements: [(String, String)] = [
            ("file://[^\\s\\)\\]\\}\"']+", "[REDACTED_FILE_URL]"),
            ("(?<![:A-Za-z0-9_])/(?:Users|Volumes|private|var|tmp|Applications|Library|System|opt|usr|bin|sbin|etc)/[^\\s\\)\\]\\}\"']+", "[REDACTED_PATH]"),
            ("[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,}", "[REDACTED_EMAIL]"),
            ("\\b(?:sk|pk|rk|ghp|gho|github_pat|xoxb|xoxp|AKIA)[A-Za-z0-9_\\-]{12,}\\b", "[REDACTED_TOKEN]"),
            ("\\b[A-Fa-f0-9]{32,}\\b", "[REDACTED_TOKEN]"),
            ("(?i)(api[_-]?key|secret|token|password|license[_-]?key)\\s*[:=]\\s*[^\\s,;]+", "$1: [REDACTED]")
        ]

        for (pattern, replacement) in replacements {
            if let regex = try? NSRegularExpression(pattern: pattern) {
                sanitized = regex.stringByReplacingMatches(
                    in: sanitized,
                    range: NSRange(sanitized.startIndex..., in: sanitized),
                    withTemplate: replacement
                )
            }
        }

        return sanitized
    }

    private var formattedLogs: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss.SSS"

        return recentLogs.prefix(50).map { entry in
            "[\(formatter.string(from: entry.timestamp))] [\(entry.level)] \(entry.message)"
        }.joined(separator: "\n")
    }
}

// MARK: - GitHub Issue URL Generation

public extension SaneDiagnosticReport {
    /// Generate a URL that opens a pre-filled GitHub issue.
    /// Diagnostics are copied to clipboard instead of stuffed into URL params
    /// (GitHub has URL length limits and the full markdown easily exceeds them).
    @MainActor
    func gitHubIssueURL(title: String, userDescription: String, githubRepo: String) -> URL? {
        let fullBody = toMarkdown(userDescription: userDescription)

        // Copy full diagnostics to clipboard — user pastes into the issue
        SanePlatform.copyToPasteboard(fullBody)

        // URL only carries the title + short user text (hard-clamped).
        let trimmedDescription = userDescription.trimmingCharacters(in: .whitespacesAndNewlines)
        let baseDescription = trimmedDescription.isEmpty ? "<describe what happened>" : trimmedDescription
        let maxDescriptionChars = 600
        let shortDescription: String = if baseDescription.count > maxDescriptionChars {
            String(baseDescription.prefix(maxDescriptionChars)) + "\n\n[Description truncated — full diagnostics copied to clipboard.]"
        } else {
            baseDescription
        }

        let collectedAtISO = ISO8601DateFormatter().string(from: collectedAt)

        let shortBody = """
        ## Issue Description
        \(shortDescription)

        ---

        ## Environment
        | Property | Value |
        |----------|-------|
        | App Version | \(appVersion) (\(buildNumber)) |
        | OS | \(platformDescription) |
        | Device | \(deviceDescription) |
        | Collected | \(collectedAtISO) |

        ---
        **Full diagnostics were copied to your clipboard.** Press **Cmd+V** below to paste them.


        """

        var components = URLComponents(string: "https://github.com/sane-apps/\(githubRepo)/issues/new")
        components?.queryItems = [
            URLQueryItem(name: "template", value: "bug_report.md"),
            URLQueryItem(name: "title", value: title),
            URLQueryItem(name: "body", value: shortBody)
        ]

        return components?.url
    }
}

// MARK: - Support Email URL (Setapp builds)

extension SaneDiagnosticReport {
    /// A draft to SaneApps support. The full diagnostics go to the clipboard, because mail links have length limits.
    func supportEmailURL(title: String, userDescription: String) -> URL? {
        let trimmed = userDescription.trimmingCharacters(in: .whitespacesAndNewlines)
        let description = trimmed.count > 600
            ? String(trimmed.prefix(600)) + "... (the full text is in the copied diagnostics)"
            : trimmed
        let body = """
        \(description)

        App: \(appName) \(appVersion) (\(buildNumber))
        OS: \(platformDescription)
        Device: \(deviceDescription)

        The full diagnostics are on your clipboard. Press Cmd+V below to paste them.


        """
        return Self.supportEmailURL(subject: "\(appName) problem: \(title)", body: body)
    }

    static func supportEmailURL(subject: String, body: String? = nil) -> URL? {
        var components = URLComponents()
        components.scheme = "mailto"
        components.path = SaneFeedbackCopy.supportEmail
        components.queryItems = [URLQueryItem(name: "subject", value: subject)]
            + (body.map { [URLQueryItem(name: "body", value: $0.replacingOccurrences(of: "\n", with: "\r\n"))] } ?? [])
        // Some mail apps read a bare "+" as a space.
        components.percentEncodedQuery = components.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        return components.url
    }
}

// MARK: - SaneDiagnosticsService

/// Shared diagnostics collector for all SaneApps.
///
/// Each app creates an instance with its own subsystem and settings collector:
/// ```swift
/// let diagnostics = SaneDiagnosticsService(
///     appName: "SaneBar",
///     subsystem: "com.sanebar.app",
///     githubRepo: "SaneBar",
///     settingsCollector: { await collectMySettings() }
/// )
/// ```
public final class SaneDiagnosticsService: @unchecked Sendable {
    private let appName: String
    private let subsystem: String
    public let githubRepo: String
    private let settingsCollector: @Sendable () async -> String

    public init(
        appName: String,
        subsystem: String,
        githubRepo: String,
        settingsCollector: @escaping @Sendable () async -> String
    ) {
        self.appName = appName
        self.subsystem = subsystem
        self.githubRepo = githubRepo
        self.settingsCollector = settingsCollector
    }

    /// Convenience initializer for apps with no custom settings to report
    public convenience init(appName: String, subsystem: String, githubRepo: String) {
        self.init(appName: appName, subsystem: subsystem, githubRepo: githubRepo) {
            "No app-specific settings collected."
        }
    }

    public func collectDiagnostics() async -> SaneDiagnosticReport {
        async let logs = collectRecentLogs()
        async let settings = settingsCollector()

        return await SaneDiagnosticReport(
            appName: appName,
            appVersion: appVersion,
            buildNumber: buildNumber,
            platformDescription: platformDescription,
            deviceDescription: deviceDescription,
            recentLogs: logs,
            settingsSummary: settings,
            collectedAt: Date()
        )
    }

    // MARK: - App Info

    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "Unknown"
    }

    private var buildNumber: String {
        Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "Unknown"
    }

    // MARK: - System Info

    private var platformDescription: String {
        let version = ProcessInfo.processInfo.operatingSystemVersion
        #if os(macOS)
            return "macOS \(version.majorVersion).\(version.minorVersion).\(version.patchVersion)"
        #elseif os(iOS)
            return "iOS \(version.majorVersion).\(version.minorVersion).\(version.patchVersion)"
        #else
            return "\(version.majorVersion).\(version.minorVersion).\(version.patchVersion)"
        #endif
    }

    private var deviceDescription: String {
        #if os(macOS)
            let modelString = hardwareIdentifier
            #if arch(arm64)
                return "\(modelString) (Apple Silicon)"
            #else
                return "\(modelString) (Intel)"
            #endif
        #elseif os(iOS)
            let env = ProcessInfo.processInfo.environment
            let simulatedModel = env["SIMULATOR_DEVICE_NAME"]
            let simulatedIdentifier = env["SIMULATOR_MODEL_IDENTIFIER"]
            let identifier = simulatedIdentifier ?? hardwareIdentifier
            let model = simulatedModel ?? identifier
            return identifier.isEmpty || identifier == model ? model : "\(model) (\(identifier))"
        #else
            return hardwareIdentifier
        #endif
    }

    private var hardwareIdentifier: String {
        var size = 0
        let key: String = {
            #if os(macOS)
                "hw.model"
            #elseif os(iOS)
                "hw.machine"
            #else
                "hw.model"
            #endif
        }()
        sysctlbyname(key, nil, &size, nil, 0)
        var identifier = [CChar](repeating: 0, count: size)
        sysctlbyname(key, &identifier, &size, nil, 0)
        return String(
            bytes: identifier.prefix(while: { $0 != 0 }).map(UInt8.init),
            encoding: .utf8
        ) ?? "Unknown"
    }

    // MARK: - Log Collection

    private func collectRecentLogs() async -> [SaneDiagnosticReport.LogEntry] {
        #if os(macOS)
            guard #available(macOS 15.0, *) else {
                return unavailableLogCollectionMessage()
            }
        #elseif os(iOS)
            guard #available(iOS 17.0, *) else {
                return unavailableLogCollectionMessage()
            }
        #endif

        do {
            let store = try OSLogStore(scope: .currentProcessIdentifier)
            let fiveMinutesAgo = Date().addingTimeInterval(-5 * 60)
            let position = store.position(date: fiveMinutesAgo)

            let predicate = NSPredicate(format: "subsystem == %@", subsystem)
            let entries = try store.getEntries(at: position, matching: predicate)

            return entries.compactMap { entry -> SaneDiagnosticReport.LogEntry? in
                guard let logEntry = entry as? OSLogEntryLog else { return nil }

                let level = switch logEntry.level {
                case .debug: "DEBUG"
                case .info: "INFO"
                case .notice: "NOTICE"
                case .error: "ERROR"
                case .fault: "FAULT"
                default: "LOG"
                }

                return SaneDiagnosticReport.LogEntry(
                    timestamp: logEntry.date,
                    level: level,
                    message: sanitize(logEntry.composedMessage)
                )
            }
        } catch {
            return [
                SaneDiagnosticReport.LogEntry(
                    timestamp: Date(),
                    level: "ERROR",
                    message: "Failed to collect logs: \(error.localizedDescription)"
                ),
                SaneDiagnosticReport.LogEntry(
                    timestamp: Date(),
                    level: "INFO",
                    message: "Tip: paste logs manually by running in Terminal: log show --predicate 'subsystem == \"\(subsystem)\"' --last 5m --style compact"
                )
            ]
        }
    }

    private func unavailableLogCollectionMessage() -> [SaneDiagnosticReport.LogEntry] {
        [
            SaneDiagnosticReport.LogEntry(
                timestamp: Date(),
                level: "INFO",
                message: "Log collection requires a newer OS logging API. Current OS: \(platformDescription). Paste logs manually if needed."
            )
        ]
    }

    // MARK: - Privacy

    private func sanitize(_ message: String) -> String {
        SaneDiagnosticReport.sanitizedForPublicDiagnostics(message)
    }
}
