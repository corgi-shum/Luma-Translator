import Foundation

public enum AppLocalization {
    public static func string(_ key: String.LocalizationValue) -> String {
        return String(localized: key, bundle: LanguageManager.localizedBundleSync(for: .module, language: appLanguage))
    }

    public static func string(_ key: String) -> String {
        return String(
            localized: String.LocalizationValue(key),
            bundle: LanguageManager.localizedBundleSync(for: .module, language: appLanguage))
    }

    @MainActor
    public static func string(_ key: String.LocalizationValue, languageManager: LanguageManager) -> String {
        return String(localized: key, bundle: languageManager.localizedBundle(for: .module))
    }

    @MainActor
    public static func string(_ key: String, languageManager: LanguageManager) -> String {
        return String(localized: String.LocalizationValue(key), bundle: languageManager.localizedBundle(for: .module))
    }

    public static func string(_ key: StaticString, defaultValue: String.LocalizationValue) -> String {
        return String(
            localized: key, defaultValue: defaultValue,
            bundle: LanguageManager.localizedBundleSync(for: .module, language: appLanguage))
    }

    @MainActor
    public static func string(
        _ key: StaticString,
        defaultValue: String.LocalizationValue,
        languageManager: LanguageManager
    ) -> String {
        return String(localized: key, defaultValue: defaultValue, bundle: languageManager.localizedBundle(for: .module))
    }

    public static func format(_ key: String.LocalizationValue, _ arguments: CVarArg...) -> String {
        String(format: string(key), locale: Locale.current, arguments: arguments)
    }

    @MainActor
    public static func format(
        _ key: String.LocalizationValue,
        languageManager: LanguageManager,
        _ arguments: CVarArg...
    ) -> String {
        String(format: string(key, languageManager: languageManager), locale: Locale.current, arguments: arguments)
    }

    private static var appLanguage: String {
        UserDefaults.standard.string(forKey: SettingsStore.Keys.appLanguage) ?? SettingsStore.Defaults.appLanguage
    }
}
