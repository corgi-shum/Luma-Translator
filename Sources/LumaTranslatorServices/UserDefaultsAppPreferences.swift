import Foundation
import LumaTranslatorCore

public final class UserDefaultsAppPreferences: @unchecked Sendable,
    CapturePreferencesReading,
    CapturePreferencesWriting,
    TranslationPreferencesReading,
    TranslationPreferencesWriting,
    PanelPreferencesReading
{
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func captureSnapshot() -> CapturePreferencesSnapshot {
        CapturePreferencesSnapshot(
            enhancedTextCapture: bool(
                forKey: SettingsStore.Keys.enhancedTextCapture,
                default: SettingsStore.Defaults.enhancedTextCapture
            )
        )
    }

    public func setEnhancedTextCapture(_ enabled: Bool) {
        defaults.set(enabled, forKey: SettingsStore.Keys.enhancedTextCapture)
    }

    public func translationSnapshot() -> TranslationPreferencesSnapshot {
        TranslationPreferencesSnapshot(
            sourceLanguage: string(
                forKey: SettingsStore.Keys.sourceLanguage,
                default: SettingsStore.Defaults.sourceLanguage
            ),
            primaryTargetLanguage: string(
                forKey: SettingsStore.Keys.primaryTargetLanguage,
                default: SettingsStore.Defaults.primaryTargetLanguage
            ),
            secondaryTargetLanguage: string(
                forKey: SettingsStore.Keys.secondaryTargetLanguage,
                default: SettingsStore.Defaults.secondaryTargetLanguage
            ),
            modelName: string(
                forKey: SettingsStore.Keys.modelName,
                default: SettingsStore.Defaults.modelName
            ),
            preserveTerms: bool(
                forKey: SettingsStore.Keys.preserveTerms,
                default: SettingsStore.Defaults.preserveTerms
            ),
            systemPrompt: string(
                forKey: SettingsStore.Keys.translationSystemPrompt,
                default: SettingsStore.Defaults.translationSystemPrompt
            )
        )
    }

    public func setPrimaryTargetLanguage(_ language: String) {
        defaults.set(language, forKey: SettingsStore.Keys.primaryTargetLanguage)
    }

    public func panelSnapshot() -> PanelPreferencesSnapshot {
        PanelPreferencesSnapshot(
            automaticallyCopyTranslation: bool(
                forKey: SettingsStore.Keys.automaticallyCopyTranslation,
                default: SettingsStore.Defaults.automaticallyCopyTranslation
            )
        )
    }

    private func string(forKey key: String, default defaultValue: String) -> String {
        defaults.string(forKey: key) ?? defaultValue
    }

    private func bool(forKey key: String, default defaultValue: Bool) -> Bool {
        defaults.object(forKey: key) as? Bool ?? defaultValue
    }
}
