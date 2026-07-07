import AppKit
import LumaTranslatorCore
import LumaTranslatorSettings

@MainActor
final class StatusItemController: NSObject, NSMenuDelegate {
    private let statusItem: NSStatusItem
    private let errorPresenter: StatusItemErrorPresenter
    private let enhancedTextCapturePrompt: StatusItemEnhancedTextCapturePrompt
    private let languageManager: LanguageManager
    private let openSettings: (SettingsCategory) -> Void
    private let quit: () -> Void
    private var settingsMenuItem: NSMenuItem?
    private var quitMenuItem: NSMenuItem?

    init(
        languageManager: LanguageManager,
        errorPresenter: StatusItemErrorPresenter,
        enhancedTextCapturePrompt: StatusItemEnhancedTextCapturePrompt,
        openSettings: @escaping (SettingsCategory) -> Void,
        quit: @escaping () -> Void
    ) {
        self.languageManager = languageManager
        self.errorPresenter = errorPresenter
        self.enhancedTextCapturePrompt = enhancedTextCapturePrompt
        self.openSettings = openSettings
        self.quit = quit
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        super.init()

        configureButton()
        configureMenu()
        errorPresenter.setAnchorButton(statusItem.button)
        enhancedTextCapturePrompt.setAnchorButton(statusItem.button)
    }

    func showError(_ error: AppOperationErrorPresentation) {
        errorPresenter.showOperationError(error)
    }

    func menuWillOpen(_ menu: NSMenu) {
        updateMenuTitles()
        enhancedTextCapturePrompt.dismissPrompt(as: .cancelled)
        errorPresenter.dismissOperationError()
    }

    private func configureButton() {
        guard let button = statusItem.button else {
            return
        }

        button.image = Self.menuBarIcon()
        button.toolTip = "Translator"
    }

    private func configureMenu() {
        let menu = NSMenu()
        menu.delegate = self

        let settingsItem = NSMenuItem(
            title: AppLocalization.string("menu.settings", languageManager: languageManager),
            action: #selector(openSettingsItem),
            keyEquivalent: ","
        )
        settingsItem.target = self
        settingsMenuItem = settingsItem
        menu.addItem(settingsItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(
            title: AppLocalization.string("menu.quit", languageManager: languageManager),
            action: #selector(quitItem),
            keyEquivalent: "q"
        )
        quitItem.target = self
        quitMenuItem = quitItem
        menu.addItem(quitItem)

        statusItem.menu = menu
    }

    private func updateMenuTitles() {
        settingsMenuItem?.title = AppLocalization.string("menu.settings", languageManager: languageManager)
        quitMenuItem?.title = AppLocalization.string("menu.quit", languageManager: languageManager)
    }

    @objc
    private func openSettingsItem() {
        openSettings(.general)
    }

    @objc
    private func quitItem() {
        quit()
    }

    private static func menuBarIcon() -> NSImage? {
        guard let imageURL = Bundle.module.url(forResource: "MenuBarIcon", withExtension: "svg"),
            let image = NSImage(contentsOf: imageURL)
        else {
            return nil
        }

        image.size = NSSize(width: 18, height: 18)
        image.isTemplate = true
        image.accessibilityDescription = "Translator"
        return image
    }
}
