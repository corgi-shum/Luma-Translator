import Cocoa
@preconcurrency import ApplicationServices

public final class PermissionManager {
    public static func check() -> Bool {
        AXIsProcessTrusted()
    }

    public static func requestPermission() {
        nonisolated(unsafe) let promptKey = kAXTrustedCheckOptionPrompt.takeUnretainedValue()
        let options = [promptKey: true] as CFDictionary
        AXIsProcessTrustedWithOptions(options)
    }

    static func openSystemSettings(using opener: (URL) -> Bool) -> Bool {
        let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!
        return opener(url)
    }

    @discardableResult
    public static func openSystemSettings() -> Bool {
        openSystemSettings(using: NSWorkspace.shared.open)
    }
}
