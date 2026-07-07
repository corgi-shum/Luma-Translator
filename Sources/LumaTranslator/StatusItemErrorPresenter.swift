import AppKit
import SwiftUI
import LumaTranslatorAppCore
import LumaTranslatorCore
import LumaTranslatorSettings

@MainActor
final class StatusItemErrorPresenter: OperationErrorPresenting {
    private let languageManager: LanguageManager
    private let openSettings: (SettingsCategory) -> Void
    private weak var anchorButton: NSStatusBarButton?
    private var popover: NSPopover?
    private var dismissTask: Task<Void, Never>?
    var onWillShow: (() -> Void)?

    init(
        languageManager: LanguageManager,
        openSettings: @escaping (SettingsCategory) -> Void
    ) {
        self.languageManager = languageManager
        self.openSettings = openSettings
    }

    func setAnchorButton(_ button: NSStatusBarButton?) {
        anchorButton = button
    }

    func showOperationError(_ error: AppOperationErrorPresentation) {
        onWillShow?()
        dismissOperationError()

        let popover = NSPopover()
        popover.behavior = .transient
        popover.animates = true
        popover.contentSize = NSSize(width: error.action == nil ? 272 : 304, height: error.action == nil ? 112 : 142)
        popover.contentViewController = NSHostingController(
            rootView: OperationErrorPopoverView(
                error: error,
                languageManager: languageManager,
                onAction: { [weak self] action in
                    self?.perform(action)
                },
                onClose: { [weak self] in
                    self?.dismissOperationError()
                }
            )
        )

        self.popover = popover

        if let anchorButton {
            popover.show(relativeTo: anchorButton.bounds, of: anchorButton, preferredEdge: .minY)
        }

        scheduleDismiss(after: error.autoDismissSeconds)
    }

    func dismissOperationError() {
        dismissTask?.cancel()
        dismissTask = nil
        popover?.performClose(nil)
        popover = nil
    }

    private func scheduleDismiss(after seconds: TimeInterval) {
        guard seconds > 0 else {
            return
        }

        dismissTask = Task { [weak self] in
            let nanoseconds = UInt64(seconds * 1_000_000_000)
            try? await Task.sleep(nanoseconds: nanoseconds)
            guard !Task.isCancelled else {
                return
            }
            self?.dismissOperationError()
        }
    }

    private func perform(_ action: AppOperationErrorAction) {
        dismissOperationError()

        switch action {
        case .openAccessibilitySettings:
            if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
                NSWorkspace.shared.open(url)
            }
        case .openModelSettings:
            openSettings(.models)
        }
    }
}
