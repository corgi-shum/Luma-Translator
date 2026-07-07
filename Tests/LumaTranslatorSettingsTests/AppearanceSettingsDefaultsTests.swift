import LumaTranslatorCore
import XCTest
@testable import LumaTranslatorSettings

final class AppearanceSettingsDefaultsTests: XCTestCase {
    private var suiteName: String!
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        suiteName = "AppearanceSettingsDefaultsTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)!
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        suiteName = nil
        super.tearDown()
    }

    func testResetRestoresAllAppearanceDefaults() {
        defaults.set("Dark", forKey: SettingsStore.Keys.appearanceTheme)
        defaults.set("Monospace", forKey: SettingsStore.Keys.appearanceFontFamily)
        defaults.set(24.0, forKey: SettingsStore.Keys.appearanceFontSize)
        defaults.set(12.0, forKey: SettingsStore.Keys.appearanceLineSpacing)
        defaults.set("Sidebar", forKey: SettingsStore.Keys.appearanceGlassMaterial)
        defaults.set(0.1, forKey: SettingsStore.Keys.appearanceGlassOpacity)
        defaults.set("Wide", forKey: SettingsStore.Keys.appearancePanelWidth)
        defaults.set(28.0, forKey: SettingsStore.Keys.appearanceCornerRadius)
        defaults.set(1.0, forKey: SettingsStore.Keys.appearanceShadowIntensity)

        AppearanceSettingsDefaults.reset(in: defaults)

        XCTAssertEqual(
            defaults.string(forKey: SettingsStore.Keys.appearanceTheme), SettingsStore.Defaults.appearanceTheme)
        XCTAssertEqual(
            defaults.string(forKey: SettingsStore.Keys.appearanceFontFamily),
            SettingsStore.Defaults.appearanceFontFamily)
        XCTAssertEqual(
            defaults.double(forKey: SettingsStore.Keys.appearanceFontSize), SettingsStore.Defaults.appearanceFontSize)
        XCTAssertEqual(
            defaults.double(forKey: SettingsStore.Keys.appearanceLineSpacing),
            SettingsStore.Defaults.appearanceLineSpacing)
        XCTAssertEqual(
            defaults.string(forKey: SettingsStore.Keys.appearanceGlassMaterial),
            SettingsStore.Defaults.appearanceGlassMaterial)
        XCTAssertEqual(
            defaults.double(forKey: SettingsStore.Keys.appearanceGlassOpacity),
            SettingsStore.Defaults.appearanceGlassOpacity)
        XCTAssertEqual(
            defaults.string(forKey: SettingsStore.Keys.appearancePanelWidth),
            SettingsStore.Defaults.appearancePanelWidth)
        XCTAssertEqual(
            defaults.double(forKey: SettingsStore.Keys.appearanceCornerRadius),
            SettingsStore.Defaults.appearanceCornerRadius)
        XCTAssertEqual(
            defaults.double(forKey: SettingsStore.Keys.appearanceShadowIntensity),
            SettingsStore.Defaults.appearanceShadowIntensity)
    }
}
