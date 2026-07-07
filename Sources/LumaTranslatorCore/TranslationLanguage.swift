import Foundation

/// Represents a language used in the translation pipeline.
/// Raw values match the legacy UserDefaults strings for backward compatibility.
public enum TranslationLanguage: String, CaseIterable, Codable, Sendable {
    case auto = "Auto Detect"
    case chinese = "Chinese"
    case english = "English"
    case japanese = "Japanese"
    case korean = "Korean"

    /// Maps an NLLanguage ISO 639 code to a TranslationLanguage.
    /// Returns nil if the code is not recognized.
    public static func from(languageCode: String) -> TranslationLanguage? {
        switch languageCode {
        case "zh-Hans", "zh-Hant", "zh": return .chinese
        case "en": return .english
        case "ja": return .japanese
        case "ko": return .korean
        default: return nil
        }
    }

    /// User-visible localized name.
    public var displayName: String {
        switch self {
        case .auto: return AppLocalization.string("language.auto", defaultValue: "Auto Detect")
        case .chinese: return AppLocalization.string("language.chinese", defaultValue: "Chinese")
        case .english: return AppLocalization.string("language.english", defaultValue: "English")
        case .japanese: return AppLocalization.string("language.japanese", defaultValue: "Japanese")
        case .korean: return AppLocalization.string("language.korean", defaultValue: "Korean")
        }
    }
}
