import Foundation

public enum TextCaptureFailureReason: String, Sendable, Equatable {
    case accessibilityPermissionMissing
    case selectionUnavailable
    case clipboardFallbackUnavailable
}

public struct TextCaptureRequest: Sendable, Equatable {
    public let targetAppPID: pid_t?
    public let allowsClipboardFallback: Bool

    public init(targetAppPID: pid_t?, allowsClipboardFallback: Bool) {
        self.targetAppPID = targetAppPID
        self.allowsClipboardFallback = allowsClipboardFallback
    }
}

public struct TextCaptureResult: Sendable, Equatable {
    public let text: String?
    public let sourceAppName: String?
    public let sourceBundleID: String?
    public let source: String
    public let failureReason: TextCaptureFailureReason?

    public static func success(
        text: String,
        sourceAppName: String?,
        sourceBundleID: String?,
        source: String
    ) -> TextCaptureResult {
        TextCaptureResult(
            text: text,
            sourceAppName: sourceAppName,
            sourceBundleID: sourceBundleID,
            source: source,
            failureReason: nil
        )
    }

    public static func failure(
        reason: TextCaptureFailureReason,
        sourceAppName: String?,
        sourceBundleID: String?
    ) -> TextCaptureResult {
        TextCaptureResult(
            text: nil,
            sourceAppName: sourceAppName,
            sourceBundleID: sourceBundleID,
            source: "none",
            failureReason: reason
        )
    }
}

public protocol TextCaptureProvider: Sendable {
    func captureSelectedText(_ request: TextCaptureRequest) async -> TextCaptureResult
}
