import AppKit
import SwiftUI
import LumaTranslatorCore
import XCTest
@testable import LumaTranslatorPanel

@MainActor
final class TranslationPanelViewMeasurementTests: XCTestCase {
    func testAppearanceSettingsUpdatePanelLayoutMetricsWhenViewIsHosted() {
        let defaults = UserDefaults.standard
        defaults.set(21.0, forKey: SettingsStore.Keys.appearanceFontSize)
        defaults.set(8.0, forKey: SettingsStore.Keys.appearanceLineSpacing)
        defaults.set("Wide", forKey: SettingsStore.Keys.appearancePanelWidth)
        defer {
            defaults.removeObject(forKey: SettingsStore.Keys.appearanceFontSize)
            defaults.removeObject(forKey: SettingsStore.Keys.appearanceLineSpacing)
            defaults.removeObject(forKey: SettingsStore.Keys.appearancePanelWidth)
        }

        let model = TranslationPanelViewModel()
        let view = TranslationPanelView(
            viewModel: model,
            onClose: {},
            onHeightChange: { _ in }
        )
        let hostingView = NSHostingView(rootView: view)
        hostingView.frame = CGRect(
            x: 0,
            y: 0,
            width: PanelAppearanceSettings.wideWidth,
            height: PanelConstants.initialHeight
        )
        let window = NSWindow(
            contentRect: hostingView.frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.contentView = hostingView
        window.orderFrontRegardless()
        hostingView.layoutSubtreeIfNeeded()
        RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.05))

        XCTAssertEqual(model.layoutMetrics.fontSize, 21)
        XCTAssertEqual(model.layoutMetrics.lineSpacing, 8)
        XCTAssertEqual(
            model.layoutMetrics.textWidth, PanelAppearanceSettings.wideWidth - PanelConstants.horizontalPadding * 2)

        window.orderOut(nil)
    }

    func testCandidateMeasurementAppendsVisibleTextWhenViewIsHosted() {
        let model = TranslationPanelViewModel()
        model.contentHeight = 24
        model.currentPanelHeight = PanelConstants.initialHeight

        let view = TranslationPanelView(
            viewModel: model,
            onClose: {},
            onHeightChange: { _ in }
        )
        let hostingView = NSHostingView(rootView: view)
        hostingView.frame = CGRect(
            x: 0,
            y: 0,
            width: PanelConstants.width,
            height: PanelConstants.initialHeight
        )
        let window = NSWindow(
            contentRect: hostingView.frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.contentView = hostingView
        window.orderFrontRegardless()

        model.prepareForVisibleRelease("新")

        let deadline = Date().addingTimeInterval(1)
        while Date() < deadline, model.translatedText != "新" {
            hostingView.layoutSubtreeIfNeeded()
            RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.01))
        }

        XCTAssertEqual(model.translatedText, "新")
        XCTAssertNil(model.candidateReleasedText)
        window.orderOut(nil)
    }

    func testCandidateMeasurementAppendsVisibleTextWhenOriginalPreviewIsShown() {
        let defaults = UserDefaults.standard
        let previousShowOriginalText = defaults.object(forKey: SettingsStore.Keys.showOriginalText)
        defaults.set(true, forKey: SettingsStore.Keys.showOriginalText)
        defer {
            if let previousShowOriginalText {
                defaults.set(previousShowOriginalText, forKey: SettingsStore.Keys.showOriginalText)
            } else {
                defaults.removeObject(forKey: SettingsStore.Keys.showOriginalText)
            }
        }

        let model = TranslationPanelViewModel()
        model.setOriginalText(
            """
            This is a longer selected source text that wraps across multiple lines in the floating panel.
            It should be shown as context above the translated result without blocking the first translated token.
            The translated text needs to keep streaming even while the source preview participates in layout.
            """
        )
        model.contentHeight = 24
        model.currentPanelHeight = PanelConstants.initialHeight

        let view = TranslationPanelView(
            viewModel: model,
            onClose: {},
            onHeightChange: { _ in }
        )
        let hostingView = NSHostingView(rootView: view)
        hostingView.frame = CGRect(
            x: 0,
            y: 0,
            width: PanelConstants.width,
            height: PanelConstants.initialHeight
        )
        let window = NSWindow(
            contentRect: hostingView.frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.contentView = hostingView
        window.orderFrontRegardless()

        model.prepareForVisibleRelease("新")

        let deadline = Date().addingTimeInterval(1)
        while Date() < deadline, model.translatedText != "新" {
            hostingView.layoutSubtreeIfNeeded()
            RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.01))
        }

        XCTAssertEqual(model.translatedText, "新")
        XCTAssertNil(model.candidateReleasedText)
        window.orderOut(nil)
    }
}
