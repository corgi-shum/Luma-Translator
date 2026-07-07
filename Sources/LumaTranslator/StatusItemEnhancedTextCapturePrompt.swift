import AppKit
import SwiftUI
import LumaTranslatorAppCore

@MainActor
final class StatusItemEnhancedTextCapturePrompt: NSObject, EnhancedTextCapturePrompting, NSPopoverDelegate {
    private weak var anchorButton: NSStatusBarButton?
    private var popover: NSPopover?
    private var continuation: CheckedContinuation<EnhancedTextCapturePromptDecision, Never>?
    private var isResolving = false
    var onWillShow: (() -> Void)?

    func setAnchorButton(_ button: NSStatusBarButton?) {
        anchorButton = button
    }

    func promptToEnableEnhancedTextCapture() async -> EnhancedTextCapturePromptDecision {
        dismissPrompt(as: .cancelled)
        onWillShow?()

        return await withCheckedContinuation { continuation in
            self.continuation = continuation
            showPopover()
        }
    }

    func dismissPrompt(as decision: EnhancedTextCapturePromptDecision = .decline) {
        guard continuation != nil || popover != nil else {
            return
        }

        resolve(decision)
    }

    private func showPopover() {
        let popover = NSPopover()
        popover.behavior = .transient
        popover.animates = true
        popover.delegate = self
        popover.contentSize = NSSize(width: 336, height: 176)
        popover.contentViewController = NSHostingController(
            rootView: EnhancedTextCapturePromptPopoverView(
                copy: EnhancedTextCapturePromptCopy(),
                onEnableAndRetry: { [weak self] in
                    self?.dismissPrompt(as: .enableAndRetry)
                },
                onDecline: { [weak self] in
                    self?.dismissPrompt(as: .decline)
                }
            )
        )

        self.popover = popover

        if let anchorButton {
            popover.show(relativeTo: anchorButton.bounds, of: anchorButton, preferredEdge: .minY)
        } else {
            resolve(.cancelled)
        }
    }

    nonisolated func popoverDidClose(_ notification: Notification) {
        Task { @MainActor [weak self] in
            self?.dismissPrompt(as: .cancelled)
        }
    }

    private func resolve(_ decision: EnhancedTextCapturePromptDecision) {
        guard !isResolving else {
            return
        }

        isResolving = true
        let pendingContinuation = continuation
        continuation = nil

        let currentPopover = popover
        popover = nil
        currentPopover?.delegate = nil
        currentPopover?.performClose(nil)

        pendingContinuation?.resume(returning: decision)
        isResolving = false
    }
}
