import AppKit
import LumaTranslatorCore
import XCTest
@testable import LumaTranslatorPanel

@MainActor
final class FloatingTranslationPanelControllerTests: XCTestCase {
    func testDefaultAnimationPolicyRetainsProductionDurations() {
        let controller = FloatingTranslationPanelController(
            viewModel: TranslationPanelViewModel()
        )

        XCTAssertEqual(controller.animationPolicy.execution, .animated)
        XCTAssertEqual(controller.animationPolicy.presentationDuration, 0.12)
        XCTAssertEqual(controller.animationPolicy.retractionDuration, 0.16)
        XCTAssertEqual(controller.animationPolicy.heightUpdateDuration, 0.16)
        XCTAssertEqual(controller.animationPolicy.dismissalDuration, 0.1)
    }

    func testPresentAppliesStoredDarkThemeToPanelAppearance() {
        let defaults = UserDefaults.standard
        let previousTheme = defaults.string(forKey: SettingsStore.Keys.appearanceTheme)
        defaults.set("Dark", forKey: SettingsStore.Keys.appearanceTheme)
        defer {
            if let previousTheme {
                defaults.set(previousTheme, forKey: SettingsStore.Keys.appearanceTheme)
            } else {
                defaults.removeObject(forKey: SettingsStore.Keys.appearanceTheme)
            }
        }

        let model = TranslationPanelViewModel()
        let controller = makeController(viewModel: model)
        controller.present(anchor: CGPoint(x: 300, y: 500))

        guard let panel = controller.panel else {
            XCTFail("Expected controller to create a panel")
            return
        }
        defer { panel.orderOut(nil) }

        let deadline = Date().addingTimeInterval(1)
        while Date() < deadline, panel.appearance?.name != .darkAqua {
            RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.01))
        }

        XCTAssertEqual(panel.appearance?.name, .darkAqua)
    }

    func testVisiblePanelUpdatesAppearanceWhenStoredThemeChanges() {
        let defaults = UserDefaults.standard
        let previousTheme = defaults.string(forKey: SettingsStore.Keys.appearanceTheme)
        defaults.set("Dark", forKey: SettingsStore.Keys.appearanceTheme)
        defer {
            if let previousTheme {
                defaults.set(previousTheme, forKey: SettingsStore.Keys.appearanceTheme)
            } else {
                defaults.removeObject(forKey: SettingsStore.Keys.appearanceTheme)
            }
        }

        let model = TranslationPanelViewModel()
        let controller = makeController(viewModel: model)
        controller.present(anchor: CGPoint(x: 300, y: 500))

        guard let panel = controller.panel else {
            XCTFail("Expected controller to create a panel")
            return
        }
        defer { panel.orderOut(nil) }

        XCTAssertTrue(waitUntil { panel.appearance?.name == .darkAqua })

        defaults.set("Light", forKey: SettingsStore.Keys.appearanceTheme)
        XCTAssertTrue(waitUntil { panel.appearance?.name == .aqua })

        defaults.set("System", forKey: SettingsStore.Keys.appearanceTheme)
        XCTAssertTrue(
            waitUntil {
                panel.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .aqua
            })
    }

    func testPresentUsesWindowSizeIncludingShadowOutset() {
        let defaults = UserDefaults.standard
        defaults.set("Wide", forKey: SettingsStore.Keys.appearancePanelWidth)
        defaults.set(1.0, forKey: SettingsStore.Keys.appearanceShadowIntensity)
        defer {
            defaults.removeObject(forKey: SettingsStore.Keys.appearancePanelWidth)
            defaults.removeObject(forKey: SettingsStore.Keys.appearanceShadowIntensity)
        }

        let model = TranslationPanelViewModel()
        let controller = makeController(viewModel: model)
        controller.present(anchor: CGPoint(x: 300, y: 500))

        guard let panel = controller.panel else {
            XCTFail("Expected controller to create a panel")
            return
        }
        defer { panel.orderOut(nil) }

        XCTAssertEqual(panel.frame.width, 556, accuracy: 0.5)
        XCTAssertEqual(panel.frame.height, 276, accuracy: 0.5)
    }

    func testPresentUsesMenuBarPlacementWhenConfigured() {
        let defaults = UserDefaults.standard
        let previousPosition = defaults.string(forKey: SettingsStore.Keys.resultDisplayPosition)
        defaults.set("Menu bar", forKey: SettingsStore.Keys.resultDisplayPosition)
        defer {
            if let previousPosition {
                defaults.set(previousPosition, forKey: SettingsStore.Keys.resultDisplayPosition)
            } else {
                defaults.removeObject(forKey: SettingsStore.Keys.resultDisplayPosition)
            }
        }

        let model = TranslationPanelViewModel()
        let controller = makeController(viewModel: model)
        controller.present(anchor: CGPoint(x: 300, y: 500))

        guard let panel = controller.panel else {
            XCTFail("Expected controller to create a panel")
            return
        }
        defer { panel.orderOut(nil) }

        let screen = NSScreen.screens.first { $0.frame.contains(CGPoint(x: 300, y: 500)) } ?? NSScreen.main!
        let expectedFrame = PanelPlacement.menuBarFrame(
            size: CGSize(width: panel.frame.width, height: panel.frame.height),
            visibleFrame: screen.visibleFrame
        )

        XCTAssertEqual(panel.frame.minX, expectedFrame.minX, accuracy: 1)
        XCTAssertEqual(panel.frame.minY, expectedFrame.minY, accuracy: 1)
        XCTAssertEqual(panel.frame.width, expectedFrame.width, accuracy: 1)
        XCTAssertEqual(panel.frame.height, expectedFrame.height, accuracy: 1)
    }

    func testAppearanceWidthChangeResizesWindowPreservingTopAndCenter() {
        let model = TranslationPanelViewModel()
        let controller = makeController(viewModel: model)
        controller.present(anchor: CGPoint(x: 300, y: 500))

        guard let panel = controller.panel else {
            XCTFail("Expected controller to create a panel")
            return
        }
        defer { panel.orderOut(nil) }
        panel.contentView = nil

        XCTAssertTrue(waitUntil(timeout: 2) { controller.visibilityState == .visible })

        let originalTop = panel.frame.maxY
        let originalCenterX = panel.frame.midX

        controller.applyAppearanceMetrics(contentWidth: 500, shadowOutset: 28)

        XCTAssertEqual(panel.frame.width, 556, accuracy: 0.5)
        XCTAssertEqual(panel.frame.maxY, originalTop, accuracy: 0.5)
        XCTAssertEqual(panel.frame.midX, originalCenterX, accuracy: 0.5)
    }

    func testUserMoveDuringStreamingGrowthKeepsMovedTopEdge() {
        let model = TranslationPanelViewModel()
        let animationDriver = ControlledPanelAnimationDriver()
        let controller = FloatingTranslationPanelController(
            viewModel: model,
            animationPolicy: .controlled(animationDriver)
        )
        controller.present(anchor: CGPoint(x: 300, y: 500))
        animationDriver.completeNextAnimation()

        guard let panel = controller.panel else {
            XCTFail("Expected controller to create a panel")
            return
        }
        defer { panel.orderOut(nil) }
        panel.contentView = nil

        panel.setFrame(
            CGRect(
                x: panel.frame.minX,
                y: 400,
                width: panel.frame.width,
                height: 286
            ),
            display: true
        )
        let requestedMovedFrame = CGRect(
            x: panel.frame.minX + 80,
            y: 760 - panel.frame.height,
            width: panel.frame.width,
            height: panel.frame.height
        )

        model.streamingState = .streaming
        model.contentHeight = 203
        model.visibleContentHeight = 213.5
        model.currentPanelHeight = 286
        model.requestedPanelHeight = 308
        controller.updateHeight(203)

        panel.setFrame(requestedMovedFrame, display: true)
        let movedFrame = panel.frame
        let movedTopEdge = movedFrame.maxY
        NotificationCenter.default.post(name: NSWindow.didMoveNotification, object: panel)

        model.contentHeight = 226
        model.visibleContentHeight = 246.5
        model.requestedPanelHeight = 330
        controller.updateHeight(226)

        XCTAssertEqual(animationDriver.pendingAnimationCount, 1)
        animationDriver.completeNextAnimation()
        XCTAssertTrue(waitUntil(timeout: 2) { animationDriver.pendingAnimationCount == 1 })
        animationDriver.completeNextAnimation()

        XCTAssertEqual(panel.frame.maxY, movedTopEdge, accuracy: 1)
        XCTAssertEqual(panel.frame.minX, movedFrame.minX, accuracy: 1)
        XCTAssertGreaterThanOrEqual(panel.frame.height, 329.5)
    }

    func testHeightAnimationCoalescesOverlappingGrowthUpdates() {
        let model = TranslationPanelViewModel()
        let animationDriver = ControlledPanelAnimationDriver()
        let controller = FloatingTranslationPanelController(
            viewModel: model,
            animationPolicy: .controlled(animationDriver)
        )
        controller.present(anchor: CGPoint(x: 300, y: 300))
        animationDriver.completeNextAnimation()

        guard let panel = controller.panel else {
            XCTFail("Expected controller to create a panel")
            return
        }
        defer { panel.orderOut(nil) }

        RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.1))
        panel.setFrame(
            CGRect(
                x: panel.frame.minX,
                y: 400,
                width: panel.frame.width,
                height: 286
            ),
            display: true
        )
        model.streamingState = .streaming
        model.contentHeight = 203
        model.visibleContentHeight = 213.5
        model.currentPanelHeight = 286
        model.requestedPanelHeight = 308
        controller.updateHeight(203)

        model.contentHeight = 226
        model.visibleContentHeight = 246.5
        model.requestedPanelHeight = 330
        controller.updateHeight(226)

        XCTAssertEqual(animationDriver.pendingAnimationCount, 1)
        animationDriver.completeNextAnimation()
        XCTAssertEqual(animationDriver.pendingAnimationCount, 1)
        animationDriver.completeNextAnimation()

        XCTAssertGreaterThanOrEqual(panel.frame.height, 330)
    }

    func testUpdateHeightAddsSupplementalOriginalRegionHeight() {
        let model = TranslationPanelViewModel()
        let controller = makeController(viewModel: model)
        controller.present(anchor: CGPoint(x: 300, y: 500))

        guard let panel = controller.panel else {
            XCTFail("Expected controller to create a panel")
            return
        }
        defer { panel.orderOut(nil) }
        panel.contentView = nil

        controller.applyAppearanceMetrics(contentWidth: PanelConstants.width, shadowOutset: 0)
        panel.setFrame(
            CGRect(x: 100, y: 100, width: PanelConstants.width, height: 220),
            display: true
        )

        let currentContentHeight = panel.frame.height
        model.currentPanelHeight = currentContentHeight
        model.visibleContentHeight = currentContentHeight - 60
        model.contentHeight = 190

        controller.updateHeight(model.contentHeight)
        XCTAssertTrue(waitUntil { panel.frame.height > currentContentHeight + 0.5 })
        let baselineHeight = panel.frame.height
        XCTAssertLessThan(baselineHeight - currentContentHeight, model.contentHeight)

        panel.setFrame(
            CGRect(x: 100, y: 100, width: PanelConstants.width, height: 220),
            display: true
        )
        let resetContentHeight = panel.frame.height
        model.currentPanelHeight = resetContentHeight
        model.visibleContentHeight = resetContentHeight - 60
        model.contentHeight = 190

        controller.updateHeight(supplementalContentHeight: 74)

        XCTAssertTrue(waitUntil { panel.frame.height >= baselineHeight + 73.5 })
        XCTAssertGreaterThanOrEqual(panel.frame.height - baselineHeight, 73.5)
        XCTAssertEqual(model.contentHeight, 190)
    }

    func testSupplementalOriginalCollapseShrinksPanelWhileStreamingBelowMaxHeight() {
        let model = TranslationPanelViewModel()
        let controller = makeController(viewModel: model)
        controller.present(anchor: CGPoint(x: 300, y: 500))

        guard let panel = controller.panel else {
            XCTFail("Expected controller to create a panel")
            return
        }
        defer { panel.orderOut(nil) }
        panel.contentView = nil
        controller.applyAppearanceMetrics(contentWidth: PanelConstants.width, shadowOutset: 0)
        panel.setFrame(
            CGRect(x: 100, y: 100, width: PanelConstants.width, height: 220),
            display: true
        )

        model.streamingState = .streaming
        model.contentHeight = 120
        model.visibleContentHeight = 220
        model.currentPanelHeight = 220
        controller.updateHeight(supplementalContentHeight: 74)
        XCTAssertTrue(
            waitUntil(timeout: 2) {
                abs(model.currentPanelHeight - 294) <= 1
            })

        model.streamingState = .streaming
        model.contentHeight = 120
        model.visibleContentHeight = 220
        controller.updateHeight(supplementalContentHeight: 34)

        let expectedContentHeight = PanelConstants.initialHeight + 34
        XCTAssertTrue(
            waitUntil(timeout: 2) {
                abs(model.currentPanelHeight - expectedContentHeight) <= 1
            },
            """
            Expected content height \(expectedContentHeight), got \(model.currentPanelHeight).
            model.supplementalContentHeight=\(model.supplementalContentHeight)
            windowHeight=\(panel.frame.height)
            """)
        XCTAssertEqual(
            model.currentPanelHeight - model.supplementalContentHeight,
            PanelConstants.initialHeight,
            accuracy: 1
        )
    }

    func testRetranslationRetirementClearsAfterRacedHeightUpdate() {
        let model = TranslationPanelViewModel()
        let animationDriver = ControlledPanelAnimationDriver()
        let controller = FloatingTranslationPanelController(
            viewModel: model,
            animationPolicy: .controlled(animationDriver)
        )
        controller.present(anchor: CGPoint(x: 300, y: 300))
        animationDriver.completeNextAnimation()

        guard let panel = controller.panel else {
            XCTFail("Expected controller to create a panel")
            return
        }
        defer { panel.orderOut(nil) }

        panel.setFrame(
            CGRect(
                x: panel.frame.minX,
                y: panel.frame.maxY - 320,
                width: panel.frame.width,
                height: 320
            ),
            display: true
        )

        model.translatedText = "Done"
        model.streamingState = .completed
        model.beginActionRowRetirementIfNeeded()
        model.prepareForRetranslation(keepPin: true)

        XCTAssertNotNil(model.retiringActionAvailability)
        XCTAssertTrue(model.isActionRowRetirementVisible)

        controller.restartInPlace()
        controller.updateHeight(260)

        XCTAssertEqual(animationDriver.pendingAnimationCount, 2)
        XCTAssertNotNil(model.retiringActionAvailability)
        animationDriver.completeNextAnimation()
        XCTAssertNotNil(model.retiringActionAvailability)
        animationDriver.completeNextAnimation()

        XCTAssertNil(model.retiringActionAvailability)
        XCTAssertFalse(model.isActionRowRetirementVisible)
    }

    func testRetranslationShrinkKeepsTranslationRegionAtInitialHeightWithOriginalSupplementalHeight() {
        let model = TranslationPanelViewModel()
        let controller = makeController(viewModel: model)
        controller.present(anchor: CGPoint(x: 300, y: 500))

        guard let panel = controller.panel else {
            XCTFail("Expected controller to create a panel")
            return
        }
        defer { panel.orderOut(nil) }
        panel.contentView = nil
        controller.applyAppearanceMetrics(contentWidth: PanelConstants.width, shadowOutset: 0)
        panel.setFrame(
            CGRect(x: 100, y: 100, width: PanelConstants.width, height: 520),
            display: true
        )

        model.translatedText = "Long completed translation"
        model.setOriginalText("Original text that remains visible during retranslation")
        model.streamingState = .completed
        model.contentHeight = 900
        model.visibleContentHeight = 360
        model.currentPanelHeight = 520
        model.supplementalContentHeight = 74
        model.beginActionRowRetirementIfNeeded()
        model.prepareForRetranslation(keepPin: true)

        controller.restartInPlace()
        controller.applyAppearanceMetrics(contentWidth: PanelConstants.width, shadowOutset: 0)

        XCTAssertTrue(
            waitUntil(timeout: 2) {
                model.supplementalContentHeight > 0
            }, "Expected hosted view to report original supplemental height")
        let expectedContentHeight = PanelConstants.initialHeight + model.supplementalContentHeight
        XCTAssertTrue(
            waitUntil(timeout: 2) {
                abs(model.currentPanelHeight - expectedContentHeight) <= 1
            },
            """
            Expected content height \(expectedContentHeight), got \(model.currentPanelHeight).
            windowHeight=\(panel.frame.height)
            model.currentPanelHeight=\(model.currentPanelHeight)
            model.supplementalContentHeight=\(model.supplementalContentHeight)
            model.contentHeight=\(model.contentHeight)
            model.target=\(model.targetPanelHeight(maxHeight: model.boundedMaxPanelHeight, additionalContentHeight: model.supplementalContentHeight))
            retiring=\(String(describing: model.retiringActionAvailability))
            """)
        XCTAssertEqual(
            model.currentPanelHeight - model.supplementalContentHeight,
            PanelConstants.initialHeight,
            accuracy: 1
        )
    }

    func testRetranslationShrinkPreservesExistingOriginalSupplementalHeight() {
        let model = TranslationPanelViewModel()
        let controller = makeController(viewModel: model)
        controller.present(anchor: CGPoint(x: 300, y: 500))

        guard let panel = controller.panel else {
            XCTFail("Expected controller to create a panel")
            return
        }
        defer { panel.orderOut(nil) }
        panel.contentView = nil
        controller.applyAppearanceMetrics(contentWidth: PanelConstants.width, shadowOutset: 0)
        panel.setFrame(
            CGRect(x: 100, y: 100, width: PanelConstants.width, height: 520),
            display: true
        )

        controller.updateHeight(supplementalContentHeight: 74)
        XCTAssertEqual(model.supplementalContentHeight, 74)

        panel.setFrame(
            CGRect(x: 100, y: 100, width: PanelConstants.width, height: 520),
            display: true
        )
        model.translatedText = "Long completed translation"
        model.setOriginalText("Original text that remains visible during retranslation")
        model.streamingState = .completed
        model.contentHeight = 900
        model.visibleContentHeight = 360
        model.currentPanelHeight = 520
        model.beginActionRowRetirementIfNeeded()
        model.prepareForRetranslation(keepPin: true)

        controller.restartInPlace()
        panel.contentView = nil

        let expectedContentHeight = PanelConstants.initialHeight + 74
        XCTAssertTrue(
            waitUntil(timeout: 2) {
                abs(model.currentPanelHeight - expectedContentHeight) <= 1
            },
            """
            Expected content height \(expectedContentHeight), got \(model.currentPanelHeight).
            model.supplementalContentHeight=\(model.supplementalContentHeight)
            windowHeight=\(panel.frame.height)
            """)
        XCTAssertEqual(
            model.currentPanelHeight - 74,
            PanelConstants.initialHeight,
            accuracy: 1
        )
    }

    private func waitUntil(
        timeout: TimeInterval = 1,
        condition: @escaping () -> Bool
    ) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() {
                return true
            }
            RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.01))
        }
        return condition()
    }

    private func makeController(
        viewModel: TranslationPanelViewModel
    ) -> FloatingTranslationPanelController {
        FloatingTranslationPanelController(
            viewModel: viewModel,
            animationPolicy: .synchronous
        )
    }
}
