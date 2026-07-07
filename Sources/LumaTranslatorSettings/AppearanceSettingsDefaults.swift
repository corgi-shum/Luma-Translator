import Foundation
import LumaTranslatorCore

enum AppearanceSettingsDefaults {
    static func reset(in defaults: UserDefaults = .standard) {
        defaults.set(SettingsStore.Defaults.appearanceTheme, forKey: SettingsStore.Keys.appearanceTheme)
        defaults.set(SettingsStore.Defaults.appearanceFontFamily, forKey: SettingsStore.Keys.appearanceFontFamily)
        defaults.set(SettingsStore.Defaults.appearanceFontSize, forKey: SettingsStore.Keys.appearanceFontSize)
        defaults.set(SettingsStore.Defaults.appearanceLineSpacing, forKey: SettingsStore.Keys.appearanceLineSpacing)
        defaults.set(SettingsStore.Defaults.appearanceGlassMaterial, forKey: SettingsStore.Keys.appearanceGlassMaterial)
        defaults.set(SettingsStore.Defaults.appearanceGlassOpacity, forKey: SettingsStore.Keys.appearanceGlassOpacity)
        defaults.set(SettingsStore.Defaults.appearancePanelWidth, forKey: SettingsStore.Keys.appearancePanelWidth)
        defaults.set(SettingsStore.Defaults.appearanceCornerRadius, forKey: SettingsStore.Keys.appearanceCornerRadius)
        defaults.set(
            SettingsStore.Defaults.appearanceShadowIntensity, forKey: SettingsStore.Keys.appearanceShadowIntensity)
    }
}
