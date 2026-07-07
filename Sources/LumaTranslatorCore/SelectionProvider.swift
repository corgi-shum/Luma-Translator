import Foundation

/// Lightweight selected text result for the translation pipeline.
public struct SelectedText: Sendable {
    public let text: String
    public let sourceAppName: String?
    public let sourceBundleID: String?

    public init(text: String, sourceAppName: String?, sourceBundleID: String?) {
        self.text = text
        self.sourceAppName = sourceAppName
        self.sourceBundleID = sourceBundleID
    }
}

/// Protocol for obtaining the currently selected text from any application.
public protocol SelectionProvider: Sendable {
    /// Resolves the currently selected text.
    /// - Returns: The selected text, or nil if resolution failed.
    func resolveSelectedText() async -> SelectedText?
}
