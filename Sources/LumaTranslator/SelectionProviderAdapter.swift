import AppKit
import LumaSelectionProbeCore
import LumaTranslatorCore

/// Wraps SelectionResolver as a TextCaptureProvider.
public struct SystemSelectionTextCaptureProvider: TextCaptureProvider {
    private let resolver: SelectionResolver

    public init(resolver: SelectionResolver = SelectionResolver()) {
        self.resolver = resolver
    }

    public func captureSelectedText(_ request: TextCaptureRequest) async -> TextCaptureResult {
        let result = await resolver.resolve(
            targetAppPID: request.targetAppPID,
            options: SelectionResolveOptions(allowsClipboardFallback: request.allowsClipboardFallback)
        )
        print(
            "[Selection] success=\(result.success) source=\(result.source.rawValue) textLen=\(result.text?.count ?? 0) app=\(result.appName ?? "nil") error=\(result.errorMessage ?? "none")"
        )

        guard result.success, let text = result.text else {
            return TextCaptureResult.failure(
                reason: Self.failureReason(for: result, request: request),
                sourceAppName: result.appName,
                sourceBundleID: result.bundleID
            )
        }

        return TextCaptureResult.success(
            text: text,
            sourceAppName: result.appName,
            sourceBundleID: result.bundleID,
            source: result.source.rawValue
        )
    }

    private static func failureReason(
        for result: SelectionResult,
        request: TextCaptureRequest
    ) -> TextCaptureFailureReason {
        if result.diagnostics?.failureCategory == .accessibilityPermissionMissing {
            return .accessibilityPermissionMissing
        }

        if request.allowsClipboardFallback {
            return .clipboardFallbackUnavailable
        }

        return .selectionUnavailable
    }
}

/// Compatibility wrapper for older SelectionProvider call sites.
public struct SelectionProviderAdapter: SelectionProvider {
    private let textCaptureProvider: any TextCaptureProvider
    /// PID captured at hotkey time, before our app becomes frontmost.
    public var capturedPID: pid_t?

    public init(resolver: SelectionResolver = SelectionResolver()) {
        self.textCaptureProvider = SystemSelectionTextCaptureProvider(resolver: resolver)
    }

    public init(textCaptureProvider: any TextCaptureProvider) {
        self.textCaptureProvider = textCaptureProvider
    }

    public func resolveSelectedText() async -> SelectedText? {
        let pid = capturedPID
        print("[Selection] Resolving with pid=\(pid ?? 0)")
        let result = await textCaptureProvider.captureSelectedText(
            TextCaptureRequest(
                targetAppPID: pid,
                allowsClipboardFallback: true
            )
        )
        guard let text = result.text else { return nil }
        return SelectedText(
            text: text,
            sourceAppName: result.sourceAppName,
            sourceBundleID: result.sourceBundleID
        )
    }
}
