import Foundation
@testable import SaneUI
import Security
import StoreKit
import SwiftUI
import Testing
#if canImport(AppKit)
    import AppKit
#endif

private func saneUIPackageRootURL(filePath: StaticString = #filePath) -> URL {
    URL(fileURLWithPath: "\(filePath)")
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .deletingLastPathComponent()
}

private final class MockKeychainService: KeychainServiceProtocol, @unchecked Sendable {
    private var bools: [String: Bool] = [:]
    private var strings: [String: String] = [:]

    func bool(forKey key: String) throws -> Bool? {
        bools[key]
    }

    func set(_ value: Bool, forKey key: String) throws {
        bools[key] = value
    }

    func string(forKey key: String) throws -> String? {
        strings[key]
    }

    func set(_ value: String, forKey key: String) throws {
        strings[key] = value
    }

    func delete(_ key: String) throws {
        bools.removeValue(forKey: key)
        strings.removeValue(forKey: key)
    }
}

private struct UnavailableKeychainError: Error {}

private final class UnavailableKeychainService: KeychainServiceProtocol, @unchecked Sendable {
    func bool(forKey key: String) throws -> Bool? { throw UnavailableKeychainError() }
    func set(_ value: Bool, forKey key: String) throws { throw UnavailableKeychainError() }
    func string(forKey key: String) throws -> String? { throw UnavailableKeychainError() }
    func set(_ value: String, forKey key: String) throws { throw UnavailableKeychainError() }
    func delete(_ key: String) throws { throw UnavailableKeychainError() }
}

@Test("SaneSales welcome copy is about sales, not the clipboard")
func saneSalesOnboardingCopyIsAboutSales() {
    let copy = [
        WelcomeGateCopy.coreSubtitle(appSlug: "sanesales"),
        WelcomeGateCopy.proLead(appSlug: "sanesales"),
        WelcomeGateCopy.proTitle(appSlug: "sanesales"),
        WelcomeGateCopy.proSubtitle(appSlug: "sanesales")
    ]
    #expect(copy[0] == "Revenue, orders, and products in one place")
    #expect(copy[2] == "Deeper Sales Tools")
    #expect(!copy.contains { $0.localizedCaseInsensitiveContains("paste") || $0.localizedCaseInsensitiveContains("capture") })
}

@Test("SaneVideo onboarding copy describes video creation instead of clipboard behavior")
func saneVideoOnboardingCopyUsesVideoSemantics() {
    #expect(WelcomeGateCopy.coreSubtitle(appSlug: "sanevideo") == "Record, polish, and export in one local workflow")
    #expect(WelcomeGateCopy.proLead(appSlug: "sanevideo") == "Record, polish, and export with every local creator tool included.")
    #expect(WelcomeGateCopy.proTitle(appSlug: "sanevideo") == "Creator Tools")
    #expect(WelcomeGateCopy.proSubtitle(appSlug: "sanevideo") == "Captions, templates, smart polish, and flexible export")
    #expect(!WelcomeGateCopy.coreSubtitle(appSlug: "sanevideo").contains("paste"))
    #expect(!WelcomeGateCopy.proLead(appSlug: "sanevideo").contains("copy"))
    #expect(WelcomeGateCopy.coreSubtitle(appSlug: "saneclick") == "Useful Finder actions, one right-click away")
    #expect(WelcomeGateCopy.proLead(appSlug: "saneclick") == "Set it once, then useful Finder actions stay one right-click away.")
    #expect(WelcomeGateCopy.proTitle(appSlug: "saneclick") == "More Finder Actions")
    #expect(WelcomeGateCopy.proSubtitle(appSlug: "saneclick") == "OCR, PDFs, images, folders, and more")
    #expect(!WelcomeGateCopy.proLead(appSlug: "saneclick").contains("copy/paste"))
}

@Test("SaneVideo onboarding reserves readable space without shrinking shared apps")
func saneVideoOnboardingUsesCreatorSizedCanvas() {
    let videoSize = WelcomeGateLayoutPolicy.frameSize(appSlug: "sanevideo")
    let defaultSize = WelcomeGateLayoutPolicy.frameSize(appSlug: "saneclick")
    let clipSize = WelcomeGateLayoutPolicy.frameSize(appSlug: "saneclip")

    #expect(videoSize.width >= 800)
    #expect(videoSize.height >= 700)
    #expect(videoSize.width > defaultSize.width)
    #expect(videoSize.height > defaultSize.height)
    #expect(defaultSize == CGSize(width: 700, height: 520))
    #expect(clipSize == CGSize(width: 700, height: 620))
    #expect(WelcomeGateLayoutPolicy.frameSize(appSlug: "sanehosts") == defaultSize)
    #expect(LicenseGateLayoutPolicy.frameSize == CGSize(width: 520, height: 680))
}

#if os(macOS)
@Test("Onboarding windows hug their canvas and workspace windows can grow again")
@MainActor
func onboardingWindowsHugTheirCanvas() {
    let welcome = WelcomeGateLayoutPolicy.frameSize(appSlug: "sanehosts")
    let workspace = CGSize(width: 900, height: 650)
    let window = NSWindow(
        contentRect: NSRect(x: 0, y: 0, width: workspace.width, height: workspace.height),
        styleMask: [.titled, .closable, .resizable],
        backing: .buffered,
        defer: false
    )

    SaneWindowContentSync.hug(window, to: welcome)
    #expect(SaneWindowContentSync.contentDelta(window.contentView?.frame.size ?? .zero, welcome) <= SaneWindowContentSync.sizeTolerance)
    #expect(window.titlebarAppearsTransparent)
    #expect(window.styleMask.contains(.fullSizeContentView))
    #expect(window.backgroundColor == SaneWindowContentSync.fillColor)
    #expect(window.maxSize.width > welcome.width)
    #expect(window.minSize.width == welcome.width)

    window.setContentSize(CGSize(width: welcome.width + 120, height: welcome.height))
    SaneWindowContentSync.apply(window, contentSize: welcome, hugging: true)
    #expect((window.contentView?.frame.width ?? 0) >= welcome.width + 100)

    SaneWindowContentSync.release(window, to: workspace)
    #expect(SaneWindowContentSync.contentDelta(window.contentView?.frame.size ?? .zero, workspace) <= SaneWindowContentSync.sizeTolerance)
    #expect(!window.titlebarAppearsTransparent)
    #expect(!window.styleMask.contains(.fullSizeContentView))
}

@Test("Window sync waits for a real window before marking the first hug done")
func windowSyncWaitsForARealWindowBeforeMarkingHugDone() throws {
    let source = try String(
        contentsOf: saneUIPackageRootURL()
            .appendingPathComponent("Sources/SaneUI/Support/SaneWindowContentSync.swift"),
        encoding: .utf8
    )

    #expect(source.contains("guard let window else { return }"))
    #expect(source.contains("context.coordinator.didFitInitialCanvas = true"))
    let guardIndex = try #require(source.range(of: "guard let window else { return }"))
    let flagIndex = try #require(source.range(of: "context.coordinator.didFitInitialCanvas = true"))
    #expect(guardIndex.lowerBound < flagIndex.lowerBound)
}
#endif

@Test("CompactToggle uses a labeled switch row so the whole setting is clickable")
func compactToggleUsesLabeledSwitchRow() throws {
    let source = try String(
        contentsOf: saneUIPackageRootURL()
            .appendingPathComponent("Sources/SaneUI/Components/Row.swift"),
        encoding: .utf8
    )

    #expect(source.contains("onTapGesture { isOn.toggle() }"))
    #expect(source.contains("private var switchIndicator: some View"))
    #expect(source.contains("Capsule()"))
    #expect(source.contains("Circle()"))
    #expect(source.contains("SaneTypography.label"))
    #expect(source.contains(".accessibilityLabel(label)"))
    #expect(source.contains(".accessibilityValue(isOn ? \"On\" : \"Off\")"))
    #expect(!source.contains("Toggle(\"\", isOn:"))
    #expect(!source.contains(".buttonStyle(.plain)"))
}

@Test("Settings type floor stays at 13pt white with uncrushable CompactRow labels")
func settingsTypeFloorIsThirteenPointWhite() throws {
    let typography = try String(
        contentsOf: saneUIPackageRootURL()
            .appendingPathComponent("Sources/SaneUI/Typography.swift"),
        encoding: .utf8
    )
    let row = try String(
        contentsOf: saneUIPackageRootURL()
            .appendingPathComponent("Sources/SaneUI/Components/Row.swift"),
        encoding: .utf8
    )

    #expect(typography.contains("bodySize: CGFloat = 13"))
    #expect(typography.contains("sectionSize: CGFloat = 13"))
    #expect(typography.contains("public static let text = Color.white"))
    #expect(!typography.contains("bodySize: CGFloat = 18"))
    #expect(!typography.contains("bodySize: CGFloat = 16"))
    #expect(!typography.contains("bodySize: CGFloat = 14"))
    #expect(row.contains(".font(SaneTypography.label)"))
    #expect(row.contains(".fixedSize(horizontal: true, vertical: false)"))
    #expect(row.contains(".layoutPriority(1)"))
    #expect(row.contains(".layoutPriority(0)"))
    #expect(row.contains(".environment(\\.font, SaneTypography.label)"))
    #expect(row.contains(".environment(\\.controlSize, .regular)"))
    #expect(row.contains("ViewThatFits(in: .horizontal)"))
}

@Test("Status badges refuse wrapping into a circle")
func statusBadgesStaySingleLineCapsules() throws {
    let source = try String(
        contentsOf: saneUIPackageRootURL()
            .appendingPathComponent("Sources/SaneUI/Components/Badge.swift"),
        encoding: .utf8
    )

    #expect(source.contains("public struct StatusBadge"))
    #expect(source.contains(".lineLimit(1)"))
    #expect(source.contains(".clipShape(Capsule())"))
    #expect(source.contains(".fixedSize(horizontal: true, vertical: false)"))
}

@Test("Settings action buttons refuse shrink and stay on the 16pt floor")
func settingsActionButtonsRefuseShrink() throws {
    let source = try String(
        contentsOf: saneUIPackageRootURL()
            .appendingPathComponent("Sources/SaneUI/Components/Badge.swift"),
        encoding: .utf8
    )

    #expect(source.contains(".font(SaneTypography.label)"))
    #expect(source.contains(".minimumScaleFactor(1)"))
    #expect(!source.contains(".minimumScaleFactor(0.82)"))
    #expect(!source.contains(".font(.system(size: 14, weight: .semibold))"))
}

#if canImport(AppKit)
    @MainActor
    private final class MenuTarget: NSObject {
        @objc func action() {}
    }

    @MainActor
    struct StandardMenuContractTests {
        @Test("Core utility items keep customer-critical actions in one shared order")
        func coreUtilityItemsUseSharedOrder() {
            let target = MenuTarget()
            let menu = NSMenu()
            let restartItem = SaneStandardMenu.item(
                title: "Restart Finder",
                target: target,
                action: #selector(MenuTarget.action)
            )

            SaneStandardMenu.addCoreUtilityItems(
                to: menu,
                appName: "SaneClick",
                target: target,
                settingsAction: #selector(MenuTarget.action),
                licenseAction: #selector(MenuTarget.action),
                checkForUpdatesAction: #selector(MenuTarget.action),
                configureCheckForUpdates: { $0.isEnabled = false },
                aboutAndBugReportAction: #selector(MenuTarget.action),
                extraUtilityItems: [restartItem],
                quitAction: #selector(MenuTarget.action)
            )

            let actionTitles = menu.items
                .filter { !$0.isSeparatorItem }
                .map(\.title)
            #expect(actionTitles == [
                "Settings...",
                "License...",
                "Check for Updates...",
                "About / Report a Bug...",
                "Restart Finder",
                "Quit SaneClick"
            ])
            #expect(menu.item(withTitle: "Check for Updates...")?.isEnabled == false)
            #expect(SaneStandardMenu.coreUtilityOrder == [
                "Settings...",
                "License...",
                "Check for Updates...",
                "About / Report a Bug...",
                "What's New..."
            ])
        }

        @Test("Shared update menu configurator disables ineligible direct updates")
        func updateMenuConfiguratorUsesSharedAvailabilityState() {
            let target = MenuTarget()
            let item = SaneStandardMenu.checkForUpdatesItem(
                target: target,
                action: #selector(MenuTarget.action)
            )

            SaneStandardMenu.configureUpdateItem(
                item,
                isAvailable: false,
                unavailableStatus: "Updates are available after the app is opened from your Applications folder."
            )

            #expect(!item.isEnabled)
            #expect(item.toolTip == "Updates are available after the app is opened from your Applications folder.")
        }
    }
#endif

struct RuntimeEnvironmentPolicyTests {
    @Test("Normal app launch is not treated as a test run")
    func normalAppLaunch() {
        let result = SaneRuntimeEnvironment.isTestRun(
            environment: [:],
            processName: "SaneClip",
            bundleIdentifier: "com.saneclip.app",
            bundlePath: "/Applications/SaneClip.app"
        )

        #expect(result == false)
    }

    @Test("XCTest env vars mark a test run")
    func xctestEnvironment() {
        let result = SaneRuntimeEnvironment.isTestRun(
            environment: ["XCTestConfigurationFilePath": "/tmp/test.xctestconfiguration"],
            processName: "SaneClip",
            bundleIdentifier: "com.saneclip.app",
            bundlePath: "/Applications/SaneClip.app"
        )

        #expect(result == true)
    }

    @Test("xctest process marks a test run")
    func xctestProcess() {
        let result = SaneRuntimeEnvironment.isTestRun(
            environment: [:],
            processName: "xctest",
            bundleIdentifier: "com.saneclip.appTests",
            bundlePath: "/tmp/SaneClipTests.xctest"
        )

        #expect(result == true)
    }

    @Test("No-keychain fallback stays in the app defaults domain")
    func noKeychainFallbackUsesStandardDefaults() throws {
        let source = try String(
            contentsOf: saneUIPackageRootURL()
                .appendingPathComponent("Sources/SaneUI/License/KeychainService.swift"),
            encoding: .utf8
        )

        #expect(source.contains("fallbackDefaults = .standard"))
    }

    @Test("Keychain bypass controls work only in Debug builds")
    func keychainBypassControlsAreDebugOnly() {
        #expect(KeychainService.shouldBypassKeychain(environment: [:], arguments: [], isDebugBuild: true))
        #expect(!KeychainService.shouldBypassKeychain(
            environment: ["SANEAPPS_ENABLE_KEYCHAIN_IN_DEBUG": "1"],
            arguments: [],
            isDebugBuild: true
        ))
        #expect(KeychainService.shouldBypassKeychain(
            environment: [
                "SANEAPPS_ENABLE_KEYCHAIN_IN_DEBUG": "1",
                "SANEAPPS_DISABLE_KEYCHAIN": "1"
            ],
            arguments: [],
            isDebugBuild: true
        ))
        #expect(KeychainService.shouldBypassKeychain(
            environment: ["SANEAPPS_ENABLE_KEYCHAIN_IN_DEBUG": "1"],
            arguments: ["SaneApp", "--sane-no-keychain"],
            isDebugBuild: true
        ))
        #expect(!KeychainService.shouldBypassKeychain(environment: [:], arguments: [], isDebugBuild: false))
        #expect(!KeychainService.shouldBypassKeychain(
            environment: [:],
            arguments: ["SaneApp", "--sane-no-keychain"],
            isDebugBuild: false
        ))
        #expect(!KeychainService.shouldBypassKeychain(
            environment: ["SANEAPPS_DISABLE_KEYCHAIN": "1"],
            arguments: [],
            isDebugBuild: false
        ))
    }

    @Test("Access group opts items into the data-protection keychain; nil keeps legacy behavior")
    func accessGroupSelectsDataProtectionKeychain() {
        let legacy = KeychainService.makeBaseQuery(
            service: "com.mrsane.SaneHosts",
            account: "license_key",
            accessGroup: nil
        )
        #expect(legacy[kSecAttrService] as? String == "com.mrsane.SaneHosts")
        #expect(legacy[kSecAttrAccount] as? String == "license_key")
        #expect(legacy[kSecUseDataProtectionKeychain] == nil)
        #expect(legacy[kSecAttrAccessGroup] == nil)

        let sandboxed = KeychainService.makeBaseQuery(
            service: "com.saneclip.app",
            account: "license_key",
            accessGroup: nil,
            useDataProtection: true
        )
        #expect(sandboxed[kSecUseDataProtectionKeychain] as? Bool == true)
        #expect(sandboxed[kSecAttrAccessGroup] == nil)

        let modern = KeychainService.makeBaseQuery(
            service: "com.mrsane.SaneHosts",
            account: "license_key",
            accessGroup: "M78L6FXD48.com.mrsane.SaneHosts"
        )
        #expect(modern[kSecAttrService] as? String == "com.mrsane.SaneHosts")
        #expect(modern[kSecUseDataProtectionKeychain] as? Bool == true)
        #expect(modern[kSecAttrAccessGroup] as? String == "M78L6FXD48.com.mrsane.SaneHosts")
    }

    @Test("Legacy login-keychain migration runs for sandboxed apps without an access group")
    func sandboxedDataProtectionStillMigratesLegacyLoginItems() throws {
        let source = try String(
            contentsOf: saneUIPackageRootURL()
                .appendingPathComponent("Sources/SaneUI/License/KeychainService.swift"),
            encoding: .utf8
        )
        #expect(source.contains("usesDataProtectionKeychain"))
        #expect(source.contains("guard usesDataProtectionKeychain else { return nil }"))
        #expect(!source.contains("guard accessGroup != nil else { return nil }"))
    }

}

struct SettingsLocalizationTests {
    private enum DemoSettingsTab: String, SaneSettingsTab {
        case general = "General"

        var icon: String {
            "gearshape"
        }

        var iconColor: Color {
            .white
        }
    }

    @Test("Settings tabs default to their raw title")
    func defaultTabTitleUsesRawValue() {
        #expect(DemoSettingsTab.general.title == "General")
    }

    @Test("Supported language codes drop Base and duplicates")
    func supportedLanguageCodesDropBaseAndDuplicates() {
        let codes = SaneAppLanguageSupport.supportedLanguageCodes(
            localizations: ["Base", "en", "ja", "ja-JP", "de"]
        )

        #expect(codes == ["en", "ja", "de"])
    }

    @Test("Current language prefers the first supported preferred language")
    func selectedLanguagePrefersSupportedPreferredLanguage() {
        let code = SaneAppLanguageSupport.selectedLanguageCode(
            supportedLanguageCodes: ["en", "ja", "de"],
            preferredLanguageCodes: ["fr-CA", "ja-JP", "de-DE"],
            developmentLocalization: "en"
        )

        #expect(code == "ja")
    }

    @Test("Current language falls back to development localization")
    func selectedLanguageFallsBackToDevelopmentLocalization() {
        let code = SaneAppLanguageSupport.selectedLanguageCode(
            supportedLanguageCodes: ["en", "ja"],
            preferredLanguageCodes: ["fr-CA"],
            developmentLocalization: "en"
        )

        #expect(code == "en")
    }
}

struct ReadableHelpStandardTests {
    @Test("SaneUI exposes native hover help with matching accessibility hint")
    func saneHelpUsesAppleNativeHelp() throws {
        let source = try String(
            contentsOf: saneUIPackageRootURL()
                .appendingPathComponent("Sources/SaneUI/Components/SaneHelp.swift"),
            encoding: .utf8
        )

        #expect(source.contains("public struct SaneHelpModifier"))
        #expect(source.contains(".help(text)"))
        #expect(source.contains(".accessibilityHint(text)"))
        #expect(!source.contains("overlay(alignment:"))
        #expect(!source.contains("onHover"))
    }

    @Test("SaneUI Catalog documents visible inline help for important explanations")
    func catalogShowsInlineHelpPattern() throws {
        let source = try String(
            contentsOf: saneUIPackageRootURL()
                .appendingPathComponent("Sources/SaneUICatalog/SaneUICatalogApp.swift"),
            encoding: .utf8
        )

        #expect(source.contains(".saneHelp("))
        #expect(source.contains("SaneInlineHelp("))
    }

    @Test("Shared action buttons keep compact settings labels visible")
    func actionButtonStylePreventsClippedLabels() throws {
        let source = try String(
            contentsOf: saneUIPackageRootURL()
                .appendingPathComponent("Sources/SaneUI/Components/Badge.swift"),
            encoding: .utf8
        )

        #expect(source.contains("public struct SaneActionButtonStyle"))
        #expect(source.contains(".lineLimit(1)"))
        #expect(source.contains(".minimumScaleFactor(1)"))
        #expect(source.contains(".font(SaneTypography.label)"))
        #expect(source.contains(".fixedSize(horizontal: !expandsHorizontally, vertical: false)"))
        #expect(!source.contains(".fixedSize(horizontal: false, vertical: true)"))
    }

    @Test("Settings cards fill their column and keep white text readable over any backdrop")
    @MainActor
    func compactSectionsFillTheirAvailableColumn() throws {
        func sample(over background: Color) throws -> NSColor {
            let renderer = ImageRenderer(
                content: ZStack {
                    background
                    CompactSection("Layout probe", icon: "square.grid.2x2") {
                        Text("Short content")
                            .foregroundStyle(.white)
                            .padding(12)
                    }
                }
                .frame(width: 400, height: 110)
                .preferredColorScheme(.dark)
            )
            renderer.scale = 1
            let image = try #require(renderer.nsImage)
            let tiff = try #require(image.tiffRepresentation)
            let bitmap = try #require(NSBitmapImageRep(data: tiff))
            return try #require(bitmap.colorAt(x: 380, y: 70)?.usingColorSpace(.deviceRGB))
        }

        let dark = try sample(over: .black)
        let light = try sample(over: .white)
        // A collapsed card or translucent wash exposes the changing backdrop.
        for (a, b) in zip(
            [dark.redComponent, dark.greenComponent, dark.blueComponent],
            [light.redComponent, light.greenComponent, light.blueComponent]
        ) {
            #expect(abs(a - b) < 0.005)
        }
        func linear(_ value: CGFloat) -> CGFloat {
            value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        let luminance = 0.2126 * linear(light.redComponent)
            + 0.7152 * linear(light.greenComponent)
            + 0.0722 * linear(light.blueComponent)
        #expect(1.05 / (luminance + 0.05) >= 7)
        #expect(light.greenComponent > 0.02)
        #expect(light.blueComponent > 0.02)
    }
}

#if canImport(AppKit)
    struct PermissionGuidanceTests {
        @Test("System Settings destinations use Apple preference URLs")
        func systemSettingsDestinationsUsePreferenceURLs() {
            #expect(SaneSystemSettingsDestination.automation.url.absoluteString.contains("Privacy_Automation"))
            #expect(SaneSystemSettingsDestination.screenRecording.url.absoluteString.contains("Privacy_ScreenCapture"))
            #expect(SaneSystemSettingsDestination.microphone.url.absoluteString.contains("Privacy_Microphone"))
        }

        @Test("Permission guidance uses shared styling and hover help")
        func permissionGuidanceUsesSharedStyling() throws {
            let source = try String(
                contentsOf: saneUIPackageRootURL()
                    .appendingPathComponent("Sources/SaneUI/Components/SanePermissionGuidanceView.swift"),
                encoding: .utf8
            )

            #expect(source.contains("SaneActionButtonStyle"))
            #expect(source.contains(".saneHelp("))
            #expect(!source.contains(".foregroundStyle(.secondary)"))
            #expect(!source.contains(".buttonStyle(.bordered"))
            #expect(!source.contains("minWidth: 520"))
        }
    }

    struct AppStorageTests {
        @Test("Shared storage helper keeps app internals out of Documents")
        func sharedStorageHelperAvoidsDocuments() throws {
            let source = try String(
                contentsOf: saneUIPackageRootURL()
                    .appendingPathComponent("Sources/SaneUI/Components/SaneAppStorage.swift"),
                encoding: .utf8
            )

            #expect(source.contains(".applicationSupportDirectory"))
            #expect(source.contains(".cachesDirectory"))
            #expect(source.contains(".libraryDirectory"))
            #expect(!source.contains(".documentDirectory"))
        }
    }

    struct SettingsContainerTests {
        @Test("Shared settings page pins one gutter so tab switches cannot shift the left margin")
        func settingsPagePinsOneGutterAndContentWidth() throws {
            let source = try String(
                contentsOf: saneUIPackageRootURL()
                    .appendingPathComponent("Sources/SaneUI/Components/Section.swift"),
                encoding: .utf8
            )

            #expect(source.contains("public struct SaneSettingsPage"))
            #expect(source.contains("public enum SaneSettingsChrome"))
            #expect(source.contains("public static let gutter: CGFloat = 20"))
            #expect(source.contains("public static let stackSpacing: CGFloat = 24"))
            #expect(source.contains(".frame(maxWidth: .infinity, alignment: .topLeading)"))
            #expect(!source.contains(".padding(18)"))
        }

        @Test("Inline help uses the same 14pt inset as CompactRow labels")
        func inlineHelpMatchesCompactRowInset() throws {
            let source = try String(
                contentsOf: saneUIPackageRootURL()
                    .appendingPathComponent("Sources/SaneUI/Components/SaneHelp.swift"),
                encoding: .utf8
            )

            #expect(source.contains(".padding(.horizontal, 14)"))
            #expect(source.contains(".padding(.bottom, 12)"))
        }

        @Test("Settings sidebar uses deterministic button selection")
        func settingsSidebarUsesDeterministicButtonSelection() throws {
            let source = try String(
                contentsOf: saneUIPackageRootURL()
                    .appendingPathComponent("Sources/SaneUI/Components/SaneSettingsContainer.swift"),
                encoding: .utf8
            )

            #expect(source.contains("HStack(spacing: 0)"))
            #expect(source.contains("ScrollViewReader { proxy in"))
            #expect(source.contains("ScrollView(.vertical, showsIndicators: true)"))
            #expect(source.contains("selection.wrappedValue = tab"))
            #expect(source.contains(".accessibilityAddTraits(selection.wrappedValue == tab ? .isSelected : [])"))
            #expect(source.contains(".id(tab.id)"))
            #expect(source.contains("didRevealInitialSidebarSelection"))
            #expect(source.contains("proxy.scrollTo(selectedTab.id, anchor: .center)"))
            #expect(source.contains("private struct SaneSettingsBackground: View"))
            #expect(source.contains("SanePalette.navy"))
            #expect(source.contains(".background(SaneSettingsBackground())"))
            #expect(!source.contains("VisualEffectBlur"))
            #expect(!source.contains("NavigationSplitView"))
            #expect(source.contains("public final class SaneSettingsWindow: NSWindow"))
            #expect(source.contains("func saneIgnoreIntrinsicWindowSize()"))
            #expect(source.contains("func saneApplySettingsChrome(preferIdealSize: Bool = true)"))
            #expect(source.contains("public static let maxWidth: CGFloat = SaneSettingsWindowMetrics.maxWidth"))
            #expect(source.contains("sizingOptions = []"))
            #expect(source.contains("contentMaxSize = maxSize"))
            #expect(source.contains("override public func performKeyEquivalent(with event: NSEvent)"))
            #expect(source.contains("forwardPasteToFirstResponder()"))
            #expect(source.contains("#selector(NSText.paste(_:))"))
            #expect(!source.contains("case .about: .secondary"))
        }
    }

    struct AboutLicenseCatalogTests {
        @Test("Common license entries are centralized")
        func commonLicenseEntriesAreCentralized() {
            #expect(SaneAboutLicenseCatalog.sparkle.name == "Sparkle")
            #expect(SaneAboutLicenseCatalog.keyboardShortcuts.text == "MIT License")
            #expect(SaneAboutLicenseCatalog.saneUI.text == "PolyForm Shield 1.0.0")
        }
    }
#endif

struct WelcomeGateFlowPolicyTests {
    @Test("Direct trial copy uses one neutral trial-then-purchase model")
    func directTrialCopyIsNeutral() {
        #expect(WelcomeGateDirectTrialCopy.trialTitle == "14-Day Trial")
        #expect(WelcomeGateDirectTrialCopy.purchaseTitle == "Buy once")
        #expect(WelcomeGateDirectTrialCopy.expiredTitle == "Your trial has ended")
        #expect(WelcomeGateDirectTrialCopy.title(
            isLicensed: false,
            isTrialActive: false,
            hasExpiredTrial: false
        ) == "14-Day Trial")
        #expect(WelcomeGateDirectTrialCopy.title(
            isLicensed: false,
            isTrialActive: false,
            hasExpiredTrial: true
        ) == "Your trial has ended")
        #expect(WelcomeGateDirectTrialCopy.purchaseLabel(price: "$14.99") == "Buy once — $14.99")

        #expect(WelcomeGateDirectTrialCopy.completionLabel(
            isLicensed: false,
            isTrialActive: true,
            hasExpiredTrial: false,
            appName: "SaneHosts"
        ) == "Continue Trial")
        #expect(WelcomeGateDirectTrialCopy.completionLabel(
            isLicensed: true,
            isTrialActive: false,
            hasExpiredTrial: false,
            appName: "SaneHosts"
        ) == "Start Using SaneHosts")
        #expect(WelcomeGateDirectTrialCopy.completionLabel(
            isLicensed: false,
            isTrialActive: false,
            hasExpiredTrial: true,
            appName: "SaneHosts"
        ) == "Buy once")

        let summaryFeatures = WelcomeGateDirectTrialCopy.summaryFeatures([
            ("1.circle", "One"),
            ("2.circle", "Two"),
            ("3.circle", "Three"),
            ("4.circle", "Four"),
            ("5.circle", "Five")
        ])
        #expect(summaryFeatures.count == 4)
        #expect(summaryFeatures.map(\.text) == ["One", "Two", "Three", "Four"])

        let renderedCopy = [
            WelcomeGateDirectTrialCopy.trialTitle,
            WelcomeGateDirectTrialCopy.purchaseTitle,
            WelcomeGateDirectTrialCopy.expiredTitle,
            WelcomeGateDirectTrialCopy.message(
                isLicensed: false,
                isTrialActive: true,
                hasExpiredTrial: false,
                daysRemaining: 7,
                appName: "SaneHosts"
            )
        ].joined(separator: " ").lowercased()
        let words = renderedCopy.split { !$0.isLetter }
        #expect(!words.contains("basic"))
        #expect(!words.contains("pro"))
        #expect(WelcomeGateDirectTrialCopy.message(
            isLicensed: false,
            isTrialActive: false,
            hasExpiredTrial: false,
            daysRemaining: nil,
            appName: "SaneHosts"
        ).contains("SaneHosts stops until you buy once"))
    }

    @Test("Only SaneClip keeps saving through the end of a trial session")
    func clipTrialAndPasteModes() throws {
        func message(_ app: String, days: Int?) -> String {
            WelcomeGateDirectTrialCopy.message(isLicensed: false, isTrialActive: days != nil,
                                               hasExpiredTrial: false, daysRemaining: days, appName: app)
        }
        for app in ["SaneHosts", "SaneClick", "SaneVideo", "SaneSales", "SaneSync", "Other"] {
            #expect(message(app, days: nil) == "Every feature is included. After 14 days \(app) stops until you buy once.")
            #expect(message(app, days: 1) == "1 day remaining. After that, \(app) stops until you buy once.")
            #expect(message(app, days: 7) == "7 days remaining. After that, \(app) stops until you buy once.")
        }
        for days in [nil, 1, 7] {
            let copy = message("SaneClip", days: days)
            #expect(copy.contains("SaneClip keeps saving until you quit"))
            #expect(copy.contains("buy once to open it again"))
            #expect(copy.contains("14 days"))
        }
        let source = try String(contentsOf: saneUIPackageRootURL()
            .appendingPathComponent("Sources/SaneUI/License/WelcomeGateView.swift"), encoding: .utf8)
        #expect(!source.contains("Original keeps formatting"))
        #expect(source.components(separatedBy: "Standard pastes the saved clip.").count == 3)
    }

    @Test("Direct onboarding branches around the tier chooser")
    func directOnboardingUsesNeutralSummaryInsteadOfTierChooser() throws {
        let source = try String(
            contentsOf: saneUIPackageRootURL()
                .appendingPathComponent("Sources/SaneUI/License/WelcomeGateView.swift"),
            encoding: .utf8
        )

        #expect(source.contains("if usesDirectTrialFlow {\n            directTrialSummaryView"))
        #expect(source.contains("if usesDirectTrialFlow {\n                directTrialFeaturesPage"))
        #expect(source.contains("licenseService.distributionChannel == .direct"))
        #expect(source.contains("if licenseService.hasExpiredProTrial, !usesDonationSupport {\n                trialOutcomeCard"))
    }

    @Test("Permission onboarding scrolls instead of clipping content or controls")
    func permissionOnboardingUsesBoundedScrolling() throws {
        let source = try String(
            contentsOf: saneUIPackageRootURL()
                .appendingPathComponent("Sources/SaneUI/License/WelcomeGateView.swift"),
            encoding: .utf8
        )

        #expect(source.contains("private var permissionPage: some View {\n        ScrollView(.vertical, showsIndicators: true)"))
        #expect(source.contains(".frame(maxWidth: .infinity, maxHeight: .infinity)"))
        #expect(source.contains("WelcomeGateLayoutPolicy.frameSize(appSlug: appSlug)"))
        #expect(source.contains(".saneWindowContentSize(frameSize)"))
        #expect(source.contains(".frame(maxWidth: 720)"))
        #expect(!source.contains(".frame(width: 250)"))
        #expect(source.contains("Protection status updates in real time."))
    }

    @Test("Welcome Next control is labeled for accessibility automation")
    func welcomeNextButtonExposesStableAccessibility() throws {
        let source = try String(
            contentsOf: saneUIPackageRootURL()
                .appendingPathComponent("Sources/SaneUI/License/WelcomeGateView.swift"),
            encoding: .utf8
        )

        #expect(source.contains(".accessibilityLabel(\"Next\")"))
        #expect(source.contains(".accessibilityIdentifier(\"welcome-next\")"))
        #expect(source.contains(".accessibilityAddTraits(.isButton)"))
    }

    @Test("Setapp editions never claim that no usage is reported")
    func setappWelcomeSaysWhatSetappIsTold() {
        #expect(WelcomeGateCopy.usageReportingLine(channel: .setapp)
            == "Setapp is told that the app is being used, not what you do with it.")
        for channel in [SaneDistributionChannel.direct, .appStore] {
            #expect(WelcomeGateCopy.usageReportingLine(channel: channel) == "No usage counts or analytics are sent.")
        }
    }

    @Test("Default onboarding privacy copy matches the telemetry boundary")
    func defaultOnboardingPrivacyCopyMatchesTelemetryBoundary() throws {
        let source = try String(
            contentsOf: saneUIPackageRootURL()
                .appendingPathComponent("Sources/SaneUI/License/WelcomeGateView.swift"),
            encoding: .utf8
        )

        #expect(source.contains("Your files, scripts, clipboard, and other personal content are not captured."))
        #expect(source.contains("No usage counts or analytics are sent."))
        #expect(!source.contains("product events may be sent"))
        #expect(!source.contains("No data collected."))
        #expect(!source.contains("No extra setup is required here."))
    }

    @Test("Welcome gate accepts tier copy overrides")
    @MainActor
    func welcomeGateAcceptsTierCopyOverrides() {
        let service = LicenseService(
            appName: "SaneClick",
            purchaseBackend: .appStore(productID: "com.saneclick.app.pro.unlock.v3"),
            keychain: MockKeychainService()
        )

        let view = WelcomeGateView(
            appName: "SaneClick",
            appIcon: "cursorarrow.click.2",
            freeFeatures: [("star.fill", "9 core Finder actions")],
            proFeatures: [("checkmark", "Everything in Basic, plus:")],
            freeTierPrice: "Included",
            proTierPriceOverride: "One-time unlock",
            licenseService: service,
            initialPage: 6
        )

        #expect(String(describing: type(of: view)).contains("WelcomeGateView"))
    }

    @Test("Welcome window supports persisting and restoring onboarding page state")
    func welcomeWindowSupportsResumingCurrentPage() throws {
        let source = try String(
            contentsOf: saneUIPackageRootURL()
                .appendingPathComponent("Sources/SaneUI/License/WelcomeGateView.swift"),
            encoding: .utf8
        )

        #expect(source.contains("private let onPageChange: ((Int) -> Void)?"))
        #expect(source.contains(".onAppear {\n            onPageChange?(currentPage)"))
        #expect(!source.contains("EventTracker"))
        #expect(source.contains(".onChange(of: currentPage) { _, newValue in\n            onPageChange?(newValue)\n        }"))
        #expect(source.contains("initialPage: Int = 0,"))
        #expect(source.contains("onPageChange: ((Int) -> Void)? = nil"))
        #expect(source.contains("initialPage: initialPage,"))
        #expect(source.contains("onPageChange: onPageChange"))
    }

    @Test("Welcome window does not auto-dismiss active Pro trials")
    func welcomeWindowDoesNotAutoDismissActiveProTrials() throws {
        let source = try String(
            contentsOf: saneUIPackageRootURL()
                .appendingPathComponent("Sources/SaneUI/License/WelcomeGateView.swift"),
            encoding: .utf8
        )

        #expect(source.contains("guard !licenseService.isProTrialActive else { return }"))
    }

    @Test("Companion recommendations use app-specific visual cards")
    func companionRecommendationsUseVisualCards() throws {
        let source = try String(
            contentsOf: saneUIPackageRootURL()
                .appendingPathComponent("Sources/SaneUI/License/WelcomeGateView.swift"),
            encoding: .utf8
        )

        #expect(source.contains("private struct CompanionAppCard: View"))
        #expect(source.contains("Bundle.module.url(forResource: resourceName, withExtension: \"png\")"))
        #expect(source.contains("private struct CompanionIconImage: View"))
        #expect(source.contains("iconResourceName: theme.iconResourceName"))
        #expect(source.contains("Text(\"More helpful SaneApps\")"))
        #expect(source.contains("Text(\"Open\")"))
        #expect(source.contains("\"SaneBarIcon\""))
        #expect(!source.localizedCaseInsensitiveContains("menu bar clutter"), "That is the retired app; SaneBar hides feeds in Safari")
        #expect(source.contains("\"SaneClickIcon\""))
        #expect(source.contains("\"SaneClipIcon\""))
        #expect(source.contains("\"SaneHostsIcon\""))
        #expect(!source.contains(".font(.system(size: 11))"))
    }

    @Test("Onboarding primary buttons use the shared selected-control gradient")
    func onboardingPrimaryButtonsUseSelectedControlGradient() throws {
        let source = try String(
            contentsOf: saneUIPackageRootURL()
                .appendingPathComponent("Sources/SaneUI/License/WelcomeGateView.swift"),
            encoding: .utf8
        )

        #expect(source.contains("SaneGlassRoundedBackground("))
        #expect(source.contains("tint: SanePanelChrome.accentTeal"))
        #expect(source.contains("edgeTint: SanePanelChrome.accentHighlight"))
        #expect(!source.contains("colors: [saneAccentSoft.opacity(0.98), saneAccent.opacity(0.98)]"))
    }

    @Test("Pro user always lands on Get Started")
    func proUserLabel() {
        let label = WelcomeGateFlowPolicy.finalPrimaryButtonLabel(
            isPro: true,
            selectedTier: .pro,
            usesAppStorePurchase: true
        )
        #expect(label == "Get Started")
    }

    @Test("Basic user selecting Pro on App Store shows Unlock Pro")
    func appStoreBasicSelectingProLabel() {
        let label = WelcomeGateFlowPolicy.finalPrimaryButtonLabel(
            isPro: false,
            selectedTier: .pro,
            usesAppStorePurchase: true
        )
        #expect(label == "Buy Once")
    }

    @Test("Basic user selecting Pro on web build shows Get Started")
    func webBasicSelectingProLabel() {
        let label = WelcomeGateFlowPolicy.finalPrimaryButtonLabel(
            isPro: false,
            selectedTier: .pro,
            usesAppStorePurchase: false
        )
        #expect(label == "Get Started")
    }

    @Test("Basic user selecting Basic shows Get Started")
    func basicTierLabel() {
        let label = WelcomeGateFlowPolicy.finalPrimaryButtonLabel(
            isPro: false,
            selectedTier: .free,
            usesAppStorePurchase: true
        )
        #expect(label == "Get Started")
    }

    @Test("Setapp selection stays on Get Started")
    func setappLabel() {
        let label = WelcomeGateFlowPolicy.finalPrimaryButtonLabel(
            isPro: false,
            selectedTier: .pro,
            channel: .setapp
        )
        #expect(label == "Get Started")
    }

    @Test("Policy action is purchase for App Store Basic+Pro selection")
    func appStoreAction() {
        let action = WelcomeGateFlowPolicy.finalPrimaryAction(
            isPro: false,
            selectedTier: .pro,
            usesAppStorePurchase: true
        )
        #expect(action == .purchasePro)
    }

    @Test("Policy action is checkout for web Basic+Pro selection")
    func webAction() {
        let action = WelcomeGateFlowPolicy.finalPrimaryAction(
            isPro: false,
            selectedTier: .pro,
            usesAppStorePurchase: false
        )
        #expect(action == .openCheckout)
    }

    @Test("Policy action is complete for Setapp Basic+Pro selection")
    func setappAction() {
        let action = WelcomeGateFlowPolicy.finalPrimaryAction(
            isPro: false,
            selectedTier: .pro,
            channel: .setapp
        )
        #expect(action == .complete)
    }
}

struct SaneLicenseServiceTests {
    @Test("Direct defaults use simple access labels")
    @MainActor
    func directDefaultsUseSimpleAccessLabels() {
        let service = LicenseService(
            appName: "SaneHosts",
            checkoutURL: LicenseService.directCheckoutURL(appSlug: "sanehosts"),
            keychain: MockKeychainService()
        )

        #expect(service.alternateUnlockLabel == "Buy SaneHosts")
        #expect(service.alternateEntryLabel == "Enter License Key")
        #expect(service.accessManagementLabel == "Deactivate License")
    }

    @Test("SaneVideo direct price matches the SaneApps Pro price")
    @MainActor
    func saneVideoDirectPriceMatchesSaneAppsProPrice() {
        let service = LicenseService(
            appName: "SaneVideo",
            checkoutURL: LicenseService.directCheckoutURL(appSlug: "sanevideo"),
            keychain: MockKeychainService()
        )

        #expect(service.displayPriceLabel == "$14.99")
    }

    @Test("Unavailable keychain does not mint a new Pro trial")
    @MainActor
    func unavailableKeychainDoesNotStartANewProTrial() throws {
        setenv("SANEAPPS_FORCE_LICENSE_CHECK", "1", 1)
        defer { unsetenv("SANEAPPS_FORCE_LICENSE_CHECK") }
        let suiteName = "tests.saneui.unavailablekeychain.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let service = LicenseService(
            appName: "SaneClip",
            checkoutURL: LicenseService.directCheckoutURL(appSlug: "saneclip"),
            keychain: UnavailableKeychainService(),
            proTrial: .init(storageKeyPrefix: "saneclip.pro_trial"),
            userDefaults: defaults
        )

        service.checkCachedLicense()

        #expect(!service.isLicensed)
        #expect(!service.isPro)
        #expect(!service.isProTrialActive)
        #expect(!service.hasExpiredProTrial)
        #expect(defaults.object(forKey: "saneclip.pro_trial.started_at") == nil)
        #expect(defaults.bool(forKey: "sane.license.unlocked") == false)
    }

    @Test("Opt-in direct Pro trial starts automatically without a cached license")
    @MainActor
    func optInDirectProTrialStartsAutomaticallyWithoutCachedLicense() throws {
        setenv("SANEAPPS_FORCE_LICENSE_CHECK", "1", 1)
        defer { unsetenv("SANEAPPS_FORCE_LICENSE_CHECK") }
        let suiteName = "tests.saneui.protrial.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let keychain = MockKeychainService()

        let service = LicenseService(
            appName: "SaneHosts",
            checkoutURL: LicenseService.directCheckoutURL(appSlug: "sanehosts"),
            keychain: keychain,
            proTrial: .init(storageKeyPrefix: "tests.sanehosts.trial"),
            userDefaults: defaults
        )

        service.checkCachedLicense()

        #expect(!service.isLicensed)
        #expect(service.isPro)
        #expect(service.isProTrialActive)
        #expect(service.proAccessBadgeTitle == "Trial")
        #expect(service.proTrialDaysRemaining == 14)
        #expect(defaults.object(forKey: "tests.sanehosts.trial.started_at") != nil)
        #expect(try keychain.string(forKey: "tests.sanehosts.trial.started_at") != nil)
    }

    @Test("SaneClick direct price matches the live one-time price")
    @MainActor
    func saneClickDirectPriceMatchesLivePrice() {
        let service = LicenseService(
            appName: "SaneClick",
            checkoutURL: LicenseService.directCheckoutURL(appSlug: "saneclick"),
            keychain: MockKeychainService()
        )

        #expect(service.displayPriceLabel == "$14.99")
    }

    @Test("The App Store never shows a hardcoded US price while loading")
    @MainActor
    func appStoreDoesNotGuessStorefrontPrice() {
        let service = LicenseService(
            appName: "SaneClick",
            purchaseBackend: .appStore(productID: "com.saneclick.app.pro.actions.v4"),
            keychain: MockKeychainService()
        )

        #expect(service.displayPriceLabel == "See price")
    }

    @Test("Checkout refreshes the localized offer and requires a new tap when the quote changed")
    @MainActor
    func appStoreQuoteChange() async {
        let service = LicenseService(appName: "SaneClick", purchaseBackend: .appStore(productID: "sku"), keychain: MockKeychainService())
        service.applyDemoState(isLicensed: false, appStoreDisplayPrice: "$9.99")
        var purchases = 0
        service.loadStoreOffer = { id in
            #expect(id == "sku")
            return .init(displayPrice: "$12.99") {
                purchases += 1
                return .userCancelled
            }
        }
        await service.purchasePro()
        #expect(purchases == 0)
        #expect(service.displayPriceLabel == "$12.99")
        #expect(service.purchaseError?.contains("$12.99") == true)
        // An old retry alert can remain on screen after the storefront changes.
        await service.purchasePro(reviewedPrice: "$9.99")
        #expect(purchases == 0)
        #expect(service.purchaseError?.contains("$12.99") == true)
        await service.purchasePro()
        #expect(purchases == 1)
        #expect(service.purchaseError == nil)
        #expect(!service.isPurchasing)
        #expect(!service.isLicensed)
    }

    @Test("Invalidating a storefront removes stale prices even if the new product is unavailable")
    @MainActor
    func appStoreQuoteUnavailable() async {
        let service = LicenseService(appName: "SaneClip", purchaseBackend: .appStore(productID: "sku"), keychain: MockKeychainService())
        service.applyDemoState(isLicensed: false, appStoreDisplayPrice: "$14.99")
        service.loadStoreOffer = { _ in nil }
        await service.storefrontChanged()
        #expect(service.appStoreDisplayPrice == nil)
        #expect(service.purchaseError != nil)
        await service.purchasePro()
        #expect(!service.isPurchasing)
        #expect(!service.isLicensed)
        service.loadStoreOffer = { _ in .init(displayPrice: "19,99 €") { .userCancelled } }
        await service.preloadAppStoreProduct()
        #expect(service.displayPriceLabel == "19,99 €")
        #expect(service.purchaseError == nil)
    }

    @Test("An old storefront response cannot overwrite a newer localized quote")
    @MainActor
    func appStoreOutOfOrderPricing() async {
        let service = LicenseService(appName: "SaneClip", purchaseBackend: .appStore(productID: "sku"), keychain: MockKeychainService())
        service.loadStoreOffer = { [weak service] _ in
            service?.loadStoreOffer = { _ in .init(displayPrice: "$19.99") { .userCancelled } }
            await service?.storefrontChanged()
            return .init(displayPrice: "$14.99") { .userCancelled }
        }
        await service.preloadAppStoreProduct()
        #expect(service.appStoreDisplayPrice == "$19.99")
    }

    @Test("A storefront change during a payment sheet requests a new quote and never auto-retries")
    @MainActor
    func appStoreSignInDuringPurchase() async {
        let service = LicenseService(appName: "SaneClick", purchaseBackend: .appStore(productID: "sku"), keychain: MockKeychainService())
        var calls = 0
        service.loadStoreOffer = { _ in
            .init(displayPrice: calls == 0 ? "$9.99" : "$12.99") {
                calls += 1
                throw LicenseService.StoreOfferError.storefrontChanged
            }
        }
        await service.purchasePro()
        #expect(calls == 0)
        #expect(service.displayPriceLabel == "$9.99")
        await service.purchasePro()
        #expect(calls == 1)
        #expect(service.displayPriceLabel == "$12.99")
        #expect(service.purchaseError?.contains("region changed") == true)
        #expect(!service.isPurchasing)
        #expect(!service.isLicensed)
    }

    @Test("A failed restore can retry without starting a purchase, and cancelling leaves the license intact")
    @MainActor
    func appStoreRestoreRecovery() async {
        let service = LicenseService(appName: "SaneClip", purchaseBackend: .appStore(productID: "sku"), keychain: MockKeychainService())
        service.applyDemoState(isLicensed: true)
        service.syncAppStore = { throw StoreKitError.unknown }
        await service.restorePurchases()
        #expect(service.purchaseError?.contains("Restore failed") == true)
        #expect(!service.isPurchasing)
        service.syncAppStore = { throw StoreKitError.userCancelled }
        await service.restorePurchases()
        #expect(service.purchaseError == nil)
        #expect(service.isLicensed)
        #expect(!service.isPurchasing)
    }

    @Test("Failed purchases permit explicit retry, cancellation is quiet and pending approval cannot double-submit")
    @MainActor
    func appStorePurchaseRecovery() async {
        let service = LicenseService(appName: "SaneClip", purchaseBackend: .appStore(productID: "sku"), keychain: MockKeychainService())
        service.applyDemoState(isLicensed: false, appStoreDisplayPrice: "$19.99")
        var attempts = 0
        service.loadStoreOffer = { _ in
            .init(displayPrice: "$19.99") {
                attempts += 1
                switch attempts {
                case 1: throw StoreKitError.unknown
                case 2: throw StoreKitError.userCancelled
                default: return .pending
                }
            }
        }
        await service.purchasePro()
        #expect(service.purchaseError != nil)
        #expect(!service.isPurchasing)
        await service.purchasePro()
        #expect(service.purchaseError == nil)
        await service.purchasePro()
        #expect(service.purchaseError == LicenseService.pendingApproval)
        await service.purchasePro()
        #expect(attempts == 3)
        service.syncAppStore = { throw CancellationError() }
        await service.restorePurchases()
        #expect(service.purchaseError == LicenseService.pendingApproval)
        service.purchaseError = nil // dismissing a message must not authorize another payment
        await service.purchasePro()
        #expect(service.purchaseError == LicenseService.pendingApproval)
        #expect(attempts == 3)
        service.syncAppStore = { throw StoreKitError.unknown }
        await service.restorePurchases()
        #expect(service.purchaseError == "Restore failed. Please try again.")
        await service.purchasePro()
        #expect(attempts == 3)
        await service.storefrontChanged()
        #expect(service.purchaseError == nil)
        await service.purchasePro()
        #expect(attempts == 4)
        #expect(!service.isLicensed)
        #expect(!service.isPurchasing)
    }

    @Test("Expired Pro trial removes Pro access")
    @MainActor
    func expiredProTrialRemovesProAccess() throws {
        setenv("SANEAPPS_FORCE_LICENSE_CHECK", "1", 1)
        defer { unsetenv("SANEAPPS_FORCE_LICENSE_CHECK") }
        let suiteName = "tests.saneui.expiredtrial.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let keychain = MockKeychainService()
        try keychain.set(String(Date().addingTimeInterval(-15 * 86400).timeIntervalSince1970), forKey: "tests.sanehosts.trial.started_at")

        let service = LicenseService(
            appName: "SaneHosts",
            checkoutURL: LicenseService.directCheckoutURL(appSlug: "sanehosts"),
            keychain: keychain,
            proTrial: .init(storageKeyPrefix: "tests.sanehosts.trial"),
            userDefaults: defaults
        )

        service.checkCachedLicense()

        #expect(!service.isLicensed)
        #expect(!service.isPro)
        #expect(!service.isProTrialActive)
        #expect(service.hasExpiredProTrial)
        #expect(service.proAccessDetail == "Trial ended")
    }

    @Test("Pro trial last-seen timestamp prevents clock rollback extension")
    @MainActor
    func proTrialLastSeenTimestampPreventsClockRollbackExtension() throws {
        setenv("SANEAPPS_FORCE_LICENSE_CHECK", "1", 1)
        defer { unsetenv("SANEAPPS_FORCE_LICENSE_CHECK") }
        let suiteName = "tests.saneui.rollbacktrial.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let keychain = MockKeychainService()
        try keychain.set(String(Date().addingTimeInterval(-13 * 86400).timeIntervalSince1970), forKey: "tests.sanehosts.trial.started_at")
        try keychain.set(String(Date().addingTimeInterval(2 * 86400).timeIntervalSince1970), forKey: "tests.sanehosts.trial.last_seen_at")

        let service = LicenseService(
            appName: "SaneHosts",
            checkoutURL: LicenseService.directCheckoutURL(appSlug: "sanehosts"),
            keychain: keychain,
            proTrial: .init(storageKeyPrefix: "tests.sanehosts.trial"),
            userDefaults: defaults
        )

        service.checkCachedLicense()

        #expect(!service.isLicensed)
        #expect(!service.isPro)
        #expect(!service.isProTrialActive)
        #expect(service.hasExpiredProTrial)
        #expect(service.proAccessDetail == "Trial ended")
    }

    @Test("Force-free mode disables active Pro trial access")
    @MainActor
    func forceFreeModeDisablesActiveProTrialAccess() throws {
        setenv("SANEAPPS_FORCE_FREE_MODE", "1", 1)
        setenv("SANEAPPS_FORCE_LICENSE_CHECK", "1", 1)
        defer {
            unsetenv("SANEAPPS_FORCE_FREE_MODE")
            unsetenv("SANEAPPS_FORCE_LICENSE_CHECK")
        }
        let suiteName = "tests.saneui.forcefree.trial.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let service = LicenseService(
            appName: "SaneHosts",
            checkoutURL: LicenseService.directCheckoutURL(appSlug: "sanehosts"),
            keychain: MockKeychainService(),
            proTrial: .init(storageKeyPrefix: "tests.sanehosts.trial"),
            userDefaults: defaults
        )

        service.checkCachedLicense()

        #expect(!service.isLicensed)
        #expect(!service.isPro)
        #expect(!service.isProTrialActive)
        #expect(defaults.object(forKey: "tests.sanehosts.trial.started_at") == nil)
    }

    @Test("Direct copy uses app-provided labels")
    @MainActor
    func directCopyUsesAppProvidedLabels() {
        let copy = LicenseService.DirectCopy(
            alternateUnlockLabel: "Use Activation Code",
            alternateEntryLabel: "Enter Code",
            accessManagementLabel: "Remove Unlock",
            alternateEntryInstruction: "Paste your activation code from the confirmation email."
        )
        let service = LicenseService(
            appName: "SaneClick",
            checkoutURL: LicenseService.directCheckoutURL(appSlug: "saneclick"),
            keychain: MockKeychainService(),
            directCopy: copy
        )

        #expect(service.alternateUnlockLabel == "Use Activation Code")
        #expect(service.alternateEntryLabel == "Enter Code")
        #expect(service.accessManagementLabel == "Remove Unlock")
        #expect(service.alternateEntryInstruction == "Paste your activation code from the confirmation email.")
    }

    @Test("Setapp purchase backend starts unlocked")
    @MainActor
    func setappPurchaseBackendStartsUnlocked() {
        let service = LicenseService(
            appName: "SaneClip",
            purchaseBackend: .setapp,
            keychain: MockKeychainService()
        )

        service.checkCachedLicense()

        #expect(service.isLicensed)
        #expect(service.isPro)
        #expect(service.hasCompletedPurchaseStateRefresh)
        #expect(service.validationError == nil)
        #expect(service.purchaseError == nil)
    }

    @Test("Force-pro override unlocks App Store builds in Release customer-UI fixtures")
    @MainActor
    func forceProOverrideUnlocksAppStoreBuildsDeterministically() {
        setenv("SANEAPPS_FORCE_PRO_MODE", "1", 1)
        defer { unsetenv("SANEAPPS_FORCE_PRO_MODE") }

        let service = LicenseService(
            appName: "SaneSales",
            purchaseBackend: .appStore(productID: "com.sanesales.app.pro.unlock.v2"),
            keychain: MockKeychainService()
        )

        service.checkCachedLicense()

        #expect(service.isLicensed)
        #expect(service.isPro)
        #expect(service.hasCompletedPurchaseStateRefresh)
        #expect(service.validationError == nil)
        #expect(service.purchaseError == nil)
    }

    @Test("App Store purchase state remains pending until entitlement refresh")
    @MainActor
    func appStorePurchaseStateRemainsPendingUntilEntitlementRefresh() {
        let service = LicenseService(
            appName: "SaneSales",
            purchaseBackend: .appStore(productID: "com.sanesales.app.pro.unlock.v2"),
            keychain: MockKeychainService()
        )

        service.checkCachedLicense()

        #expect(!service.hasCompletedPurchaseStateRefresh)
    }

    @Test("App Store backend listens for transaction updates and active refreshes")
    func appStoreBackendListensForTransactionUpdatesAndActiveRefreshes() throws {
        let source = try String(
            contentsOf: saneUIPackageRootURL()
                .appendingPathComponent("Sources/SaneUI/License/LicenseService.swift"),
            encoding: .utf8
        )

        #expect(source.contains("Transaction.updates"))
        #expect(source.contains("Transaction.unfinished"))
        #expect(source.contains("Transaction.latest(for: productID)"))
        #expect(source.contains("didBecomeActiveNotification"))
        #expect(source.contains("configureAppStoreObservationIfNeeded()"))
    }
}

struct SharedLicenseUIPolicyTests {
    @Test("Shared upsell uses entry label for direct key path")
    func sharedUpsellUsesEntryLabelForDirectKeyPath() throws {
        let source = try String(
            contentsOf: saneUIPackageRootURL()
                .appendingPathComponent("Sources/SaneUI/License/ProUpsellView.swift"),
            encoding: .utf8
        )

        #expect(source.contains("Button(licenseService.alternateEntryLabel)"))
        #expect(!source.contains("Button(licenseService.alternateUnlockLabel)"))
        #expect(source.contains("Buy \\(licenseService.appName) — \\(licenseService.displayPriceLabel)"))
        #expect(!source.contains("\"Unlock Pro"))
    }

    @Test("Shared license surfaces use neutral customer-visible copy")
    func sharedLicenseSurfacesUseNeutralVisibleCopy() throws {
        let sourcePaths = [
            "Sources/SaneUI/License/LicenseEntryView.swift",
            "Sources/SaneUI/License/LicenseService.swift",
            "Sources/SaneUI/License/LicenseSettingsView.swift",
            "Sources/SaneUI/License/ProUpsellView.swift",
            "Sources/SaneUI/License/ProUpsellWindow.swift",
            "Sources/SaneUI/License/WelcomeGateView.swift",
            "Sources/SaneUICatalog/SaneUICatalogApp.swift"
        ]
        let root = saneUIPackageRootURL()
        let source = try sourcePaths.map { path in
            try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
        }.joined(separator: "\n")

        let requiredVisibleCopy = [
            "License Activated!",
            "Buy Full Access",
            "Not Licensed",
            "Licensed",
            "Buy Once —",
            "All features unlocked",
            "Your Trial Ended",
            "Access is managed by Setapp."
        ]
        for copy in requiredVisibleCopy {
            #expect(source.contains(copy), "Missing neutral visible copy: \\(copy)")
        }

        let retiredVisibleCopy = [
            "\"Unlock Pro",
            "\"Pro Activated",
            "\"Pro Trial\"",
            "\"Keep Pro",
            "\"Your Pro Trial Ended\"",
            "\"Buy Pro\"",
            "\"Deactivate Pro\"",
            "\"Basic\"",
            "\"Pro\""
        ]
        for copy in retiredVisibleCopy {
            #expect(!source.contains(copy), "Retired tier copy remains visible: \\(copy)")
        }
    }

    @Test("Shared upsell does not stack a nested license sheet")
    func sharedUpsellAvoidsNestedLicenseSheet() throws {
        let source = try String(
            contentsOf: saneUIPackageRootURL()
                .appendingPathComponent("Sources/SaneUI/License/ProUpsellView.swift"),
            encoding: .utf8
        )

        #expect(!source.contains(".sheet(isPresented: $showingLicenseEntry)"))
        #expect(source.contains("case .licenseEntry"))
        #expect(source.contains("LicenseEntryView("))
    }

    @Test("License gate uses entry label for direct key flow")
    func licenseGateUsesEntryLabelForDirectKeyFlow() throws {
        let source = try String(
            contentsOf: saneUIPackageRootURL()
                .appendingPathComponent("Sources/SaneUI/License/LicenseGateView.swift"),
            encoding: .utf8
        )

        #expect(source.contains("Text(licenseService.alternateEntryLabel)"))
        #expect(!source.contains("Text(licenseService.alternateUnlockLabel)"))
        #expect(source.contains(".saneWindowContentSize(LicenseGateLayoutPolicy.frameSize)"))
    }

    @Test("License gate uses neutral expired-trial copy and direct action order")
    func licenseGateUsesNeutralExpiredTrialCopyAndDirectActionOrder() throws {
        let source = try String(
            contentsOf: saneUIPackageRootURL()
                .appendingPathComponent("Sources/SaneUI/License/LicenseGateView.swift"),
            encoding: .utf8
        )

        #expect(source.contains("directSupport?.freeAppTitle ?? \"Your 14-day trial has ended\""))
        #expect(source.contains("Buy \\(licenseService.appName) once to keep using it."))
        #expect(source.contains("directSupport?.freeAppDetail"))
        #expect(!source.contains("Donate"))
        #expect(source.contains("allowsContinueWithoutPurchase: Bool = false"))
        #expect(source.contains("if allowsContinueWithoutPurchase"))
        #expect(source.contains("return \"Buy \\(licenseService.appName) — \\(licenseService.displayPriceLabel)\""))
        #expect(source.contains("if let title = directSupport?.buttonTitle"))
        #expect(source.contains("Text(\"Enter License\")"))
        #expect(source.contains("Text(\"Quit\")"))

        let buyAction = try #require(source.range(of: "Text(primaryPurchaseLabel)"))
        let enterLicenseAction = try #require(source.range(of: "Text(\"Enter License\")"))
        let quitAction = try #require(source.range(of: "Text(\"Quit\")"))
        #expect(buyAction.lowerBound < enterLicenseAction.lowerBound)
        #expect(enterLicenseAction.lowerBound < quitAction.lowerBound)

        #expect(!source.contains("Mr. Sane here."))
        #expect(!source.contains("100,000+ downloads"))
        #expect(!source.contains("0.5%"))
        #expect(!source.contains("The worker is worthy of his wages."))
        #expect(!source.contains("1 Timothy 5:18"))
        #expect(!source.contains("Sincerely,"))
        #expect(!source.contains("directSupportLabel"))
        #expect(!source.contains("directSupportURL"))
        #expect(!source.contains("\"Buy Pro\""))
        #expect(!source.contains("\"Unlock Pro"))
        #expect(source.contains("ExpiredTrialSinceUpdateList(updates: sinceTrialUpdates)"))
        #expect(source.contains("sinceTrialUpdates: [String] = []"))
    }

    @Test("Expired trial since-update list is white 13pt and app-supplied")
    func expiredTrialSinceUpdateListUsesWhiteBodyTypeAndAppBullets() throws {
        let source = try String(
            contentsOf: saneUIPackageRootURL()
                .appendingPathComponent("Sources/SaneUI/License/ExpiredTrialSinceUpdateList.swift"),
            encoding: .utf8
        )
        #expect(source.contains("Text(\"Since your trial\")"))
        #expect(source.contains("SaneTypography.bodySize"))
        #expect(source.contains(".foregroundStyle(.white)"))
        #expect(source.contains("public let updates: [String]"))
        #expect(!source.contains(".secondary"))
        #expect(!source.contains("Not now"))
    }

    @Test("Sticky support button reads installed copy and ships no support literals")
    func stickySupportButtonReadsInstalledCopy() throws {
        let source = try String(
            contentsOf: saneUIPackageRootURL()
                .appendingPathComponent("Sources/SaneUI/Components/SaneStickyDonateButton.swift"),
            encoding: .utf8
        )

        #expect(source.contains("SaneDirectSupportCopy.current"))
        #expect(source.contains("SanePlatform.open(url)"))
        #expect(source.contains("accessibilityIdentifier(\"sticky-support\")"))
        #expect(source.contains("Text(title)"))
        #expect(!source.contains("github.com/sponsors"))
        #expect(!source.contains("Text(\"Donate\")"))

        let library = saneUIPackageRootURL().appendingPathComponent("Sources/SaneUI", isDirectory: true)
        let banned = try Regex(#"\bDonate\b|Donate to|Sponsor on GitHub|GitHub Sponsors|github\.com/sponsors"#)
            .ignoresCase()
        guard let walker = FileManager.default.enumerator(at: library, includingPropertiesForKeys: nil) else {
            Issue.record("Could not read Sources/SaneUI")
            return
        }
        for case let url as URL in walker where url.pathExtension == "swift" {
            let text = try String(contentsOf: url, encoding: .utf8)
            #expect(text.firstMatch(of: banned) == nil, "Banned support literal in \(url.lastPathComponent)")
        }
    }

    @Test("License gate sends no usage events and still quits on Quit")
    func licenseGateSendsNoUsageEvents() throws {
        let source = try String(
            contentsOf: saneUIPackageRootURL()
                .appendingPathComponent("Sources/SaneUI/License/LicenseGateView.swift"),
            encoding: .utf8
        )

        #expect(!source.contains("EventTracker"))
        #expect(source.contains("NSApplication.shared.terminate(nil)"))
    }

    @Test("Welcome gate uses entry label for direct key flow")
    func welcomeGateUsesEntryLabelForDirectKeyFlow() throws {
        let source = try String(
            contentsOf: saneUIPackageRootURL()
                .appendingPathComponent("Sources/SaneUI/License/WelcomeGateView.swift"),
            encoding: .utf8
        )

        #expect(source.contains("Button(licenseService.alternateEntryLabel)"))
        #expect(!source.contains("Button(licenseService.alternateUnlockLabel)"))
    }

    @Test("Welcome gate cross-sell stays direct and excludes weak-fit apps")
    func welcomeGateCrossSellStaysDirectAndFocused() throws {
        let source = try String(
            contentsOf: saneUIPackageRootURL()
                .appendingPathComponent("Sources/SaneUI/License/WelcomeGateView.swift"),
            encoding: .utf8
        )

        #expect(source.contains("!licenseService.usesAppStorePurchase && !licenseService.usesSetappPurchase"))
        #expect(source.contains("case \"saneclick\""))
        #expect(source.contains("case \"saneclip\""))
        #expect(source.contains("case \"sanehosts\""))
        #expect(source.contains("Text(\"More helpful SaneApps\")"))
        #expect(source.contains("runSingleOutboundAction"))
        #expect(!source.contains("companion(\"SaneSales\""))
        #expect(!source.contains("companion(\"SaneVideo\""))
        #expect(!source.contains("Text(\"Works well with\")"))
        #expect(!source.contains("Text(\"Also useful\")"))
    }

    @Test("Welcome gate keeps Setapp purchase card channel-correct")
    func welcomeGateKeepsSetappPurchaseCardChannelCorrect() throws {
        let source = try String(
            contentsOf: saneUIPackageRootURL()
                .appendingPathComponent("Sources/SaneUI/License/WelcomeGateView.swift"),
            encoding: .utf8
        )

        #expect(source.contains("if licenseService.usesSetappPurchase"))
        #expect(source.contains("Text(\"Included with Setapp\")"))
        #expect(source.contains("Text(\"Access is managed by Setapp.\")"))
        #expect(!source.contains("EventTracker"))
        #expect(source.contains("currentPage = max(0, currentPage - 1)"))
        #expect(source.contains("currentPage = min(totalPages - 1, currentPage + 1)"))
    }

    @Test("License entry supports shared close and back behavior")
    func licenseEntrySupportsSharedCloseAndBackBehavior() throws {
        let source = try String(
            contentsOf: saneUIPackageRootURL()
                .appendingPathComponent("Sources/SaneUI/License/LicenseEntryView.swift"),
            encoding: .utf8
        )

        #expect(source.contains("private let onClose: (() -> Void)?"))
        #expect(source.contains("private let onBack: (() -> Void)?"))
        #expect(source.contains(".saneOnExitCommand { closeView() }"))
        #expect(source.contains("Button(onBack == nil ? \"Cancel\" : \"Back\")"))
    }

    @Test("License entry gives clipboard and focus fallback for direct key entry")
    func licenseEntryGivesClipboardAndFocusFallbackForDirectKeyEntry() throws {
        let source = try String(
            contentsOf: saneUIPackageRootURL()
                .appendingPathComponent("Sources/SaneUI/License/LicenseEntryView.swift"),
            encoding: .utf8
        )

        #expect(source.contains("@FocusState private var licenseFieldFocused"))
        #expect(source.contains("SaneLicenseKeyTextField("))
        #expect(source.contains("SaneLicensePasteButton(onPaste: pasteLicenseKeyFromClipboard)"))
        #expect(source.contains("func makeNSView(context: Context) -> NSButton"))
        #expect(source.contains("button.action = #selector(Coordinator.pressPasteButton(_:))"))
        #expect(source.contains("keyboardPasteShortcut"))
        #expect(source.contains(".keyboardShortcut(\"v\", modifiers: .command)"))
        #expect(source.contains(".accessibilityElement(children: .ignore)"))
        #expect(source.contains("PasteAwareTextField"))
        #expect(source.contains("PasteAwareTextFieldCell"))
        #expect(source.contains("PasteAwareFieldEditor"))
        #expect(source.contains("override func fieldEditor(for controlView: NSView)"))
        #expect(source.contains("override func keyDown(with event: NSEvent)"))
        #expect(source.contains("override func performKeyEquivalent(with event: NSEvent)"))
        #expect(source.contains("flags.contains(.command)"))
        #expect(source.contains("flags.intersection([.option, .control]).isEmpty"))
        #expect(source.contains("SaneLicenseEditMenu.ensureInstalled()"))
        #expect(source.contains("NSApp.mainMenu = NSMenu()"))
        #expect(source.contains("SaneLicenseEditCommandTarget.shared.registerPasteHandler"))
        #expect(source.contains("#selector(SaneLicenseEditCommandTarget.paste(_:))"))
        #expect(source.contains("SaneLicenseEditMenu.updatePasteTarget()"))
        #expect(source.contains("focusLicenseField()"))
        #expect(source.contains("pasteLicenseKeyFromClipboard()"))
        #expect(source.contains("NSPasteboard.general.string(forType: .string)"))
        #expect(source.contains("UIPasteboard.general.string"))
        #expect(source.contains("accessibilityIdentifier(\"saneui-license-paste\")"))
        #expect(source.contains("accessibilityLabel(\"Paste License Key\")"))
        #expect(source.contains(".saneOnKeyDown { handleKeyCommand($0) }"))
        #expect(source.contains("event.keyCode == 9"))
        #expect(source.contains("NSApp.setActivationPolicy(.regular)"))
        #expect(source.contains("NSApp.activate(ignoringOtherApps: true)"))
        #expect(source.contains("NSApp.setActivationPolicy(previousActivationPolicy)"))
        #expect(source.contains("NSEvent.addLocalMonitorForEvents(matching: .keyDown)"))
        #expect(source.contains("NSEvent.addGlobalMonitorForEvents(matching: .keyDown)"))
        #expect(source.contains("removePasteMonitors()"))
    }

    @Test("Shared upsell handles keyboard dismissal directly")
    func sharedUpsellHandlesKeyboardDismissalDirectly() throws {
        let source = try String(
            contentsOf: saneUIPackageRootURL()
                .appendingPathComponent("Sources/SaneUI/License/ProUpsellView.swift"),
            encoding: .utf8
        )

        #expect(source.contains("private func handleKeyCommand(_ event: NSEvent) -> Bool"))
        #expect(source.contains(".saneOnKeyDown { handleKeyCommand($0) }"))
        #expect(source.contains("if event.keyCode == 53"))
        #expect(source.contains("let isCommandW = flags == [.command]"))
    }
}

#if canImport(AppKit)
    struct SaneSettingsIconSemanticTests {
        @Test("Shared settings semantics keep stable colors")
        func sharedSettingsSemanticsKeepStableColors() {
            #expect(hex(SaneSettingsIconSemantic.general.color) == "AEB8C7")
            #expect(hex(SaneSettingsIconSemantic.rules.color) == "FFB042")
            #expect(hex(SaneSettingsIconSemantic.appearance.color) == "C793FA")
            #expect(hex(SaneSettingsIconSemantic.shortcuts.color) == "61B8FF")
            #expect(hex(SaneSettingsIconSemantic.content.color) == "61D98F")
            #expect(hex(SaneSettingsIconSemantic.sync.color) == "52E0F0")
            #expect(hex(SaneSettingsIconSemantic.storage.color) == "F58A3D")
            #expect(hex(SaneSettingsIconSemantic.license.color) == "FFD62E")
            #expect(hex(SaneSettingsIconSemantic.about.color) == "CAD9EB")
        }

        @Test("Core settings tabs stay visually distinct")
        func coreSettingsTabsStayVisuallyDistinct() {
            let coreHexes = [
                hex(SaneSettingsIconSemantic.general.color),
                hex(SaneSettingsIconSemantic.shortcuts.color),
                hex(SaneSettingsIconSemantic.license.color),
                hex(SaneSettingsIconSemantic.about.color)
            ]

            #expect(Set(coreHexes).count == coreHexes.count)
        }

        private func hex(_ color: Color) -> String {
            let resolved = NSColor(color).usingColorSpace(.deviceRGB) ?? NSColor(color)
            var red: CGFloat = 0
            var green: CGFloat = 0
            var blue: CGFloat = 0
            var alpha: CGFloat = 0
            resolved.getRed(&red, green: &green, blue: &blue, alpha: &alpha)

            return String(
                format: "%02X%02X%02X",
                Int(round(red * 255)),
                Int(round(green * 255)),
                Int(round(blue * 255))
            )
        }
    }
#endif

struct SaneInstallLocationTests {
    @Test("Treats /Applications as installed")
    func systemApplicationsPathIsInstalled() {
        #expect(SaneInstallLocation.isInApplicationsDirectory("/Applications/SaneBar.app", homeDirectory: "/Users/tester"))
    }

    @Test("Treats ~/Applications as installed")
    func userApplicationsPathIsInstalled() {
        #expect(SaneInstallLocation.isInApplicationsDirectory("/Users/tester/Applications/SaneBar.app", homeDirectory: "/Users/tester"))
    }

    @Test("Treats Downloads as not installed")
    func downloadsPathIsNotInstalled() {
        #expect(!SaneInstallLocation.isInApplicationsDirectory("/Users/tester/Downloads/SaneBar.app", homeDirectory: "/Users/tester"))
    }

    @Test("Move-to-Applications skip policy is explicit")
    func applicationMoverSkipPolicy() {
        #expect(SaneApplicationMover.shouldSkipMove(environment: ["SANEAPPS_SKIP_MOVE_TO_APPLICATIONS": "1"], arguments: []))
        #expect(SaneApplicationMover.shouldSkipMove(environment: [:], arguments: ["SaneBar", "--sane-skip-app-move"]))
        #expect(!SaneApplicationMover.shouldSkipMove(environment: [:], arguments: ["SaneBar"]))
    }

    @Test("Move-to-Applications candidates include system and user Applications folders")
    func applicationMoverDestinationCandidates() {
        let candidates = SaneApplicationMover.destinationCandidates(
            appBundleName: "SaneBar.app",
            homeDirectory: "/Users/tester"
        )

        #expect(candidates.map(\.url.path) == [
            "/Applications/SaneBar.app",
            "/Users/tester/Applications/SaneBar.app"
        ])
    }

    @Test("Move-to-Applications copies to user Applications when system Applications is unavailable")
    func applicationMoverFallsBackToUserApplications() throws {
        let fileManager = FileManager.default
        let rootURL = fileManager.temporaryDirectory
            .appendingPathComponent("SaneApplicationMoverTests-\(UUID().uuidString)", isDirectory: true)
        let sourceURL = rootURL.appendingPathComponent("Downloads/SaneBar.app", isDirectory: true)
        let sourceContentsURL = sourceURL.appendingPathComponent("Contents", isDirectory: true)
        let homeURL = rootURL.appendingPathComponent("Home", isDirectory: true)
        let missingSystemApplications = rootURL.appendingPathComponent("MissingSystemApplications", isDirectory: true)
        defer { try? fileManager.removeItem(at: rootURL) }

        try fileManager.createDirectory(at: sourceContentsURL, withIntermediateDirectories: true)
        try "bundle".write(to: sourceContentsURL.appendingPathComponent("Info.plist"), atomically: true, encoding: .utf8)

        let destinationURL = SaneApplicationMover.copyAppBundleToInstalledLocation(
            sourceURL: sourceURL,
            appBundleName: "SaneBar.app",
            homeDirectory: homeURL.path,
            systemApplicationsDirectory: missingSystemApplications.path
        )

        #expect(destinationURL?.path == homeURL.appendingPathComponent("Applications/SaneBar.app", isDirectory: true).path)
        #expect(fileManager.fileExists(atPath: sourceURL.path))
        #expect(fileManager.fileExists(atPath: homeURL.appendingPathComponent("Applications/SaneBar.app/Contents/Info.plist").path))
    }

    @Test("Move-to-Applications preserves existing install when replacement copy fails")
    func applicationMoverPreservesExistingInstallWhenCopyFails() throws {
        let fileManager = FileManager.default
        let rootURL = fileManager.temporaryDirectory
            .appendingPathComponent("SaneApplicationMoverTests-\(UUID().uuidString)", isDirectory: true)
        let missingSourceURL = rootURL.appendingPathComponent("Downloads/MissingSaneBar.app", isDirectory: true)
        let homeURL = rootURL.appendingPathComponent("Home", isDirectory: true)
        let systemApplicationsURL = rootURL.appendingPathComponent("Applications", isDirectory: true)
        let existingInfoURL = systemApplicationsURL
            .appendingPathComponent("SaneBar.app/Contents/Info.plist", isDirectory: false)
        defer { try? fileManager.removeItem(at: rootURL) }

        try fileManager.createDirectory(at: existingInfoURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try "existing".write(to: existingInfoURL, atomically: true, encoding: .utf8)

        let destinationURL = SaneApplicationMover.copyAppBundleToInstalledLocation(
            sourceURL: missingSourceURL,
            appBundleName: "SaneBar.app",
            homeDirectory: homeURL.path,
            systemApplicationsDirectory: systemApplicationsURL.path
        )

        #expect(destinationURL == nil)
        #expect(try (String(contentsOf: existingInfoURL, encoding: .utf8)) == "existing")
    }

    @Test("Move-to-Applications swaps existing install only after replacement copy succeeds")
    func applicationMoverSwapsExistingInstallAfterCopySucceeds() throws {
        let fileManager = FileManager.default
        let rootURL = fileManager.temporaryDirectory
            .appendingPathComponent("SaneApplicationMoverTests-\(UUID().uuidString)", isDirectory: true)
        let sourceInfoURL = rootURL
            .appendingPathComponent("Downloads/SaneBar.app/Contents/Info.plist", isDirectory: false)
        let homeURL = rootURL.appendingPathComponent("Home", isDirectory: true)
        let systemApplicationsURL = rootURL.appendingPathComponent("Applications", isDirectory: true)
        let existingInfoURL = systemApplicationsURL
            .appendingPathComponent("SaneBar.app/Contents/Info.plist", isDirectory: false)
        defer { try? fileManager.removeItem(at: rootURL) }

        try fileManager.createDirectory(at: sourceInfoURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try fileManager.createDirectory(at: existingInfoURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try "new".write(to: sourceInfoURL, atomically: true, encoding: .utf8)
        try "existing".write(to: existingInfoURL, atomically: true, encoding: .utf8)

        let destinationURL = SaneApplicationMover.copyAppBundleToInstalledLocation(
            sourceURL: sourceInfoURL.deletingLastPathComponent().deletingLastPathComponent(),
            appBundleName: "SaneBar.app",
            homeDirectory: homeURL.path,
            systemApplicationsDirectory: systemApplicationsURL.path
        )

        #expect(destinationURL?.path == systemApplicationsURL.appendingPathComponent("SaneBar.app", isDirectory: true).path)
        #expect(try (String(contentsOf: existingInfoURL, encoding: .utf8)) == "new")
    }
}

// SaneSparkleRow + SaneSparkleCheckFrequency moved OUT of the shared SaneUI
// library (2026-07-01): Setapp's archive scanner rightly forbids Sparkle
// settings-UI symbols in Setapp binaries, and a shared-library type reaches
// every consumer's binary regardless of app-side #if gating. The component
// now lives in Sources/SaneUICatalog (demo) and as channel-gated app-local
// copies in direct-channel apps (SaneClip UI/Settings/SaneSparkleRow.swift;
// SaneBar will need the same copy when it next bumps its SaneUI pin).
// Behavioral enum tests moved with the code (SaneClip Tests).

@Test("Shared SaneUI library does not publish Sparkle settings UI symbols")
func sharedLibraryDoesNotPublishSparkleSettingsSymbols() throws {
    let sourceRoot = saneUIPackageRootURL().appendingPathComponent("Sources/SaneUI")
    let resourceKeys: Set<URLResourceKey> = [.isRegularFileKey]
    guard let enumerator = FileManager.default.enumerator(
        at: sourceRoot,
        includingPropertiesForKeys: Array(resourceKeys)
    ) else {
        Issue.record("Unable to enumerate \(sourceRoot.path)")
        return
    }

    var matches: [String] = []
    for case let url as URL in enumerator where url.pathExtension == "swift" {
        let values = try url.resourceValues(forKeys: resourceKeys)
        guard values.isRegularFile == true else { continue }

        let source = try String(contentsOf: url, encoding: .utf8)
        if source.contains("SaneSparkleRow") || source.contains("SaneSparkleCheckFrequency") {
            matches.append(url.path.replacingOccurrences(of: sourceRoot.path + "/", with: ""))
        }
    }

    #expect(matches.isEmpty, "Sparkle settings UI must stay app-local, not in SaneUI: \(matches.joined(separator: ", "))")
}

struct SaneUpdateEligibilityTests {
    @Test("Release bundle in Applications is update eligible")
    func releaseBundleInApplicationsIsEligible() {
        #expect(SaneUpdateEligibility.resolve(
            bundleIdentifier: "com.sanebar.app",
            releaseBundleIdentifier: "com.sanebar.app",
            bundlePath: "/Applications/SaneBar.app",
            homeDirectory: "/Users/tester"
        ) == .eligible)
    }

    @Test("Release bundle in user Applications is update eligible")
    func releaseBundleInUserApplicationsIsEligible() {
        #expect(SaneUpdateEligibility.resolve(
            bundleIdentifier: "com.sanebar.app",
            releaseBundleIdentifier: "com.sanebar.app",
            bundlePath: "/Users/tester/Applications/SaneBar.app",
            homeDirectory: "/Users/tester"
        ) == .eligible)
    }

    @Test("Release bundle outside Applications is not update eligible")
    func releaseBundleOutsideApplicationsIsNotEligible() {
        let eligibility = SaneUpdateEligibility.resolve(
            bundleIdentifier: "com.sanebar.app",
            releaseBundleIdentifier: "com.sanebar.app",
            bundlePath: "/Users/tester/Downloads/SaneBar.app",
            homeDirectory: "/Users/tester"
        )

        #expect(eligibility == .notInstalledInApplications)
        #expect(!eligibility.canUseInAppUpdates)
        #expect(eligibility.userFacingStatus == "Updates are available after the app is opened from your Applications folder.")
    }

    @Test("Dev bundle is not update eligible")
    func devBundleIsNotEligible() {
        #expect(SaneUpdateEligibility.resolve(
            bundleIdentifier: "com.sanebar.dev",
            releaseBundleIdentifier: "com.sanebar.app",
            bundlePath: "/Applications/SaneBar.app",
            homeDirectory: "/Users/tester"
        ) == .nonReleaseBundle)
    }
}

struct SaneBackgroundAppDefaultsTests {
    @Test("Background apps default to hidden Dock icon and consented login prompt")
    func defaultPolicyValues() {
        #expect(!SaneBackgroundAppDefaults.showDockIcon)
        #expect(SaneBackgroundAppDefaults.launchAtLogin)
    }

    @Test("Login item policy only allows installed non-DerivedData apps")
    func eligibleInstallPolicy() {
        #expect(SaneLoginItemPolicy.isEligibleInstall(bundlePath: "/Applications/SaneBar.app", homeDirectory: "/Users/tester"))
        #expect(SaneLoginItemPolicy.isEligibleInstall(bundlePath: "/Users/tester/Applications/SaneBar.app", homeDirectory: "/Users/tester"))
        #expect(!SaneLoginItemPolicy.isEligibleInstall(bundlePath: "/Users/tester/Downloads/SaneBar.app", homeDirectory: "/Users/tester"))
        #expect(!SaneLoginItemPolicy.isEligibleInstall(bundlePath: "/Users/tester/Library/Developer/Xcode/DerivedData/SaneBar.app", homeDirectory: "/Users/tester"))
    }

    @Test("Login item toggle treats requires approval as enabled")
    func toggleValueTreatsApprovalAsEnabled() {
        #expect(SaneLoginItemPolicy.toggleValue(statusProvider: { .enabled }))
        #expect(SaneLoginItemPolicy.toggleValue(statusProvider: { .requiresApproval }))
        #expect(!SaneLoginItemPolicy.toggleValue(statusProvider: { .notRegistered }))
    }

    @Test("Default login prompt is offered only from an eligible unregistered install")
    func defaultLoginPromptOfferPolicy() throws {
        let defaults = try #require(UserDefaults(suiteName: #function))
        defaults.removePersistentDomain(forName: #function)
        defer { defaults.removePersistentDomain(forName: #function) }

        #expect(SaneLoginItemPolicy.shouldOfferDefaultPrompt(
            markerKey: "prompted",
            bundlePath: "/Applications/SaneBar.app",
            homeDirectory: "/Users/tester",
            userDefaults: defaults,
            statusProvider: { .notRegistered }
        ))
        #expect(!SaneLoginItemPolicy.shouldOfferDefaultPrompt(
            markerKey: "prompted",
            bundlePath: "/Users/tester/Downloads/SaneBar.app",
            homeDirectory: "/Users/tester",
            userDefaults: defaults,
            statusProvider: { .notRegistered }
        ))
        #expect(!SaneLoginItemPolicy.shouldOfferDefaultPrompt(
            markerKey: "prompted",
            bundlePath: "/Applications/SaneBar.app",
            homeDirectory: "/Users/tester",
            userDefaults: defaults,
            statusProvider: { .enabled }
        ))

        defaults.set(true, forKey: "prompted")
        #expect(!SaneLoginItemPolicy.shouldOfferDefaultPrompt(
            markerKey: "prompted",
            bundlePath: "/Applications/SaneBar.app",
            homeDirectory: "/Users/tester",
            userDefaults: defaults,
            statusProvider: { .notRegistered }
        ))
    }

    @Test("Accepted default login prompt registers the app")
    @MainActor
    func acceptedDefaultLoginPromptRegistersTheApp() throws {
        let defaults = try #require(UserDefaults(suiteName: #function))
        defaults.removePersistentDomain(forName: #function)
        defer { defaults.removePersistentDomain(forName: #function) }

        var promptCount = 0
        var registerCount = 0
        let result = SaneLoginItemPolicy.offerDefaultLaunchAtLoginIfNeeded(
            appName: "SaneBar",
            markerKey: "prompted",
            bundlePath: "/Applications/SaneBar.app",
            homeDirectory: "/Users/tester",
            userDefaults: defaults,
            statusProvider: { .notRegistered },
            prompt: { appName in
                promptCount += 1
                return appName == "SaneBar"
            },
            register: { registerCount += 1 },
            failurePresenter: { _ in }
        )

        #expect(result == .enabled)
        #expect(promptCount == 1)
        #expect(registerCount == 1)
        #expect(defaults.bool(forKey: "prompted"))
    }

    @Test("Declined default login prompt does not register")
    @MainActor
    func declinedDefaultLoginPromptDoesNotRegister() throws {
        let defaults = try #require(UserDefaults(suiteName: #function))
        defaults.removePersistentDomain(forName: #function)
        defer { defaults.removePersistentDomain(forName: #function) }

        var registerCount = 0
        let result = SaneLoginItemPolicy.offerDefaultLaunchAtLoginIfNeeded(
            appName: "SaneBar",
            markerKey: "prompted",
            bundlePath: "/Applications/SaneBar.app",
            homeDirectory: "/Users/tester",
            userDefaults: defaults,
            statusProvider: { .notRegistered },
            prompt: { _ in false },
            register: { registerCount += 1 },
            failurePresenter: { _ in }
        )

        #expect(result == .declined)
        #expect(registerCount == 0)
        #expect(defaults.bool(forKey: "prompted"))
    }

    @Test("Login item toggle explains ineligible install locations")
    func loginItemToggleExplainsIneligibleInstallLocations() throws {
        let source = try String(
            contentsOf: URL(fileURLWithPath: #filePath)
                .deletingLastPathComponent()
                .deletingLastPathComponent()
                .deletingLastPathComponent()
                .appendingPathComponent("Sources/SaneUI/Components/SaneLoginItemToggle.swift"),
            encoding: .utf8
        )

        #expect(source.contains("Start at login is available after the app is opened from your Applications folder."))
        #expect(source.contains("SaneInlineHelp(statusMessage)"))
    }

    @Test("Explicit login item choice is recorded")
    func explicitLoginItemChoiceIsRecorded() throws {
        let defaults = try #require(UserDefaults(suiteName: #function))
        defaults.removePersistentDomain(forName: #function)
        defer { defaults.removePersistentDomain(forName: #function) }

        var unregisterCount = 0
        var registerCount = 0

        let didApplyChoice = try SaneLoginItemPolicy.setEnabled(
            false,
            markerKey: "hasAnsweredLaunchAtLoginDefaultPrompt",
            bundlePath: "/Applications/SaneBar.app",
            homeDirectory: "/Users/tester",
            userDefaults: defaults,
            register: { registerCount += 1 },
            unregister: { unregisterCount += 1 }
        )

        #expect(didApplyChoice)
        #expect(defaults.bool(forKey: "hasAnsweredLaunchAtLoginDefaultPrompt"))
        #expect(unregisterCount == 1)
        #expect(registerCount == 0)
    }
}

struct LicenseValidationErrorTests {
    @Test("Cloudflare challenge is treated as server failure")
    @MainActor
    func cloudflareChallengeMapsToServerError() {
        let message = LicenseService.validationFailureMessage(
            statusCode: 403,
            mimeType: "text/html; charset=UTF-8",
            body: "<!DOCTYPE html><title>Just a moment...</title>",
            json: nil
        )
        #expect(message == "Could not reach purchase server. Check your connection and try again.")
    }

    @Test("JSON API errors still surface as invalid key")
    @MainActor
    func jsonErrorPreserved() {
        let message = LicenseService.validationFailureMessage(
            statusCode: 404,
            mimeType: "application/json",
            body: "{\"error\":\"Invalid license key.\"}",
            json: ["error": "Invalid license key."]
        )
        #expect(message == "Invalid license key.")
    }

    @Test("The app asks the SaneApps licence server, on its permanent address")
    @MainActor
    func validationURLIsTheSaneAppsLicenceServer() {
        #expect(LicenseService.licenseValidationURL().absoluteString == "https://license.saneapps.com/v1/licenses/validate")
    }

    @Test("A clear yes from the licence server unlocks, with the product it names")
    @MainActor
    func validAnswerIsRead() {
        let body = Data(#"{"valid":true,"error":null,"meta":{"product_name":"SaneClip","variant_name":"Default","customer_email":"buyer@example.test"}}"#.utf8)
        let answer = LicenseService.interpretValidationResponse(statusCode: 200, mimeType: "application/json", data: body)
        #expect(answer == .valid(email: "buyer@example.test", productName: "SaneClip", variantName: "Default"))
    }

    @Test(
        "Only the server's own 'not valid' refuses a key",
        arguments: [
            (200, #"{"valid":false,"error":"This license key has been disabled."}"#, "This license key has been disabled."),
            (404, #"{"valid":false,"error":"license_key not found."}"#, "license_key not found."),
            (400, #"{"valid":false}"#, "Invalid code.")
        ]
    )
    @MainActor
    func definiteNoIsInvalid(status: Int, body: String, message: String) {
        let answer = LicenseService.interpretValidationResponse(statusCode: status, mimeType: "application/json", data: Data(body.utf8))
        #expect(answer == .invalid(message: message))
    }

    @Test(
        "A server problem is never read as an invalid key, so a paying customer stays unlocked",
        arguments: [
            (500, #"{"valid":false,"error":"Licence server error."}"#, "application/json"),
            (503, #"{"valid":false,"error":"The licence server could not confirm this key."}"#, "application/json"),
            (429, #"{"valid":false,"error":"Too many requests. Try again shortly."}"#, "application/json"),
            (408, #"{"valid":false,"error":"Request timed out."}"#, "application/json"),
            (404, "<html><body>Not Found</body></html>", "text/html"),
            (410, "Gone", "text/plain"),
            (403, "<!DOCTYPE html><title>Just a moment...</title>", "text/html; charset=UTF-8"),
            (200, "", "application/json"),
            (200, #"{"error":"unexpected shape"}"#, "application/json"),
            (404, #"{"errors":[{"status":"404","title":"Not Found"}]}"#, "application/vnd.api+json"),
            (201, #"{"valid":true}"#, "application/json")
        ]
    )
    @MainActor
    func serverTroubleIsNotARefusal(status: Int, body: String, mime: String) {
        let answer = LicenseService.interpretValidationResponse(statusCode: status, mimeType: mime, data: Data(body.utf8))
        #expect(answer == .serverUnavailable)
    }

    @Test("License metadata must match the app product")
    @MainActor
    func licenseMetadataMustMatchAppProduct() {
        #expect(LicenseService.licenseProductMatchesApp(appName: "SaneVideo", productName: "SaneVideo", variantName: "Pro"))
        #expect(!LicenseService.licenseProductMatchesApp(appName: "SaneVideo", productName: "SaneBar", variantName: "Pro"))
        #expect(!LicenseService.licenseProductMatchesApp(appName: "SaneVideo", productName: nil, variantName: nil))
    }

    @Test("License input extracts forwarded receipt keys")
    @MainActor
    func licenseInputExtractsForwardedReceiptKeys() {
        let key = "AAAAAAAA-BBBB-4CCC-8DDD-EEEEEEEEEEEE"
        #expect(LicenseService.normalizedLicenseKeyInput("License key:\n\(key)\u{200B}") == key)
        #expect(LicenseService.normalizedLicenseKeyInput("aaaaaaaa–bbbb–4ccc–8ddd–eeeeeeeeeeee") == key)
        #expect(LicenseService.normalizedLicenseKeyInput("  \(key.prefix(8)) \n-\tBBBB-4CCC-8DDD-EEEEEEEEEEEE  ") == key)
    }
}

struct DiagnosticsReportingTests {
    @Test("Markdown includes environment and settings summary")
    func markdownIncludesEnvironmentAndSettings() {
        let report = SaneDiagnosticReport(
            appName: "SaneBar",
            appVersion: "2.1.28",
            buildNumber: "2128",
            platformDescription: "macOS 26.3.1",
            deviceDescription: "Macmini9,1 (Apple Silicon)",
            recentLogs: [
                .init(timestamp: Date(timeIntervalSince1970: 1), level: "INFO", message: "launch ok")
            ],
            settingsSummary: "showDockIcon: false",
            collectedAt: Date(timeIntervalSince1970: 2)
        )

        let markdown = report.toMarkdown(userDescription: "Menu bar drifted after login")

        #expect(markdown.contains("| OS | macOS 26.3.1 |"))
        #expect(markdown.contains("| Device | Macmini9,1 (Apple Silicon) |"))
        #expect(markdown.contains("showDockIcon: false"))
        #expect(markdown.contains("Submitted via SaneBar's in-app feedback"))
    }

    @Test("Diagnostics markdown redacts sensitive public issue data")
    func markdownRedactsSensitivePublicIssueData() {
        let report = SaneDiagnosticReport(
            appName: "SaneBar",
            appVersion: "2.1.28",
            buildNumber: "2128",
            platformDescription: "macOS 26.3.1",
            deviceDescription: "Macmini9,1 (Apple Silicon)",
            recentLogs: [
                .init(timestamp: Date(timeIntervalSince1970: 1), level: "INFO", message: "opened /Volumes/ClientDrive/Acme Secret/foo.mov for jane@example.com")
            ],
            settingsSummary: "exportPath: /Users/alex/Projects/PrivateClient\napiKey: sk_test_12345678901234567890",
            collectedAt: Date(timeIntervalSince1970: 2)
        )

        let markdown = report.toMarkdown(userDescription: "video at file:///Users/alex/Desktop/private.mov failed")

        #expect(markdown.contains("[REDACTED_PATH]"))
        #expect(markdown.contains("[REDACTED_FILE_URL]"))
        #expect(markdown.contains("[REDACTED_EMAIL]"))
        #expect(markdown.contains("apiKey: [REDACTED]"))
        #expect(!markdown.contains("ClientDrive"))
        #expect(!markdown.contains("jane@example.com"))
        #expect(!markdown.contains("/Users/alex"))
        #expect(!markdown.contains("sk_test_12345678901234567890"))
    }

    @Test("Issue URL uses GitHub bug template and clipboard hint")
    @MainActor
    func issueURLUsesBugTemplate() throws {
        let report = SaneDiagnosticReport(
            appName: "SaneClip",
            appVersion: "2.2.9",
            buildNumber: "2209",
            platformDescription: "iOS 26.0",
            deviceDescription: "iPhone",
            recentLogs: [],
            settingsSummary: "historyCount: 4",
            collectedAt: Date(timeIntervalSince1970: 0)
        )

        let url = try #require(report.gitHubIssueURL(
            title: "Sync broke",
            userDescription: "Clipboard history disappeared",
            githubRepo: "SaneClip"
        ))
        let components = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false))
        let items = Dictionary(uniqueKeysWithValues: (components.queryItems ?? []).map { ($0.name, $0.value ?? "") })

        #expect(items["template"] == "bug_report.md")
        #expect(items["title"] == "Sync broke")
        #expect(items["body"]?.contains("Clipboard history disappeared") == true)
        #expect(items["body"]?.contains("Full diagnostics were copied to your clipboard.") == true)
    }

    @Test("Attachment package includes diagnostics and selected files")
    @MainActor
    func attachmentPackageIncludesDiagnosticsAndFiles() throws {
        let base = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: base) }

        let source = base.appendingPathComponent("screen.png")
        try Data("image-data".utf8).write(to: source)

        let report = SaneDiagnosticReport(
            appName: "SaneBar",
            appVersion: "2.1.48",
            buildNumber: "2148",
            platformDescription: "macOS 26.4",
            deviceDescription: "Mac",
            recentLogs: [],
            settingsSummary: "state: expanded",
            collectedAt: Date(timeIntervalSince1970: 0)
        )

        let package = try SaneFeedbackView.prepareAttachmentPackage(
            report: report,
            userDescription: "Visual glitch",
            attachmentURLs: [source],
            baseDirectory: base
        )

        let diagnostics = try String(contentsOf: package.appendingPathComponent("diagnostics.md"), encoding: .utf8)
        let copiedAttachment = package.appendingPathComponent("screen.png")

        #expect(diagnostics.contains("Visual glitch"))
        #expect(FileManager.default.fileExists(atPath: copiedAttachment.path))
    }
}

struct PurchaseBackendInferenceTests {
    @Test("Bundle without AppStoreProductID stays direct")
    @MainActor
    func directBundleWithoutAppStoreProductID() throws {
        let bundleURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("bundle")
        let contentsURL = bundleURL.appendingPathComponent("Contents", isDirectory: true)
        let infoURL = contentsURL.appendingPathComponent("Info.plist")

        try FileManager.default.createDirectory(at: contentsURL, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: bundleURL) }

        let info: [String: Any] = [
            "CFBundleIdentifier": "com.saneapps.testbundle",
            "SUFeedURL": "https://example.com/appcast.xml"
        ]
        let data = try PropertyListSerialization.data(
            fromPropertyList: info,
            format: .xml,
            options: 0
        )
        try data.write(to: infoURL)

        guard let bundle = Bundle(url: bundleURL) else {
            Issue.record("Expected temporary bundle to load")
            return
        }

        let backend = LicenseService.inferredPurchaseBackend(
            appName: "SaneHosts",
            directCheckoutURL: LicenseService.directCheckoutURL(appSlug: "sanehosts"),
            bundle: bundle
        )

        switch backend {
        case let .direct(checkoutURL):
            #expect(checkoutURL == LicenseService.directCheckoutURL(appSlug: "sanehosts"))
        case .appStore, .setapp:
            Issue.record("Direct bundle unexpectedly inferred App Store purchase backend")
        }
    }

    @Test("Bundle with AppStoreProductID and Sparkle framework stays direct")
    @MainActor
    func directBundleWithSparkleFrameworkStaysDirect() throws {
        let bundleURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("app")
        let contentsURL = bundleURL.appendingPathComponent("Contents", isDirectory: true)
        let frameworksURL = contentsURL.appendingPathComponent("Frameworks", isDirectory: true)
        let sparkleURL = frameworksURL.appendingPathComponent("Sparkle.framework", isDirectory: true)
        let infoURL = contentsURL.appendingPathComponent("Info.plist")

        try FileManager.default.createDirectory(at: sparkleURL, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: bundleURL) }

        let info: [String: Any] = [
            "CFBundleIdentifier": "com.saneapps.directbundle",
            "AppStoreProductID": "com.saneapps.direct.pro"
        ]
        let data = try PropertyListSerialization.data(
            fromPropertyList: info,
            format: .xml,
            options: 0
        )
        try data.write(to: infoURL)

        guard let bundle = Bundle(url: bundleURL) else {
            Issue.record("Expected temporary app bundle to load")
            return
        }

        let backend = LicenseService.inferredPurchaseBackend(
            appName: "SaneSales",
            directCheckoutURL: LicenseService.directCheckoutURL(appSlug: "sanesales"),
            bundle: bundle
        )

        switch backend {
        case let .direct(checkoutURL):
            #expect(checkoutURL == LicenseService.directCheckoutURL(appSlug: "sanesales"))
        case .appStore, .setapp:
            Issue.record("Direct bundle with Sparkle unexpectedly inferred App Store purchase backend")
        }
    }

    @Test("Explicit direct bundle marker overrides AppStoreProductID without Sparkle")
    @MainActor
    func explicitDirectBundleMarkerOverridesAppStoreProductIDWithoutSparkle() throws {
        let bundleURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("app")
        let contentsURL = bundleURL.appendingPathComponent("Contents", isDirectory: true)
        let infoURL = contentsURL.appendingPathComponent("Info.plist")

        try FileManager.default.createDirectory(at: contentsURL, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: bundleURL) }

        let info: [String: Any] = [
            "CFBundleIdentifier": "com.saneapps.directbundle",
            "AppStoreProductID": "com.saneapps.direct.pro",
            "SaneDistributionChannel": "direct"
        ]
        let data = try PropertyListSerialization.data(
            fromPropertyList: info,
            format: .xml,
            options: 0
        )
        try data.write(to: infoURL)

        guard let bundle = Bundle(url: bundleURL) else {
            Issue.record("Expected temporary app bundle to load")
            return
        }

        let backend = LicenseService.inferredPurchaseBackend(
            appName: "SaneSales",
            directCheckoutURL: LicenseService.directCheckoutURL(appSlug: "sanesales"),
            bundle: bundle
        )

        switch backend {
        case let .direct(checkoutURL):
            #expect(checkoutURL == LicenseService.directCheckoutURL(appSlug: "sanesales"))
        case .appStore, .setapp:
            Issue.record("Explicit direct marker should override AppStoreProductID without Sparkle")
        }
    }

    @Test("Bundle with AppStoreProductID and no Sparkle stays App Store")
    @MainActor
    func appStoreBundleWithoutSparkleStaysAppStore() throws {
        let bundleURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("app")
        let contentsURL = bundleURL.appendingPathComponent("Contents", isDirectory: true)
        let infoURL = contentsURL.appendingPathComponent("Info.plist")

        try FileManager.default.createDirectory(at: contentsURL, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: bundleURL) }

        let info: [String: Any] = [
            "CFBundleIdentifier": "com.saneapps.appstorebundle",
            "AppStoreProductID": "com.saneapps.sales.pro"
        ]
        let data = try PropertyListSerialization.data(
            fromPropertyList: info,
            format: .xml,
            options: 0
        )
        try data.write(to: infoURL)

        guard let bundle = Bundle(url: bundleURL) else {
            Issue.record("Expected temporary app bundle to load")
            return
        }

        let backend = LicenseService.inferredPurchaseBackend(
            appName: "SaneSales",
            directCheckoutURL: LicenseService.directCheckoutURL(appSlug: "sanesales"),
            bundle: bundle
        )

        switch backend {
        case let .appStore(productID):
            #expect(productID == "com.saneapps.sales.pro")
        case .direct, .setapp:
            Issue.record("App Store bundle unexpectedly inferred direct purchase backend")
        }
    }
}

struct SaneAboutViewPolicyTests {
    @Test("App Store builds hide support section")
    func appStoreBuildHidesSupportSection() {
        #expect(!SaneAboutViewPolicy.showsSupportSection(usesAppStoreBuild: true))
    }

    @Test("Direct builds keep support section")
    func directBuildKeepsSupportSection() {
        #expect(SaneAboutViewPolicy.showsSupportSection(usesAppStoreBuild: false))
    }

    @Test("Setapp builds hide links that leave Setapp")
    func setappBuildHidesExternalLinks() {
        #expect(!SaneAboutViewPolicy.showsExternalLinks(channel: .setapp))
        #expect(SaneAboutViewPolicy.showsExternalLinks(channel: .direct))
        #expect(SaneAboutViewPolicy.showsExternalLinks(channel: .appStore))
    }

    @Test("Setapp builds hide support section")
    func setappBuildHidesSupportSection() {
        #expect(!SaneAboutViewPolicy.showsSupportSection(channel: .setapp))
    }

    @Test("Version line respects explicit override")
    func versionLineUsesOverride() {
        #expect(SaneAboutViewPolicy.versionLine(override: "Shared Source of Truth") == "Shared Source of Truth")
    }

    @Test("Version line falls back to bundle version")
    func versionLineUsesBundleVersion() throws {
        let bundleURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("bundle")
        let contentsURL = bundleURL.appendingPathComponent("Contents", isDirectory: true)
        let infoURL = contentsURL.appendingPathComponent("Info.plist")

        try FileManager.default.createDirectory(at: contentsURL, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: bundleURL) }

        let info: [String: Any] = [
            "CFBundleIdentifier": "com.saneapps.testbundle",
            "CFBundleShortVersionString": "9.9.9"
        ]
        let data = try PropertyListSerialization.data(
            fromPropertyList: info,
            format: .xml,
            options: 0
        )
        try data.write(to: infoURL)

        let bundle = try #require(Bundle(url: bundleURL))
        #expect(SaneAboutViewPolicy.versionLine(bundle: bundle) == "Version 9.9.9")
    }

    @Test("About trust copy matches shared standard")
    func aboutTrustCopyMatchesStandard() {
        #expect(SaneAboutViewPolicy.primaryTrustPrefix == "Made with")
        #expect(SaneAboutViewPolicy.primaryTrustSuffix == "in the USA")
        #expect(SaneAboutViewPolicy.secondaryTrustLine == "On-Device by Default · No Personal Data")
    }

    @Test("Repository URL stays on sane-apps org")
    func repositoryURLUsesSaneAppsOrg() {
        #expect(SaneAboutViewPolicy.repositoryURL(githubRepo: "SaneUI")?.absoluteString == "https://github.com/sane-apps/SaneUI")
    }

    @Test("Issues URL stays on the shared issues route")
    func issuesURLUsesIssuesRoute() {
        #expect(SaneAboutViewPolicy.issuesURL(githubRepo: "SaneUI")?.absoluteString == "https://github.com/sane-apps/SaneUI/issues")
    }

    @Test("About sends people to live SaneApps apps and a working donate button")
    func aboutIncludesMoreAppsAndLiveDonate() throws {
        #expect(SaneAboutViewPolicy.moreAppsURL.absoluteString == "https://saneapps.com")
        #expect(SaneAboutViewPolicy.showsDonate() == true)

        let source = try String(
            contentsOf: saneUIPackageRootURL()
                .appendingPathComponent("Sources/SaneUI/Components/SaneAboutView.swift"),
            encoding: .utf8
        )
        #expect(source.contains("labels.moreAppsButtonTitle"))
        #expect(source.contains("SaneAboutViewPolicy.moreAppsURL"))
        #expect(source.contains("SaneDirectSupportCopy.current"))
        #expect(source.contains("support.aboutRowTitle"))
        #expect(source.contains("SaneStickyDonateButton()"))
        #expect(source.contains("showsDonate()"))
        #expect(!source.contains("CompactRow(\"Donate\""))
        #expect(source.contains("CompactSection(\"Links\")"))
        #expect(!source.contains("LazyVGrid"))
    }

    @Test("Bug reporter without diagnostics falls back to Issues, not supportAction")
    func bugReporterFallbackUsesIssuesNotSupportAction() throws {
        let source = try String(
            contentsOf: saneUIPackageRootURL()
                .appendingPathComponent("Sources/SaneUI/Components/SaneAboutView.swift"),
            encoding: .utf8
        )
        #expect(source.contains("Never fall back to supportAction"))
        #expect(source.contains("openURL(SaneAboutViewPolicy.issuesURL(githubRepo: githubRepo))"))
        let bugReporterSlice = source.components(separatedBy: "Never fall back to supportAction").last ?? ""
        #expect(!bugReporterSlice.contains("openURL(supportAction?.url ?? SaneAboutViewPolicy.issuesURL(githubRepo: githubRepo))"))
    }

    @Test("About action links preserve their public destination")
    func aboutActionLinkPreservesDestination() throws {
        let destination = try #require(URL(string: "https://sanevideo.com/support"))
        let link = SaneAboutView.ActionLink(title: "Support", url: destination)

        #expect(link.title == "Support")
        #expect(link.url == destination)
    }
}

struct SaneFeedbackCopyTests {
    @Test("Privacy line matches shared standard")
    func privacyLineMatchesSharedStandard() {
        #expect(SaneFeedbackCopy.privacyLine.contains("Nothing is sent automatically"))
        #expect(SaneFeedbackCopy.privacyLine.contains("GitHub issues are public"))
        #expect(SaneFeedbackCopy.privacyLine.contains("hi@saneapps.com"))
    }

    @Test("Feedback copy says media is prepared locally, not auto-uploaded")
    func feedbackCopyExplainsLocalMediaPackage() {
        #expect(SaneFeedbackCopy.subtitle.contains("selected media is prepared in a local folder"))
        #expect(SaneFeedbackCopy.mediaInstruction.contains("drag prepared files into the issue"))
        #expect(SaneFeedbackCopy.mediaInstruction.contains("large videos"))
        #expect(SaneFeedbackCopy.mediaInstruction.contains("file-sharing link"))
    }

    @Test("Setapp report copy names the support email and never GitHub")
    func setappReportCopyUsesEmail() {
        let copy = [
            SaneFeedbackCopy.subtitle(channel: .setapp),
            SaneFeedbackCopy.privacyLine(channel: .setapp),
            SaneFeedbackCopy.mediaInstruction(channel: .setapp),
            SaneFeedbackCopy.reportButtonTitle(channel: .setapp)
        ]
        #expect(SaneFeedbackCopy.reportsByEmail(channel: .setapp))
        #expect(copy.allSatisfy { !$0.localizedCaseInsensitiveContains("github") && !$0.contains("http") })
        #expect(copy[0].contains("hi@saneapps.com"))
        #expect(copy[1].contains("hi@saneapps.com"))
    }

    @Test("Direct and App Store report copy is unchanged", arguments: [SaneDistributionChannel.direct, .appStore])
    func otherChannelsKeepGitHubReport(channel: SaneDistributionChannel) {
        #expect(!SaneFeedbackCopy.reportsByEmail(channel: channel))
        #expect(SaneFeedbackCopy.subtitle(channel: channel)
            == "Describe the problem. Diagnostics are copied for GitHub, and selected media is prepared in a local folder.")
        #expect(SaneFeedbackCopy.privacyLine(channel: channel)
            == "Nothing is sent automatically. GitHub issues are public. Email sensitive reports to hi@saneapps.com.")
        #expect(SaneFeedbackCopy.mediaInstruction(channel: channel)
            == "After GitHub opens, drag prepared files into the issue. For large videos, paste a file-sharing link.")
        #expect(SaneFeedbackCopy.reportButtonTitle(channel: channel) == "Report")
        #expect(SaneAboutViewPolicy.showsExternalLinks(channel: channel))
    }

    @Test("Setapp report opens a mail draft to support with the details filled in")
    func setappReportBuildsMailDraft() throws {
        let report = SaneDiagnosticReport(
            appName: "SaneHosts", appVersion: "1.1.30", buildNumber: "1133", platformDescription: "macOS 27.3",
            deviceDescription: "Mac", recentLogs: [], settingsSummary: "", collectedAt: Date(timeIntervalSince1970: 0)
        )
        let url = try #require(report.supportEmailURL(title: "A + B & C", userDescription: "A + B & C\nsecond line"))
        #expect(url.absoluteString.hasPrefix("mailto:hi@saneapps.com?subject="))
        #expect(url.absoluteString.contains("A%20%2B%20B%20%26%20C"))
        #expect(!url.absoluteString.localizedCaseInsensitiveContains("github"))

        let items = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems)
        #expect(items.first?.value == "SaneHosts problem: A + B & C")
        let body = try #require(items.last?.value)
        #expect(body.contains("second line"))
        #expect(body.contains("SaneHosts 1.1.30 (1133)"))
        #expect(body.contains("Press Cmd+V below"))
        #expect(!report.toMarkdown(userDescription: "x").localizedCaseInsensitiveContains("github"))
    }

    @Test("Licence website buttons and the no-diagnostics fallback follow the channel")
    func licenceButtonsFollowChannel() throws {
        let source = try String(
            contentsOf: saneUIPackageRootURL()
                .appendingPathComponent("Sources/SaneUI/Components/SaneAboutView.swift"),
            encoding: .utf8
        )
        #expect(source.contains("if SaneAboutViewPolicy.showsExternalLinks() {\n                                        CompactRow(labels.licenseSourceLabel)"))
        #expect(source.contains("if !SaneAboutViewPolicy.showsExternalLinks() {\n                openURL(SaneDiagnosticReport.supportEmailURL("))
    }

    @Test("Feedback view exposes media attachment workflow")
    func feedbackViewExposesMediaAttachments() throws {
        let source = try String(
            contentsOf: saneUIPackageRootURL()
                .appendingPathComponent("Sources/SaneUI/Components/SaneFeedbackView.swift"),
            encoding: .utf8
        )

        #expect(source.contains("Photos and Videos"))
        #expect(source.contains("NSOpenPanel"))
        #expect(source.contains("prepareAttachmentPackage"))
        #expect(source.contains("SaneFeedbackCopy.mediaInstruction(channel: channel)"))
        #expect(source.contains("reportErrorMessage"))
        #expect(!source.contains("try? Self.prepareAttachmentPackage"))
        #expect(source.contains("if selectedAttachmentURLs.isEmpty {\n                dismiss()"))
    }

    @Test("Feedback view has explicit escape paths")
    func feedbackViewHasExplicitEscapePaths() throws {
        let source = try String(
            contentsOf: saneUIPackageRootURL()
                .appendingPathComponent("Sources/SaneUI/Components/SaneFeedbackView.swift"),
            encoding: .utf8
        )

        #expect(source.contains("Image(systemName: \"xmark.circle.fill\")"))
        #expect(source.contains("Button(\"Cancel\")"))
        #expect(source.contains(".keyboardShortcut(.cancelAction)"))
    }
}

struct LicenseSettingsLayoutTests {
    @Test("Panel actions use adaptive fitted labels")
    func panelActionsUseAdaptiveFittedLabels() throws {
        let source = try String(
            contentsOf: saneUIPackageRootURL()
                .appendingPathComponent("Sources/SaneUI/License/LicenseSettingsView.swift"),
            encoding: .utf8
        )

        #expect(source.contains("ViewThatFits(in: .horizontal)"))
        #expect(source.contains("fittedActionLabel"))
        #expect(source.contains(".minimumScaleFactor(0.84)"))
        #expect(source.contains("licenseService.isProTrialActive"))
        #expect(source.contains("directTrialActions"))
        #expect(source.contains("accessibilityIdentifier(\"saneui-license-enter-key\")"))
        #expect(source.contains("accessibilityIdentifier(\"saneui-license-deactivate\")"))
        #expect(source.contains(".accessibilityLabel(labels.directEntryLabel ?? licenseService.alternateEntryLabel)"))
        #expect(source.contains(".accessibilityLabel(labels.directManagementLabel ?? licenseService.accessManagementLabel)"))
    }
}

struct SaneDistributionChannelTests {
    @Test("Direct channel keeps support and in-app updates")
    func directPolicy() {
        #expect(SaneDistributionChannel.direct.showsSupportSection)
        #expect(SaneDistributionChannel.direct.supportsInAppUpdates)
        #expect(SaneDistributionChannel.direct.managementLabel == nil)
    }

    @Test("Setapp channel hides support and updates")
    func setappPolicy() {
        #expect(!SaneDistributionChannel.setapp.showsSupportSection)
        #expect(!SaneDistributionChannel.setapp.supportsInAppUpdates)
        #expect(SaneDistributionChannel.setapp.managementLabel == "Managed by Setapp")
    }
}

#if canImport(AppKit)
    @MainActor
    private final class StandardMenuTarget: NSObject {
        @objc func openApp(_: Any?) {}
        @objc func openSettings(_: Any?) {}
        @objc func checkForUpdates(_: Any?) {}
        @objc func license(_: Any?) {}
        @objc func about(_: Any?) {}
        @objc func whatsNew(_: Any?) {}
        @objc func quit(_: Any?) {}
    }

    @MainActor
    struct SaneStandardMenuPolicyTests {
        @Test("Settings item uses the shared title and command shortcut")
        func settingsItemUsesSharedTitleAndShortcut() {
            let target = StandardMenuTarget()
            let item = SaneStandardMenu.settingsItem(
                target: target,
                action: #selector(StandardMenuTarget.openSettings(_:))
            )

            #expect(item.title == "Settings...")
            #expect(item.keyEquivalent == ",")
            #expect(item.keyEquivalentModifierMask.contains(.command))
            #expect(item.action == #selector(StandardMenuTarget.openSettings(_:)))
            #expect(item.target === target)
        }

        @Test("Dock settings item can omit the keyboard shortcut")
        func dockSettingsItemCanOmitShortcut() {
            let target = StandardMenuTarget()
            let item = SaneStandardMenu.settingsItem(
                target: target,
                action: #selector(StandardMenuTarget.openSettings(_:)),
                keyEquivalent: ""
            )

            #expect(item.title == "Settings...")
            #expect(item.keyEquivalent.isEmpty)
            #expect(item.keyEquivalentModifierMask.isEmpty)
        }

        @Test("Shared footer items use standard titles")
        func sharedFooterItemsUseStandardTitles() {
            let target = StandardMenuTarget()
            let openItem = SaneStandardMenu.openAppItem(
                appName: "SaneClick",
                target: target,
                action: #selector(StandardMenuTarget.openApp(_:))
            )
            let updateItem = SaneStandardMenu.checkForUpdatesItem(
                target: target,
                action: #selector(StandardMenuTarget.checkForUpdates(_:))
            )
            let licenseItem = SaneStandardMenu.licenseItem(
                target: target,
                action: #selector(StandardMenuTarget.license(_:))
            )
            let aboutItem = SaneStandardMenu.aboutAndBugReportItem(
                target: target,
                action: #selector(StandardMenuTarget.about(_:))
            )
            let whatsNewItem = SaneStandardMenu.whatsNewItem(
                target: target,
                action: #selector(StandardMenuTarget.whatsNew(_:))
            )
            let quitItem = SaneStandardMenu.quitItem(
                appName: "SaneClick",
                target: target,
                action: #selector(StandardMenuTarget.quit(_:))
            )

            #expect(openItem.title == "Open SaneClick")
            #expect(updateItem.title == "Check for Updates...")
            #expect(licenseItem.title == "License...")
            #expect(aboutItem.title == "About / Report a Bug...")
            #expect(whatsNewItem.title == "What's New...")
            #expect(updateItem.keyEquivalent.isEmpty)
            #expect(quitItem.title == "Quit SaneClick")
            #expect(quitItem.keyEquivalent == "q")
            #expect(quitItem.keyEquivalentModifierMask.contains(.command))
        }
    }
#endif

struct SaneGradientBackgroundTests {
    @Test("Panel gradient stays calmer than standard")
    func panelGradientUsesLowerOpacity() {
        #expect(SaneGradientBackground.meshOpacity(for: .panel) < SaneGradientBackground.meshOpacity(for: .standard))
        #expect(SaneGradientBackground.meshOpacity(for: .panel) == 0.9)
        #expect(SaneGradientBackground.meshOpacity(for: .standard) == 1.0)
    }

    @Test("Gradient animation is opt-in and respects reduce motion")
    func gradientAnimationIsOptIn() {
        #expect(!SaneGradientBackground.usesAnimatedMesh(style: .panel, reduceMotion: false))
        #expect(!SaneGradientBackground.usesAnimatedMesh(style: .standard, reduceMotion: false))
        #expect(SaneGradientBackground.usesAnimatedMesh(
            style: .standard,
            reduceMotion: false,
            motion: .animated
        ))
        #expect(!SaneGradientBackground.usesAnimatedMesh(style: .standard, reduceMotion: true))
        #expect(!SaneGradientBackground.usesAnimatedMesh(
            style: .standard,
            reduceMotion: true,
            motion: .animated
        ))
    }
}
