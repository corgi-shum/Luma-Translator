import XCTest
@testable import LumaTranslatorCore

final class LanguageManagerTests: XCTestCase {
    private var suiteName: String!
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        suiteName = "LanguageManagerTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        suiteName = nil
        super.tearDown()
    }

    @MainActor
    func testInitialLanguageUsesStoredPreference() {
        defaults.set("zh-Hans", forKey: SettingsStore.Keys.appLanguage)

        let manager = LanguageManager(defaults: defaults)

        XCTAssertEqual(manager.appLanguage, "zh-Hans")
    }

    @MainActor
    func testSetLanguageUpdatesStateAndPersistsPreference() {
        let manager = LanguageManager(defaults: defaults)

        manager.setLanguage("en")

        XCTAssertEqual(manager.appLanguage, "en")
        XCTAssertEqual(defaults.string(forKey: SettingsStore.Keys.appLanguage), "en")
    }

    @MainActor
    func testEmptyLanguageUsesProvidedModuleBundle() {
        let manager = LanguageManager(defaults: defaults)

        XCTAssertIdentical(manager.localizedBundle(for: .module), Bundle.module)
    }

    @MainActor
    func testKnownLanguageUsesLocalizedSubBundle() {
        let manager = LanguageManager(defaults: defaults)

        manager.setLanguage("zh-Hans")
        let bundle = manager.localizedBundle(for: .module)

        XCTAssertNotIdentical(bundle, Bundle.module)
        XCTAssertEqual(bundle.localizedString(forKey: "category.general", value: nil, table: nil), "通用")
    }
}
