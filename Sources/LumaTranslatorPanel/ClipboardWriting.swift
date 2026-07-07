import AppKit

@MainActor
public protocol ClipboardWriting: AnyObject {
    func write(_ text: String)
}

@MainActor
public final class SystemClipboardWriter: ClipboardWriting {
    public init() {}

    public func write(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }
}
