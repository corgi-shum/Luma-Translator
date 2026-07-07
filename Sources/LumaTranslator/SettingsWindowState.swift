import AppKit
import LumaTranslatorSettings

@MainActor
final class SettingsWindowState: ObservableObject {
    static let shared = SettingsWindowState()

    @Published private(set) var requestedCategory: SettingsCategory = .general

    private var openHandler: ((SettingsCategory) -> Void)?
    private var pendingCategory: SettingsCategory?

    private init() {}

    func setOpenHandler(_ handler: @escaping (SettingsCategory) -> Void) {
        openHandler = handler
        if let pendingCategory {
            self.pendingCategory = nil
            open(category: pendingCategory)
        }
    }

    func open(category: SettingsCategory) {
        requestedCategory = category
        guard let openHandler else {
            pendingCategory = category
            return
        }
        openHandler(category)
    }
}
