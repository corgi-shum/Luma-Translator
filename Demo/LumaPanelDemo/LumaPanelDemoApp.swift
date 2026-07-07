import AppKit
import SwiftUI

@main
struct LumaPanelDemoApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        MenuBarExtra("Translator Panel", systemImage: "text.bubble") {
            Button("Show Mock Translation") {
                appDelegate.showMockTranslation()
            }

            Divider()

            Button("Quit") {
                NSApplication.shared.terminate(nil)
            }
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var coordinator: LumaPanelDemoCoordinator?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        coordinator = LumaPanelDemoCoordinator()
    }

    @MainActor
    func showMockTranslation() {
        coordinator?.showMockTranslation()
    }
}
