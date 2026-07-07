import Foundation

public enum AppOperationErrorSeverity: String, Sendable, Equatable {
    case info
    case warning
}

public enum AppOperationErrorAction: String, Sendable, Equatable {
    case openModelSettings
    case openAccessibilitySettings
}

public struct AppOperationErrorPresentation: Sendable, Equatable {
    public let titleKey: String
    public let messageKey: String
    public let symbolName: String
    public let severity: AppOperationErrorSeverity
    public let action: AppOperationErrorAction?
    public let autoDismissSeconds: TimeInterval

    public init(
        titleKey: String,
        messageKey: String,
        symbolName: String,
        severity: AppOperationErrorSeverity,
        action: AppOperationErrorAction?,
        autoDismissSeconds: TimeInterval
    ) {
        self.titleKey = titleKey
        self.messageKey = messageKey
        self.symbolName = symbolName
        self.severity = severity
        self.action = action
        self.autoDismissSeconds = autoDismissSeconds
    }
}

public extension AppOperationErrorPresentation {
    static let accessibilityPermissionMissing = AppOperationErrorPresentation(
        titleKey: "operationError.accessibility.title",
        messageKey: "operationError.accessibility.message",
        symbolName: "exclamationmark.triangle.fill",
        severity: .warning,
        action: .openAccessibilitySettings,
        autoDismissSeconds: 0
    )

    static let noSelection = AppOperationErrorPresentation(
        titleKey: "operationError.noSelection.title",
        messageKey: "operationError.noSelection.message",
        symbolName: "info.circle.fill",
        severity: .info,
        action: nil,
        autoDismissSeconds: 4
    )

    static let clipboardFallbackUnavailable = AppOperationErrorPresentation(
        titleKey: "operationError.clipboardFallback.title",
        messageKey: "operationError.clipboardFallback.message",
        symbolName: "doc.on.clipboard.fill",
        severity: .info,
        action: nil,
        autoDismissSeconds: 4
    )

    static let modelSettingsIncomplete = AppOperationErrorPresentation(
        titleKey: "operationError.modelSettings.title",
        messageKey: "operationError.modelSettings.message",
        symbolName: "key.fill",
        severity: .warning,
        action: .openModelSettings,
        autoDismissSeconds: 8
    )
}
