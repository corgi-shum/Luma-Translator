import XCTest
@testable import LumaTranslatorCore

final class SettingsStoreCoreTests: XCTestCase {
    func testGeneralStorageKeysAreStable() {
        XCTAssertEqual(SettingsStore.Keys.afterTranslationBehavior, "general.afterTranslationBehavior")
        XCTAssertEqual(SettingsStore.Keys.appLanguage, "general.appLanguage")
    }

    func testModelStorageKeysAreStable() {
        XCTAssertEqual(SettingsStore.Keys.modelProvider, "models.provider")
        XCTAssertEqual(SettingsStore.Keys.modelName, "models.modelName")
        XCTAssertEqual(SettingsStore.Keys.apiKey, "models.apiKey")
    }

    func testDefaultsMatchFirstVersionSpec() {
        XCTAssertEqual(SettingsStore.Defaults.modelProvider, "OpenAI")
        XCTAssertEqual(SettingsStore.Defaults.modelName, "gpt-4.1")
        XCTAssertEqual(SettingsStore.Defaults.appLanguage, "")
        XCTAssertEqual(
            SettingsStore.Defaults.translationSystemPrompt,
            "You are a professional translator. Translate the user's text accurately and naturally."
        )
    }

    func testRemovedSettingsAreNotDeclaredInSettingsStoreSource() throws {
        let repositoryRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let settingsStoreURL = repositoryRoot
            .appendingPathComponent("Sources/LumaTranslatorCore/SettingsStore.swift")
        let settingsStoreSource = try String(contentsOf: settingsStoreURL, encoding: .utf8)
        let removedIdentifiers = [
            "launchAtLogin",
            "menuBarIcon",
            "defaultTargetLanguage",
            "confirmBeforeSending",
            "sensitiveContentWarning",
        ]

        for identifier in removedIdentifiers {
            XCTAssertFalse(
                settingsStoreSource.contains(identifier),
                "\(identifier) must remain removed from SettingsStore.swift"
            )
        }
    }

    func testSelectionStorageKeysAreStable() {
        XCTAssertEqual(SettingsStore.Keys.enhancedTextCapture, "selection.enhancedTextCapture")
    }

    func testSelectionDefaultsMatchPrivacySpec() {
        XCTAssertFalse(SettingsStore.Defaults.enhancedTextCapture)
    }

    func testTranslationStorageKeysAreStable() {
        XCTAssertEqual(SettingsStore.Keys.resultDisplayPosition, "translation.resultDisplayPosition")
        XCTAssertEqual(SettingsStore.Keys.showOriginalText, "translation.showOriginalText")
        XCTAssertEqual(SettingsStore.Keys.automaticallyCopyTranslation, "translation.automaticallyCopyTranslation")
        XCTAssertEqual(SettingsStore.Keys.translationSystemPrompt, "translation.systemPrompt")
    }

    func testAppearanceStorageKeysAreStable() {
        XCTAssertEqual(SettingsStore.Keys.appearanceTheme, "appearance.theme")
        XCTAssertEqual(SettingsStore.Keys.appearanceFontFamily, "appearance.fontFamily")
        XCTAssertEqual(SettingsStore.Keys.appearanceFontSize, "appearance.fontSize")
        XCTAssertEqual(SettingsStore.Keys.appearanceLineSpacing, "appearance.lineSpacing")
        XCTAssertEqual(SettingsStore.Keys.appearanceGlassMaterial, "appearance.glassMaterial")
        XCTAssertEqual(SettingsStore.Keys.appearanceGlassOpacity, "appearance.glassOpacity")
        XCTAssertEqual(SettingsStore.Keys.appearancePanelWidth, "appearance.panelWidth")
        XCTAssertEqual(SettingsStore.Keys.appearanceCornerRadius, "appearance.cornerRadius")
        XCTAssertEqual(SettingsStore.Keys.appearanceShadowIntensity, "appearance.shadowIntensity")
    }
}
