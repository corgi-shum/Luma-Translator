import Foundation
import LumaTranslatorCore

public enum OnboardingLocalization {
    public static func windowTitle(language: String) -> String {
        string("onboarding.window.title", language: language)
    }

    static func string(_ key: String, language: String) -> String {
        let bundle = LanguageManager.localizedBundleSync(for: .module, language: language)
        return String(localized: String.LocalizationValue(key), bundle: bundle)
    }
}
