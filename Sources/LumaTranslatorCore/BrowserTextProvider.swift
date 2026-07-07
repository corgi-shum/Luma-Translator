import Foundation

/// Provides selected text from browser applications via non-AX methods (e.g., AppleScript).
/// Injected into SelectionResolver to supplement AX-based extraction for browsers.
public protocol BrowserTextProvider: Sendable {
    /// Returns true if this provider can handle the given application.
    func canHandle(bundleID: String) -> Bool

    /// Attempts to retrieve the currently selected text from the specified browser.
    /// Returns nil if extraction fails.
    func getSelectedText(bundleID: String) async -> String?
}
