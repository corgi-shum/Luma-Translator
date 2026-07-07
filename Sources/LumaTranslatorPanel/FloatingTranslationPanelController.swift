import AppKit
import SwiftUI
import LumaTranslatorCore

@MainActor
final class ControlledPanelAnimationDriver {
    private var pendingAnimations: [@MainActor @Sendable () -> Void] = []

    var pendingAnimationCount: Int {
        pendingAnimations.count
    }

    func enqueue(_ animation: @MainActor @escaping @Sendable () -> Void) {
        pendingAnimations.append(animation)
    }

    func completeNextAnimation() {
        guard !pendingAnimations.isEmpty else { return }
        pendingAnimations.removeFirst()()
    }
}

struct PanelAnimationPolicy: Equatable {
    enum Execution: Equatable {
        case animated
        case synchronous
        case controlled(ControlledPanelAnimationDriver)

        static func == (lhs: Execution, rhs: Execution) -> Bool {
            switch (lhs, rhs) {
            case (.animated, .animated), (.synchronous, .synchronous):
                true
            case let (.controlled(lhsDriver), .controlled(rhsDriver)):
                lhsDriver === rhsDriver
            default:
                false
            }
        }
    }

    let execution: Execution
    let presentationDuration: TimeInterval
    let retractionDuration: TimeInterval
    let heightUpdateDuration: TimeInterval
    let dismissalDuration: TimeInterval

    static let animated = PanelAnimationPolicy(
        execution: .animated,
        presentationDuration: 0.12,
        retractionDuration: 0.16,
        heightUpdateDuration: 0.16,
        dismissalDuration: 0.1
    )

    static let synchronous = PanelAnimationPolicy(
        execution: .synchronous,
        presentationDuration: 0.12,
        retractionDuration: 0.16,
        heightUpdateDuration: 0.16,
        dismissalDuration: 0.1
    )

    static func controlled(_ driver: ControlledPanelAnimationDriver) -> PanelAnimationPolicy {
        PanelAnimationPolicy(
            execution: .controlled(driver),
            presentationDuration: 0.12,
            retractionDuration: 0.16,
            heightUpdateDuration: 0.16,
            dismissalDuration: 0.1
        )
    }
}

@MainActor
private final class FloatingTranslationPanel: NSPanel {
    var onEscape: (() -> Void)?

    override var canBecomeKey: Bool {
        true
    }

    override var canBecomeMain: Bool {
        true
    }

    override func cancelOperation(_ sender: Any?) {
        onEscape?()
    }

    override func keyDown(with event: NSEvent) {
        guard event.keyCode == 53 else {
            super.keyDown(with: event)
            return
        }
        onEscape?()
    }
}

@MainActor
public final class FloatingTranslationPanelController {
    private let viewModel: TranslationPanelViewModel
    private let onRetranslate: () -> Void
    private let onOpenSettings: (() -> Void)?
    private let onOpenModelSettings: (() -> Void)?
    private let modelMenuState: () -> TranslationModelMenuState?
    private let onModelChange: (String) -> Void
    private let onTargetLanguageChange: (String) -> Void
    private let onDismiss: () -> Void
    let animationPolicy: PanelAnimationPolicy

    private(set) var panel: NSPanel?
    private(set) var hostingView: NSHostingView<TranslationPanelView>?
    private var mouseMonitor: Any?
    private var localMouseMonitor: Any?
    private var keyMonitor: Any?
    private(set) var visibilityState: PanelVisibilityState = .hidden
    private var animationGeneration = 0
    private var heightResizeGeneration = 0
    private var actionRowRetirementGeneration = 0
    private var activeHeightAnimationTarget: CGFloat?
    private var activeHeightAnimationAnchor: (minX: CGFloat, maxY: CGFloat)?
    private var activeHeightAnimationStartHeight: CGFloat?
    private var needsHeightUpdateAfterActiveAnimation = false
    private var moveObserver: NSObjectProtocol?
    private var movementGeneration = 0
    private var isUserMovingPanel = false
    private var needsHeightUpdateAfterMovement = false
    private var movementFrameAnchor: (minX: CGFloat, maxY: CGFloat)?
    private var ignoredHeightAnimationDrainAnchor: (minX: CGFloat, maxY: CGFloat)?
    private var ignoredHeightAnimationDrainGeneration = 0
    private var isRestoringMovementFrame = false
    private var appearanceContentWidth = PanelAppearanceSettings.currentPanelWidth()
    private var appearanceShadowOutset = PanelAppearanceSettings.currentShadowOutset()
    private var supplementalContentHeight: CGFloat = 0

    public convenience init(
        viewModel: TranslationPanelViewModel,
        onRetranslate: @escaping () -> Void = {},
        onOpenSettings: (() -> Void)? = nil,
        onOpenModelSettings: (() -> Void)? = nil,
        modelMenuState: @escaping () -> TranslationModelMenuState? = { nil },
        onModelChange: @escaping (String) -> Void = { _ in },
        onTargetLanguageChange: @escaping (String) -> Void = { _ in },
        onDismiss: @escaping () -> Void = {}
    ) {
        self.init(
            viewModel: viewModel,
            onRetranslate: onRetranslate,
            onOpenSettings: onOpenSettings,
            onOpenModelSettings: onOpenModelSettings,
            modelMenuState: modelMenuState,
            onModelChange: onModelChange,
            onTargetLanguageChange: onTargetLanguageChange,
            onDismiss: onDismiss,
            animationPolicy: .animated
        )
    }

    init(
        viewModel: TranslationPanelViewModel,
        onRetranslate: @escaping () -> Void = {},
        onOpenSettings: (() -> Void)? = nil,
        onOpenModelSettings: (() -> Void)? = nil,
        modelMenuState: @escaping () -> TranslationModelMenuState? = { nil },
        onModelChange: @escaping (String) -> Void = { _ in },
        onTargetLanguageChange: @escaping (String) -> Void = { _ in },
        onDismiss: @escaping () -> Void = {},
        animationPolicy: PanelAnimationPolicy
    ) {
        self.viewModel = viewModel
        self.onRetranslate = onRetranslate
        self.onOpenSettings = onOpenSettings
        self.onOpenModelSettings = onOpenModelSettings
        self.modelMenuState = modelMenuState
        self.onModelChange = onModelChange
        self.onTargetLanguageChange = onTargetLanguageChange
        self.onDismiss = onDismiss
        self.animationPolicy = animationPolicy
    }

    public var isVisible: Bool {
        panel?.isVisible == true
    }

    public func present(anchor: CGPoint? = nil, keepPosition: Bool = false) {
        refreshAppearanceMetricsFromDefaults()
        let panel = ensurePanel()
        installContent()
        animationGeneration += 1
        let generation = animationGeneration
        let panelWidth = appearanceWindowWidth
        let panelHeight = windowHeight(forContentHeight: PanelConstants.initialHeight)

        let frame: CGRect
        if keepPosition, !panel.frame.isEmpty {
            frame = CGRect(
                x: panel.frame.minX,
                y: panel.frame.maxY - panelHeight,
                width: panelWidth,
                height: panelHeight
            )
        } else {
            frame = initialFrame(
                anchor: anchor,
                size: CGSize(width: panelWidth, height: panelHeight),
            )
        }

        panel.setFrame(frame, display: true)
        activeHeightAnimationTarget = nil
        activeHeightAnimationAnchor = nil
        activeHeightAnimationStartHeight = nil
        needsHeightUpdateAfterActiveAnimation = false
        isUserMovingPanel = false
        needsHeightUpdateAfterMovement = false
        supplementalContentHeight = 0
        viewModel.supplementalContentHeight = 0
        movementFrameAnchor = nil
        ignoredHeightAnimationDrainAnchor = nil
        ignoredHeightAnimationDrainGeneration += 1
        movementGeneration += 1
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        panel.makeKey()
        setupEventMonitoring()
        visibilityState = .showing

        animatePresentation(of: panel) { [weak self] in
            guard let self, self.animationGeneration == generation, self.visibilityState == .showing else { return }
            self.visibilityState = .visible
        }
    }

    func restartInPlace() {
        guard let panel, visibilityState != .hidden else { return }
        let preservedSupplementalContentHeight = supplementalContentHeight
        installContent()
        panel.makeKey()
        setupEventMonitoring()
        supplementalContentHeight = preservedSupplementalContentHeight
        viewModel.supplementalContentHeight = preservedSupplementalContentHeight
        retractToInitialHeightClearingRetiringActions()
    }

    private func retractToInitialHeightClearingRetiringActions() {
        guard let panel, visibilityState != .hidden else { return }

        let currentContentHeight = contentHeight(forWindowHeight: panel.frame.height)
        let retractedContentHeight = PanelConstants.initialHeight + supplementalContentHeight
        let newContentHeight = min(retractedContentHeight, currentContentHeight)
        let newHeight = windowHeight(forContentHeight: newContentHeight)
        let newFrame = CGRect(
            x: panel.frame.minX,
            y: panel.frame.maxY - newHeight,
            width: panel.frame.width,
            height: newHeight
        )

        actionRowRetirementGeneration += 1
        let retirementGeneration = actionRowRetirementGeneration
        heightResizeGeneration += 1
        let heightGeneration = heightResizeGeneration
        activeHeightAnimationTarget = nil
        activeHeightAnimationAnchor = nil
        activeHeightAnimationStartHeight = nil
        needsHeightUpdateAfterActiveAnimation = false
        isUserMovingPanel = false
        needsHeightUpdateAfterMovement = false
        movementFrameAnchor = nil
        ignoredHeightAnimationDrainAnchor = nil
        ignoredHeightAnimationDrainGeneration += 1
        movementGeneration += 1
        viewModel.fadeOutActionRowRetirement()
        activeHeightAnimationTarget = newContentHeight
        activeHeightAnimationAnchor = (panel.frame.minX, panel.frame.maxY)
        activeHeightAnimationStartHeight = panel.frame.height
        animateRetraction(of: panel, to: newFrame) { [weak self] in
            guard let self,
                self.actionRowRetirementGeneration == retirementGeneration,
                self.visibilityState != .hidden,
                self.visibilityState != .hiding
            else {
                return
            }
            if self.heightResizeGeneration == heightGeneration {
                self.activeHeightAnimationTarget = nil
                self.activeHeightAnimationAnchor = nil
                self.activeHeightAnimationStartHeight = nil
                self.viewModel.panelHeightDidSettle(newContentHeight)
            }
            self.viewModel.clearActionRowRetirement()
            if self.needsHeightUpdateAfterActiveAnimation {
                self.needsHeightUpdateAfterActiveAnimation = false
                self.updateHeight(self.viewModel.contentHeight)
            }
        }
    }

    func updateHeight(_ height: CGFloat) {
        guard let panel, visibilityState != .hidden else { return }

        if isUserMovingPanel {
            needsHeightUpdateAfterMovement = true
            activeHeightAnimationTarget = nil
            activeHeightAnimationAnchor = nil
            activeHeightAnimationStartHeight = nil
            needsHeightUpdateAfterActiveAnimation = false
            return
        }

        if let anchor = activeHeightAnimationAnchor,
            abs(panel.frame.minX - anchor.minX) >= 0.5 || abs(panel.frame.maxY - anchor.maxY) >= 0.5
        {
            beginUserMovementTracking(for: panel)
            needsHeightUpdateAfterMovement = true
            return
        }

        let screen = screenContaining(point: CGPoint(x: panel.frame.midX, y: panel.frame.midY))
        let maxHeight = PanelPlacement.maxHeight(for: screen.visibleFrame)
        let availableBelowTopEdge =
            panel.frame.maxY - screen.visibleFrame.minY - PanelConstants.screenMargin - appearanceShadowOutset
        let minimumHeight = min(PanelConstants.initialHeight, max(1, availableBelowTopEdge))
        let boundedMaxHeight = max(minimumHeight, min(maxHeight, availableBelowTopEdge))
        viewModel.boundedMaxPanelHeight = boundedMaxHeight
        let currentContentHeight = contentHeight(forWindowHeight: panel.frame.height)
        viewModel.currentPanelHeight = currentContentHeight
        let newContentHeight = viewModel.targetPanelHeight(
            maxHeight: boundedMaxHeight,
            additionalContentHeight: supplementalContentHeight
        )
        let newHeight = windowHeight(forContentHeight: newContentHeight)
        viewModel.isPanelAtMaxHeight = viewModel.isTranslationAtMaxHeight(
            maxHeight: boundedMaxHeight,
            additionalContentHeight: supplementalContentHeight
        )

        let newFrame = CGRect(
            x: panel.frame.minX,
            y: panel.frame.maxY - newHeight,
            width: panel.frame.width,
            height: newHeight
        )

        if let activeHeightAnimationTarget {
            needsHeightUpdateAfterActiveAnimation =
                needsHeightUpdateAfterActiveAnimation || abs(activeHeightAnimationTarget - newContentHeight) >= 0.5
            return
        }

        guard abs(currentContentHeight - newContentHeight) >= PanelConstants.heightAnimationThreshold else {
            if viewModel.requestedPanelHeight != nil, newContentHeight > currentContentHeight + 0.5 {
                heightResizeGeneration += 1
                activeHeightAnimationTarget = nil
                activeHeightAnimationAnchor = nil
                activeHeightAnimationStartHeight = nil
                needsHeightUpdateAfterActiveAnimation = false
                panel.setFrame(newFrame, display: true)
                viewModel.panelHeightDidSettle(
                    newContentHeight,
                    reservationGeneration: viewModel.heightReservationGeneration
                )
            } else {
                viewModel.panelHeightDidSettle(currentContentHeight)
            }
            return
        }

        heightResizeGeneration += 1
        let heightGeneration = heightResizeGeneration
        let reservationGeneration = viewModel.heightReservationGeneration
        activeHeightAnimationTarget = newContentHeight
        activeHeightAnimationAnchor = (panel.frame.minX, panel.frame.maxY)
        activeHeightAnimationStartHeight = currentContentHeight
        animateHeightUpdate(of: panel, to: newFrame) { [weak self] in
            guard let self,
                self.heightResizeGeneration == heightGeneration,
                self.visibilityState != .hidden,
                self.visibilityState != .hiding
            else {
                return
            }
            self.activeHeightAnimationTarget = nil
            self.activeHeightAnimationAnchor = nil
            self.activeHeightAnimationStartHeight = nil
            self.viewModel.panelHeightDidSettle(
                newContentHeight,
                reservationGeneration: reservationGeneration
            )
            if self.needsHeightUpdateAfterActiveAnimation {
                self.needsHeightUpdateAfterActiveAnimation = false
                self.updateHeight(self.viewModel.contentHeight)
            }
        }
    }

    func updateHeight(supplementalContentHeight height: CGFloat) {
        let previousSupplementalContentHeight = supplementalContentHeight
        let nextSupplementalContentHeight = max(0, height)
        supplementalContentHeight = nextSupplementalContentHeight
        viewModel.supplementalContentHeight = previousSupplementalContentHeight
        updateHeight(viewModel.contentHeight)
        viewModel.supplementalContentHeight = nextSupplementalContentHeight
    }

    public func dismiss(cancelStream: Bool) {
        guard let panel, visibilityState != .hidden, visibilityState != .hiding else { return }

        onDismiss()
        animationGeneration += 1
        let generation = animationGeneration
        visibilityState = .hiding
        activeHeightAnimationTarget = nil
        activeHeightAnimationAnchor = nil
        activeHeightAnimationStartHeight = nil
        needsHeightUpdateAfterActiveAnimation = false
        isUserMovingPanel = false
        needsHeightUpdateAfterMovement = false
        movementFrameAnchor = nil
        ignoredHeightAnimationDrainAnchor = nil
        ignoredHeightAnimationDrainGeneration += 1
        movementGeneration += 1
        if cancelStream {
            viewModel.cancelStream()
        }
        cleanupEventMonitoring()

        animateDismissal(of: panel) { [weak self, weak panel] in
            guard let self, self.animationGeneration == generation, self.visibilityState == .hiding else { return }
            panel?.orderOut(nil)
            panel?.alphaValue = 1
            self.visibilityState = .hidden
        }
    }

    private func animatePresentation(
        of panel: NSPanel,
        completion: @MainActor @escaping @Sendable () -> Void
    ) {
        switch animationPolicy.execution {
        case .synchronous:
            panel.alphaValue = 1
            completion()
        case let .controlled(driver):
            driver.enqueue {
                panel.alphaValue = 1
                completion()
            }
        case .animated:
            NSAnimationContext.runAnimationGroup { context in
                context.duration = animationPolicy.presentationDuration
                context.timingFunction = CAMediaTimingFunction(name: .easeOut)
                panel.animator().alphaValue = 1
            } completionHandler: {
                Task { @MainActor in completion() }
            }
        }
    }

    private func animateRetraction(
        of panel: NSPanel,
        to frame: CGRect,
        completion: @MainActor @escaping @Sendable () -> Void
    ) {
        animateFrame(
            of: panel,
            to: frame,
            duration: animationPolicy.retractionDuration,
            completion: completion
        )
    }

    private func animateHeightUpdate(
        of panel: NSPanel,
        to frame: CGRect,
        completion: @MainActor @escaping @Sendable () -> Void
    ) {
        animateFrame(
            of: panel,
            to: frame,
            duration: animationPolicy.heightUpdateDuration,
            completion: completion
        )
    }

    private func animateFrame(
        of panel: NSPanel,
        to frame: CGRect,
        duration: TimeInterval,
        completion: @MainActor @escaping @Sendable () -> Void
    ) {
        switch animationPolicy.execution {
        case .synchronous:
            panel.setFrame(frame, display: true)
            completion()
        case let .controlled(driver):
            driver.enqueue {
                panel.setFrame(frame, display: true)
                completion()
            }
        case .animated:
            NSAnimationContext.runAnimationGroup { context in
                context.duration = duration
                context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                panel.animator().setFrame(frame, display: true)
            } completionHandler: {
                Task { @MainActor in completion() }
            }
        }
    }

    private func animateDismissal(
        of panel: NSPanel,
        completion: @MainActor @escaping @Sendable () -> Void
    ) {
        switch animationPolicy.execution {
        case .synchronous:
            panel.alphaValue = 0
            completion()
        case let .controlled(driver):
            driver.enqueue {
                panel.alphaValue = 0
                completion()
            }
        case .animated:
            NSAnimationContext.runAnimationGroup { context in
                context.duration = animationPolicy.dismissalDuration
                context.timingFunction = CAMediaTimingFunction(name: .easeIn)
                panel.animator().alphaValue = 0
            } completionHandler: {
                Task { @MainActor in completion() }
            }
        }
    }

    @discardableResult
    func ensurePanel() -> NSPanel {
        if let panel {
            return panel
        }

        let panel = FloatingTranslationPanel(
            contentRect: CGRect(
                x: 0,
                y: 0,
                width: appearanceWindowWidth,
                height: windowHeight(forContentHeight: PanelConstants.initialHeight)
            ),
            styleMask: [.nonactivatingPanel, .borderless, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        panel.level = .floating
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.appearance = AppearanceTheme.current().nsAppearance
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isMovableByWindowBackground = true
        panel.isReleasedWhenClosed = false
        panel.onEscape = { [weak self] in
            self?.dismiss(cancelStream: true)
        }

        moveObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didMoveNotification,
            object: panel,
            queue: nil
        ) { [weak self] _ in
            if Thread.isMainThread {
                MainActor.assumeIsolated {
                    self?.panelDidMove()
                }
            } else {
                Task { @MainActor [weak self] in
                    self?.panelDidMove()
                }
            }
        }

        self.panel = panel
        return panel
    }

    func installContent() {
        let panel = ensurePanel()
        let view = TranslationPanelView(
            viewModel: viewModel,
            onClose: { [weak self] in
                self?.dismiss(cancelStream: true)
            },
            onHeightChange: { [weak self] height in
                self?.updateHeight(supplementalContentHeight: height)
            },
            onRetranslate: { [weak self] in
                guard let self else { return }
                self.onRetranslate()
            },
            onOpenSettings: onOpenSettings,
            onOpenModelSettings: onOpenModelSettings,
            modelMenuState: { [weak self] in
                self?.modelMenuState()
            },
            onModelChange: { [weak self] modelName in
                self?.onModelChange(modelName)
            },
            onTargetLanguageChange: { [weak self] languageRawValue in
                self?.onTargetLanguageChange(languageRawValue)
            },
            onAppearanceMetricsChange: { [weak self] contentWidth, shadowOutset in
                self?.applyAppearanceMetrics(contentWidth: contentWidth, shadowOutset: shadowOutset)
            },
            onThemeAppearanceChange: { [weak self] appearance in
                self?.applyThemeAppearance(appearance)
            }
        )
        let hostingView = NSHostingView(rootView: view)
        hostingView.translatesAutoresizingMaskIntoConstraints = false
        hostingView.wantsLayer = true
        panel.contentView = hostingView
        self.hostingView = hostingView
    }

    func setupEventMonitoring() {
        cleanupEventMonitoring()

        mouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) {
            [weak self] event in
            let screenPoint = Self.screenLocation(for: event)
            Task { @MainActor [weak self] in
                self?.dismissForOutsideClick(at: screenPoint)
            }
        }

        localMouseMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) {
            [weak self] event in
            let screenPoint = Self.screenLocation(for: event)
            Task { @MainActor [weak self] in
                self?.dismissForOutsideClick(at: screenPoint)
            }
            return event
        }

        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard event.keyCode == 53 else { return event }
            Task { @MainActor [weak self] in
                self?.dismiss(cancelStream: true)
            }
            return nil
        }
    }

    func screenContaining(point: CGPoint) -> NSScreen {
        NSScreen.screens.first { screen in
            screen.frame.contains(point)
        } ?? NSScreen.main ?? NSScreen.screens[0]
    }

    private func initialFrame(
        anchor: CGPoint?,
        size: CGSize
    ) -> CGRect {
        let point = anchor ?? NSEvent.mouseLocation
        let screen = screenContaining(point: point)
        let position =
            UserDefaults.standard.string(forKey: SettingsStore.Keys.resultDisplayPosition)
            ?? SettingsStore.Defaults.resultDisplayPosition

        if position == "Menu bar" {
            return PanelPlacement.menuBarFrame(
                size: size,
                visibleFrame: screen.visibleFrame
            )
        }

        return PanelPlacement.frame(
            near: point,
            size: size,
            visibleFrame: screen.visibleFrame
        )
    }

    private static func screenLocation(for event: NSEvent) -> CGPoint {
        if let window = event.window {
            return window.convertPoint(toScreen: event.locationInWindow)
        }
        return event.locationInWindow
    }

    private func dismissForOutsideClick(at screenPoint: CGPoint) {
        guard let panel else { return }
        guard !panel.frame.contains(screenPoint) else { return }
        guard
            PanelDismissalPolicy.shouldDismissForOutsideClick(
                isPinned: viewModel.isPinned,
                streamingState: viewModel.streamingState
            )
        else {
            return
        }
        dismiss(cancelStream: false)
    }

    func applyAppearanceMetrics(contentWidth: CGFloat, shadowOutset: CGFloat) {
        let previousShadowOutset = appearanceShadowOutset
        appearanceContentWidth = contentWidth
        appearanceShadowOutset = shadowOutset

        guard let panel, visibilityState != .hidden, visibilityState != .hiding else { return }

        let contentHeight = max(1, panel.frame.height - previousShadowOutset * 2)
        let newWidth = appearanceWindowWidth
        let newHeight = windowHeight(forContentHeight: contentHeight)
        let newFrame = CGRect(
            x: panel.frame.midX - newWidth / 2,
            y: panel.frame.maxY - newHeight,
            width: newWidth,
            height: newHeight
        )
        panel.setFrame(newFrame, display: true)
    }

    func applyThemeAppearance(_ appearance: NSAppearance?) {
        panel?.appearance = appearance
    }

    private var appearanceWindowWidth: CGFloat {
        PanelAppearanceSettings.windowWidth(
            contentWidth: appearanceContentWidth,
            shadowOutset: appearanceShadowOutset
        )
    }

    private func refreshAppearanceMetricsFromDefaults() {
        appearanceContentWidth = PanelAppearanceSettings.currentPanelWidth()
        appearanceShadowOutset = PanelAppearanceSettings.currentShadowOutset()
    }

    private func windowHeight(forContentHeight contentHeight: CGFloat) -> CGFloat {
        PanelAppearanceSettings.windowHeight(
            contentHeight: contentHeight,
            shadowOutset: appearanceShadowOutset
        )
    }

    private func contentHeight(forWindowHeight windowHeight: CGFloat) -> CGFloat {
        max(1, windowHeight - appearanceShadowOutset * 2)
    }

    private func panelDidMove() {
        guard let panel, visibilityState != .hidden, visibilityState != .hiding else { return }
        guard !isRestoringMovementFrame else { return }

        if let anchor = activeHeightAnimationAnchor,
            let startHeight = activeHeightAnimationStartHeight,
            abs(panel.frame.minX - anchor.minX) < 0.5,
            abs(panel.frame.maxY - anchor.maxY) < 0.5,
            abs(panel.frame.height - startHeight) >= 0.5
        {
            return
        }

        if let drainAnchor = ignoredHeightAnimationDrainAnchor,
            abs(panel.frame.minX - drainAnchor.minX) < 0.5,
            abs(panel.frame.maxY - drainAnchor.maxY) < 0.5
        {
            return
        }

        beginUserMovementTracking(for: panel)
    }

    private func beginUserMovementTracking(for panel: NSPanel) {
        let currentFrame = panel.frame
        let hadActiveHeightAnimation = activeHeightAnimationTarget != nil || activeHeightAnimationAnchor != nil
        let activeAnimationAnchor = activeHeightAnimationAnchor
        movementFrameAnchor = (currentFrame.minX, currentFrame.maxY)

        movementGeneration += 1
        let generation = movementGeneration
        isUserMovingPanel = true
        heightResizeGeneration += 1
        activeHeightAnimationTarget = nil
        activeHeightAnimationAnchor = nil
        activeHeightAnimationStartHeight = nil
        needsHeightUpdateAfterActiveAnimation = false

        if hadActiveHeightAnimation {
            if let activeAnimationAnchor {
                ignoredHeightAnimationDrainGeneration += 1
                let drainGeneration = ignoredHeightAnimationDrainGeneration
                ignoredHeightAnimationDrainAnchor = activeAnimationAnchor
                Task { @MainActor [weak self] in
                    try? await Task.sleep(for: .milliseconds(220))
                    guard let self,
                        self.ignoredHeightAnimationDrainGeneration == drainGeneration
                    else {
                        return
                    }
                    self.ignoredHeightAnimationDrainAnchor = nil
                }
            }
            panel.setFrame(currentFrame, display: true)
        }

        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(90))
            guard let self,
                self.movementGeneration == generation,
                self.visibilityState != .hidden,
                self.visibilityState != .hiding
            else {
                return
            }
            self.isUserMovingPanel = false
            if self.needsHeightUpdateAfterMovement {
                self.needsHeightUpdateAfterMovement = false
                if let panel = self.panel, let anchor = self.movementFrameAnchor {
                    let restoredFrame = CGRect(
                        x: anchor.minX,
                        y: anchor.maxY - panel.frame.height,
                        width: panel.frame.width,
                        height: panel.frame.height
                    )
                    self.isRestoringMovementFrame = true
                    panel.setFrame(restoredFrame, display: true)
                    self.isRestoringMovementFrame = false
                }
                self.movementFrameAnchor = nil
                self.updateHeight(self.viewModel.contentHeight)
            } else {
                self.movementFrameAnchor = nil
            }
        }
    }

    private func cleanupEventMonitoring() {
        if let mouseMonitor {
            NSEvent.removeMonitor(mouseMonitor)
            self.mouseMonitor = nil
        }
        if let localMouseMonitor {
            NSEvent.removeMonitor(localMouseMonitor)
            self.localMouseMonitor = nil
        }
        if let keyMonitor {
            NSEvent.removeMonitor(keyMonitor)
            self.keyMonitor = nil
        }
    }

    private func cleanupMovementMonitoring() {
        if let moveObserver {
            NotificationCenter.default.removeObserver(moveObserver)
            self.moveObserver = nil
        }
    }

}
