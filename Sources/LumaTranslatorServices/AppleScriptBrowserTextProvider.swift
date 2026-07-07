import Foundation
import LumaTranslatorCore

/// Extracts selected text from browsers using AppleScript.
/// Executes JavaScript `window.getSelection().toString()` in the browser context.
public final class AppleScriptBrowserTextProvider: BrowserTextProvider, @unchecked Sendable {
    private let supportedBrowsers: Set<String> = [
        "com.apple.Safari",
        "com.google.Chrome",
        "com.microsoft.edgemac",
        "com.brave.Browser",
        "com.operasoftware.Opera",
        "com.vivaldi.Vivaldi",
    ]

    public init() {}

    public func canHandle(bundleID: String) -> Bool {
        supportedBrowsers.contains(bundleID)
    }

    public func getSelectedText(bundleID: String) async -> String? {
        let script = appleScript(for: bundleID)
        return await runAppleScript(script)
    }

    // MARK: - Private

    private func appleScript(for bundleID: String) -> String {
        let js = "window.getSelection().toString()"
        switch bundleID {
        case "com.apple.Safari":
            return """
                tell application "Safari"
                    tell front document
                        do JavaScript "\(js)" in current tab of front window
                    end tell
                end tell
                """
        case "com.google.Chrome", "com.brave.Browser", "com.vivaldi.Vivaldi":
            let appName: String
            switch bundleID {
            case "com.google.Chrome": appName = "Google Chrome"
            case "com.brave.Browser": appName = "Brave Browser"
            case "com.vivaldi.Vivaldi": appName = "Vivaldi"
            default: appName = "Google Chrome"
            }
            return """
                tell application "\(appName)"
                    tell front tab of front window
                        execute javascript "\(js)"
                    end tell
                end tell
                """
        case "com.microsoft.edgemac":
            return """
                tell application "Microsoft Edge"
                    tell front tab of front window
                        execute javascript "\(js)"
                    end tell
                end tell
                """
        case "com.operasoftware.Opera":
            return """
                tell application "Opera"
                    tell front tab of front window
                        execute javascript "\(js)"
                    end tell
                end tell
                """
        default:
            return ""
        }
    }

    private func runAppleScript(_ source: String) async -> String? {
        guard !source.isEmpty else { return nil }

        return await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                var error: NSDictionary?
                guard let script = NSAppleScript(source: source) else {
                    continuation.resume(returning: nil)
                    return
                }
                let result = script.executeAndReturnError(&error)
                if error != nil {
                    continuation.resume(returning: nil)
                    return
                }
                let text = result.stringValue?.trimmingCharacters(in: .whitespacesAndNewlines)
                continuation.resume(returning: text?.isEmpty == true ? nil : text)
            }
        }
    }
}
