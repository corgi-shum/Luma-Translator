import AppKit
import ApplicationServices
import Foundation

public struct FocusRoot {
    public let element: AXUIElement
    public let source: FocusSource
    public let diagnosticSource: RootDiagnosticSource
}

public final class FocusResolver {
    public init() {}

    public func roots(targetAppPID: pid_t?) -> [FocusRoot] {
        let systemWide = AXUIElementCreateSystemWide()
        var roots: [FocusRoot] = []
        var seen = Set<CFHashableAXUIElement>()

        func append(_ element: AXUIElement?, source: FocusSource, diagnosticSource: RootDiagnosticSource) {
            guard let element else { return }
            let identity = CFHashableAXUIElement(element)
            guard !seen.contains(identity) else { return }
            seen.insert(identity)
            roots.append(FocusRoot(element: element, source: source, diagnosticSource: diagnosticSource))
        }

        let appElement: AXUIElement?
        if let targetAppPID {
            appElement = AXUIElementCreateApplication(targetAppPID)
            append(
                appElement.flatMap { AXHelpers.copyElement($0, attribute: kAXFocusedUIElementAttribute as String) },
                source: .appLevel,
                diagnosticSource: .appFocusedElement
            )
        } else {
            append(
                AXHelpers.copyElement(systemWide, attribute: kAXFocusedUIElementAttribute as String),
                source: .systemWide,
                diagnosticSource: .systemWideFocusedElement
            )
            appElement = AXHelpers.copyElement(systemWide, attribute: kAXFocusedApplicationAttribute as String)
        }

        guard let appElement else { return roots }

        append(
            AXHelpers.copyElement(appElement, attribute: kAXFocusedUIElementAttribute as String),
            source: .appLevel,
            diagnosticSource: .appFocusedElement
        )
        append(
            AXHelpers.copyElement(appElement, attribute: kAXFocusedWindowAttribute as String),
            source: .windowLevel,
            diagnosticSource: .focusedWindow
        )
        append(
            AXHelpers.copyElement(appElement, attribute: kAXMainWindowAttribute as String),
            source: .mainWindow,
            diagnosticSource: .mainWindow
        )

        for window in AXHelpers.copyWindows(appElement) where AXHelpers.isVisible(window) {
            append(window, source: .visibleWindow, diagnosticSource: .visibleWindow)
        }

        return roots
    }
}
