import Foundation
import SwiftUI
#if canImport(AppKit)
import AppKit
#endif
@testable import SaneUI
import Testing

#if canImport(AppKit)
    private func saneUIPackageRootURL(filePath: StaticString = #filePath) -> URL {
        URL(fileURLWithPath: "\(filePath)")
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }

    @Suite("Settings Container Shared Chrome")
    struct SaneSettingsContainerContractTests {
        @Test("Crowded settings rows stack controls without squeezing the label")
        @MainActor
        func crowdedRowsUseVerticalSpace() {
            func size(width: CGFloat) -> CGSize {
                let view = NSHostingView(rootView:
                    CompactRow("Per-app paste mode") {
                        Color.clear.frame(width: 340, height: 24)
                    }
                    .frame(width: width)
                    .fixedSize(horizontal: false, vertical: true)
                )
                return view.fittingSize
            }
            let wide = size(width: 700)
            let narrow = size(width: 400)
            #expect(narrow.width == 400)
            #expect(narrow.height >= wide.height + 20)
        }

        @Test("Symbols of any height leave rows, buttons and cards the same height")
        @MainActor
        func symbolsDoNotChangeControlHeights() {
            func height(_ view: some View) -> CGFloat {
                NSHostingView(rootView: view.fixedSize()).fittingSize.height
            }
            // ladybug and key.fill are taller than link
            for icon in ["ladybug", "key.fill"] {
                #expect(height(CompactRow("Row", icon: icon) { Text("Value") }) == height(CompactRow("Row", icon: "link") { Text("Value") }))
                #expect(height(ActionButton("Open", icon: icon) {}) == height(ActionButton("Open") {}))
                #expect(height(CompactSection("Title", icon: icon) { Text("Body") }) == height(CompactSection("Title") { Text("Body") }))
            }
            #expect(height(Button("Remove") {}.buttonStyle(SaneActionButtonStyle(compact: true))) == height(Button("Remove") {}.buttonStyle(SaneActionButtonStyle())))
            #expect(height(SanePillarCard(icon: "bolt.fill", color: .yellow, title: "Power", lines: ["One"]))
                == height(SanePillarCard(icon: "heart.fill", color: .red, title: "Love", lines: ["One"])))
        }

        @Test("Upgrade and licence sheets keep the close button in the corner, not on its own empty row")
        func licenceSheetsHaveNoEmptyHeaderRow() throws {
            for file in ["ProUpsellView", "LicenseEntryView"] {
                let source = try String(
                    contentsOf: saneUIPackageRootURL().appendingPathComponent("Sources/SaneUI/License/\(file).swift"),
                    encoding: .utf8
                )
                #expect(source.contains(".overlay(alignment: .topTrailing)"))
                #expect(source.contains(".background(SaneGradientBackground())"))
                #expect(source.components(separatedBy: "xmark.circle.fill").count == 2, "one close button in \(file)")
            }
        }

        @Test("Settings chrome avoids NavigationSplitView in native Settings hosts")
        func settingsChromeUsesDeterministicSidebarLayout() throws {
            let source = try String(
                contentsOf: saneUIPackageRootURL()
                    .appendingPathComponent("Sources/SaneUI/Components/SaneSettingsContainer.swift"),
                encoding: .utf8
            )

            #expect(source.contains("HStack(spacing: 0)"))
            #expect(source.contains("selection.wrappedValue = tab"))
            #expect(source.contains(".contentShape(Rectangle())"))
            #expect(source.contains("ScrollViewReader { proxy in"))
            #expect(source.contains("proxy.scrollTo((selection.wrappedValue ?? defaultTab).id, anchor: .center)"))
            #expect(source.contains(".onChange(of: selection.wrappedValue)"))
            #expect(!source.contains("NavigationSplitView"))
            #expect(source.contains("private struct SaneSettingsBackground: View"))
            #expect(!source.contains("motion: .animated"))
            #expect(source.contains(".background(SaneSettingsBackground())"))
            #expect(source.contains(".environment(\\.font, SaneTypography.body)"))
            #expect(!source.contains("VisualEffectBlur"))
        }

        @Test("Shared settings resize grip is owned by SaneUI")
        func sharedResizeGripIsOwnedBySaneUI() throws {
            let source = try String(
                contentsOf: saneUIPackageRootURL()
                    .appendingPathComponent("Sources/SaneUI/Components/SaneSettingsContainer.swift"),
                encoding: .utf8
            )

            #expect(source.contains("public struct SaneSettingsResizeGrip: NSViewRepresentable"))
            #expect(source.contains("public final class SaneSettingsResizeGripView: NSView"))
            #expect(source.contains("setAccessibilityLabel(\"Resize Settings window\")"))
            #expect(source.contains("window.setFrame(frame, display: true)"))
        }
    }
#endif
