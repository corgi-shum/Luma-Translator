import Foundation

public enum SettingsStore {
    public enum Keys {
        public static let afterTranslationBehavior = "general.afterTranslationBehavior"
        public static let appLanguage = "general.appLanguage"

        public static let ignoredApps = "selection.ignoredApps"
        public static let enhancedTextCapture = "selection.enhancedTextCapture"

        public static let resultDisplayPosition = "translation.resultDisplayPosition"
        public static let showOriginalText = "translation.showOriginalText"
        public static let automaticallyCopyTranslation = "translation.automaticallyCopyTranslation"
        public static let translationSystemPrompt = "translation.systemPrompt"

        public static let sourceLanguage = "languages.sourceLanguage"
        public static let primaryTargetLanguage = "languages.primaryTargetLanguage"
        public static let secondaryTargetLanguage = "languages.secondaryTargetLanguage"
        public static let preserveTerms = "languages.preserveTerms"

        public static let modelProvider = "models.provider"
        public static let modelName = "models.modelName"
        public static let apiKey = "models.apiKey"
        public static let baseURL = "models.baseURL"
        public static let modelEndpoints = "models.endpoints"
        public static let activeModelEndpointID = "models.activeEndpointID"

        public static let saveHistory = "privacy.saveHistory"

        public static let globalTranslateShortcut = "shortcuts.globalTranslate"
        public static let showHideShortcut = "shortcuts.showHide"
        public static let retranslateShortcut = "shortcuts.retranslate"

        // Appearance
        public static let appearanceTheme = "appearance.theme"
        public static let appearanceFontFamily = "appearance.fontFamily"
        public static let appearanceFontSize = "appearance.fontSize"
        public static let appearanceLineSpacing = "appearance.lineSpacing"
        public static let appearanceGlassMaterial = "appearance.glassMaterial"
        public static let appearanceGlassOpacity = "appearance.glassOpacity"
        public static let appearancePanelWidth = "appearance.panelWidth"
        public static let appearanceCornerRadius = "appearance.cornerRadius"
        public static let appearanceShadowIntensity = "appearance.shadowIntensity"
    }

    public enum Defaults {
        public static let afterTranslationBehavior = "Keep result visible"
        public static let appLanguage = ""

        public static let ignoredApps: [String] = []
        public static let enhancedTextCapture = false

        public static let resultDisplayPosition = "Near cursor"
        public static let showOriginalText = true
        public static let automaticallyCopyTranslation = false
        public static let translationSystemPrompt =
            "You are a professional translator. Translate the user's text accurately and naturally."

        public static let sourceLanguage = "Auto Detect"
        public static let primaryTargetLanguage = "Chinese"
        public static let secondaryTargetLanguage = "English"
        public static let preserveTerms = true

        public static let modelProvider = "OpenAI"
        public static let modelName = "gpt-4.1"
        public static let apiKey = ""
        public static let baseURL = ""

        public static let saveHistory = false

        public static let globalTranslateShortcut = "⌥ Space"
        public static let showHideShortcut = "⌥ T"
        public static let retranslateShortcut = "⌥ R"

        // Appearance
        public static let appearanceTheme = "System"
        public static let appearanceFontFamily = "System Default"
        public static let appearanceFontSize: CGFloat = 15
        public static let appearanceLineSpacing: CGFloat = 4
        public static let appearanceGlassMaterial = "Menu"
        public static let appearanceGlassOpacity: CGFloat = 0.85
        public static let appearancePanelWidth = "Medium"
        public static let appearanceCornerRadius: CGFloat = 20
        public static let appearanceShadowIntensity: CGFloat = 0.6
    }
}
