import XCTest
@testable import LumaTranslatorServices
import LumaTranslatorCore

final class UserDefaultsAppPreferencesTests: XCTestCase {
    private var suiteName: String!
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        suiteName = "UserDefaultsAppPreferencesTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        suiteName = nil
        super.tearDown()
    }

    func testEmptyStoreUsesDeclaredDefaults() {
        let preferences = UserDefaultsAppPreferences(defaults: defaults)

        XCTAssertEqual(
            preferences.captureSnapshot(),
            CapturePreferencesSnapshot(enhancedTextCapture: false)
        )
        XCTAssertEqual(
            preferences.translationSnapshot(),
            TranslationPreferencesSnapshot(
                sourceLanguage: "Auto Detect",
                primaryTargetLanguage: "Chinese",
                secondaryTargetLanguage: "English",
                modelName: "gpt-4.1",
                preserveTerms: true,
                systemPrompt: SettingsStore.Defaults.translationSystemPrompt
            )
        )
        XCTAssertEqual(
            preferences.panelSnapshot(),
            PanelPreferencesSnapshot(automaticallyCopyTranslation: false)
        )
    }

    func testSnapshotsUseStoredValuesIncludingExplicitFalse() {
        defaults.set(true, forKey: SettingsStore.Keys.enhancedTextCapture)
        defaults.set("Stored Source", forKey: SettingsStore.Keys.sourceLanguage)
        defaults.set("Stored Primary", forKey: SettingsStore.Keys.primaryTargetLanguage)
        defaults.set("Stored Secondary", forKey: SettingsStore.Keys.secondaryTargetLanguage)
        defaults.set("stored-model", forKey: SettingsStore.Keys.modelName)
        defaults.set(false, forKey: SettingsStore.Keys.preserveTerms)
        defaults.set("Stored system prompt", forKey: SettingsStore.Keys.translationSystemPrompt)
        defaults.set(true, forKey: SettingsStore.Keys.automaticallyCopyTranslation)
        let preferences = UserDefaultsAppPreferences(defaults: defaults)

        XCTAssertEqual(
            preferences.captureSnapshot(),
            CapturePreferencesSnapshot(enhancedTextCapture: true)
        )
        XCTAssertEqual(
            preferences.translationSnapshot(),
            TranslationPreferencesSnapshot(
                sourceLanguage: "Stored Source",
                primaryTargetLanguage: "Stored Primary",
                secondaryTargetLanguage: "Stored Secondary",
                modelName: "stored-model",
                preserveTerms: false,
                systemPrompt: "Stored system prompt"
            )
        )
        XCTAssertEqual(
            preferences.panelSnapshot(),
            PanelPreferencesSnapshot(automaticallyCopyTranslation: true)
        )
    }

    func testSetEnhancedTextCaptureWritesExistingSettingsKey() {
        let preferences = UserDefaultsAppPreferences(defaults: defaults)

        preferences.setEnhancedTextCapture(true)

        XCTAssertEqual(
            defaults.object(forKey: SettingsStore.Keys.enhancedTextCapture) as? Bool,
            true
        )
    }

    func testSetPrimaryTargetLanguageWritesExistingSettingsKey() {
        let preferences = UserDefaultsAppPreferences(defaults: defaults)

        preferences.setPrimaryTargetLanguage("Japanese")

        XCTAssertEqual(
            defaults.string(forKey: SettingsStore.Keys.primaryTargetLanguage),
            "Japanese"
        )
    }
}
