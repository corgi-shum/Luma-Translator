import Foundation

public enum SelectionSource: String, Sendable {
    case axSelectedText
    case axSelectedRangeStringForRange
    case axSelectedRangeValue
    case axParameterizedRange
    case axTextMarkerRange
    case axTreeSearch
    case clipboardCopy
    case browserAppleScript
    case none
}

public enum FocusSource: String, Sendable {
    case systemWide = "system-wide"
    case appLevel = "app-level"
    case windowLevel = "window-level"
    case mainWindow = "main-window"
    case visibleWindow = "visible-window"
    case treeSearch = "tree-search"
}

public struct SelectionResult: Sendable {
    public let text: String?
    public let source: SelectionSource
    public let success: Bool
    public let errorMessage: String?
    public let appName: String?
    public let bundleID: String?
    public let role: String?
    public let subrole: String?
    public let focusedElementAttributes: [String]
    public let parameterizedAttributes: [String]
    public let focusSource: FocusSource?
    public let durationMs: Double
    public let diagnostics: SelectionDiagnostics?

    public static func success(
        text: String,
        source: SelectionSource,
        appName: String?,
        bundleID: String?,
        role: String?,
        subrole: String?,
        focusedElementAttributes: [String],
        parameterizedAttributes: [String],
        focusSource: FocusSource? = nil,
        durationMs: Double,
        diagnostics: SelectionDiagnostics? = nil
    ) -> SelectionResult {
        SelectionResult(
            text: text,
            source: source,
            success: true,
            errorMessage: nil,
            appName: appName,
            bundleID: bundleID,
            role: role,
            subrole: subrole,
            focusedElementAttributes: focusedElementAttributes,
            parameterizedAttributes: parameterizedAttributes,
            focusSource: focusSource,
            durationMs: durationMs,
            diagnostics: diagnostics
        )
    }

    public static func failure(
        source: SelectionSource,
        message: String,
        appName: String?,
        bundleID: String?,
        role: String? = nil,
        subrole: String? = nil,
        focusedElementAttributes: [String] = [],
        parameterizedAttributes: [String] = [],
        focusSource: FocusSource? = nil,
        durationMs: Double,
        diagnostics: SelectionDiagnostics? = nil
    ) -> SelectionResult {
        SelectionResult(
            text: nil,
            source: source,
            success: false,
            errorMessage: message,
            appName: appName,
            bundleID: bundleID,
            role: role,
            subrole: subrole,
            focusedElementAttributes: focusedElementAttributes,
            parameterizedAttributes: parameterizedAttributes,
            focusSource: focusSource,
            durationMs: durationMs,
            diagnostics: diagnostics
        )
    }

    public var debugLogLine: String {
        let attrs = focusedElementAttributes.isEmpty ? "(none)" : focusedElementAttributes.joined(separator: ", ")
        let paramAttrs = parameterizedAttributes.isEmpty ? "(none)" : parameterizedAttributes.joined(separator: ", ")
        let error = errorMessage ?? "(null)"
        let textLen = text?.count ?? 0
        let focus = focusSource?.rawValue ?? "(null)"
        let diagnosticsText = diagnostics?.debugSummary ?? "diagnostics[(none)]"
        return
            "[SelectionProbe] appName=\(appName ?? "(null)") bundleID=\(bundleID ?? "(null)") focusSource=\(focus) role=\(role ?? "(null)") subrole=\(subrole ?? "(null)") source=\(source.rawValue) textLength=\(textLen) durationMs=\(String(format: "%.1f", durationMs))ms attributes=[\(attrs)] paramAttrs=[\(paramAttrs)] error=\(error) \(diagnosticsText)"
    }
}
