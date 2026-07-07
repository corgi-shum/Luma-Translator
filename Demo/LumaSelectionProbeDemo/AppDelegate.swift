import Cocoa
import LumaSelectionProbeCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {

    private let hotkeyManager = HotkeyManager()
    private let resolver = SelectionResolver()

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Register global hotkey
        hotkeyManager.register()
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(hotkeyFired),
            name: .hotkeyPressed,
            object: nil
        )

        // Setup status bar menu
        setupStatusBar()

        // Check permission (don't block)
        if !PermissionManager.check() {
            MockPanelController.shared.showPermissionRequired()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        hotkeyManager.unregister()
    }

    @objc private func hotkeyFired() {
        let targetPID = NSWorkspace.shared.frontmostApplication?.processIdentifier
        Task {
            try? await Task.sleep(nanoseconds: 100_000_000)
            let result = await self.resolver.resolve(targetAppPID: targetPID)
            MockPanelController.shared.show(result: result)
        }
    }

    private func setupStatusBar() {
        let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)

        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "text.magnifyingglass", accessibilityDescription: "SelectionProbe")
        }

        let menu = NSMenu()

        let titleItem = NSMenuItem(title: "SelectionProbe", action: nil, keyEquivalent: "")
        titleItem.isEnabled = false
        menu.addItem(titleItem)

        menu.addItem(NSMenuItem.separator())

        let quitItem = NSMenuItem(title: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        menu.addItem(quitItem)

        statusItem.menu = menu
    }
}
