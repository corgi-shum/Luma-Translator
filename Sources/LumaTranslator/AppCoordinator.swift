import AppKit
import LumaTranslatorCore
import LumaTranslatorServices

@MainActor
public protocol ShortcutHandling: AnyObject {
    func setHandler(for slot: ShortcutManager.ShortcutSlot, action: @escaping () -> Void)
    func activateGlobalMonitors()
    func deactivateGlobalMonitors()
}

@MainActor
public protocol IgnoredAppChecking: AnyObject {
    func isIgnored(bundleID: String) -> Bool
}

extension ShortcutManager: ShortcutHandling {}
extension IgnoredAppsManager: IgnoredAppChecking {}

public struct FrontmostApplicationSnapshot {
    public let processIdentifier: pid_t
    public let bundleIdentifier: String?

    public init(processIdentifier: pid_t, bundleIdentifier: String?) {
        self.processIdentifier = processIdentifier
        self.bundleIdentifier = bundleIdentifier
    }
}

/// Wires selection → translation → panel display.
@MainActor
public final class AppCoordinator {
    private let captureWorkflow: CaptureWorkflow
    private let translationSessionCoordinator: TranslationSessionCoordinator
    private let panel: any TranslationPanelProtocol
    private let shortcutManager: any ShortcutHandling
    private let ignoredAppsManager: any IgnoredAppChecking
    private let operationErrorPresenter: any OperationErrorPresenting
    private let frontmostApplication: @MainActor () -> FrontmostApplicationSnapshot?

    public init(
        captureWorkflow: CaptureWorkflow,
        translationSessionCoordinator: TranslationSessionCoordinator,
        panel: any TranslationPanelProtocol,
        shortcutManager: any ShortcutHandling,
        ignoredAppsManager: any IgnoredAppChecking,
        operationErrorPresenter: any OperationErrorPresenting = NoOpOperationErrorPresenter(),
        frontmostApplication: @escaping @MainActor () -> FrontmostApplicationSnapshot? = AppCoordinator
            .currentFrontmostApplication
    ) {
        self.captureWorkflow = captureWorkflow
        self.translationSessionCoordinator = translationSessionCoordinator
        self.panel = panel
        self.shortcutManager = shortcutManager
        self.ignoredAppsManager = ignoredAppsManager
        self.operationErrorPresenter = operationErrorPresenter
        self.frontmostApplication = frontmostApplication
    }

    public func start() {
        shortcutManager.setHandler(for: .globalTranslate) { [weak self] in
            self?.handleTranslateShortcut()
        }
        shortcutManager.setHandler(for: .showHide) { [weak self] in
            self?.panel.hide()
        }
        shortcutManager.setHandler(for: .retranslate) { [weak self] in
            self?.panel.retranslateCurrentSession()
        }
        shortcutManager.activateGlobalMonitors()
    }

    public func stop() {
        shortcutManager.deactivateGlobalMonitors()
    }

    private func handleTranslateShortcut() {
        // Capture the frontmost app's PID BEFORE our app steals focus
        let capturedApp = frontmostApplication()
        let capturedPID = capturedApp?.processIdentifier
        print("[Coordinator] Captured frontmost PID: \(capturedPID ?? 0)")

        if let bundleID = capturedApp?.bundleIdentifier,
            ignoredAppsManager.isIgnored(bundleID: bundleID)
        {
            print("[Coordinator] Ignored app: \(bundleID)")
            return
        }

        Task {
            await translateSelectedText(targetAppPID: capturedPID, userTriggered: true)
        }
    }

    private func translateSelectedText(targetAppPID: pid_t?, userTriggered: Bool) async {
        switch await captureWorkflow.capture(
            targetAppPID: targetAppPID,
            userTriggered: userTriggered
        ) {
        case .captured(let result):
            translationSessionCoordinator.start(captured: result)
        case .failed(let reason):
            showOperationError(for: reason)
            print("[Coordinator] No text selected")
        case .cancelled:
            break
        case .invalidResult:
            print("[Coordinator] Text capture provider returned an invalid result")
        }
    }

    private func showOperationError(for reason: TextCaptureFailureReason) {
        switch reason {
        case .accessibilityPermissionMissing:
            operationErrorPresenter.showOperationError(.accessibilityPermissionMissing)
        case .selectionUnavailable:
            operationErrorPresenter.showOperationError(.noSelection)
        case .clipboardFallbackUnavailable:
            operationErrorPresenter.showOperationError(.clipboardFallbackUnavailable)
        }
    }

    public static func currentFrontmostApplication() -> FrontmostApplicationSnapshot? {
        guard let application = NSWorkspace.shared.frontmostApplication else {
            return nil
        }
        return FrontmostApplicationSnapshot(
            processIdentifier: application.processIdentifier,
            bundleIdentifier: application.bundleIdentifier
        )
    }
}
