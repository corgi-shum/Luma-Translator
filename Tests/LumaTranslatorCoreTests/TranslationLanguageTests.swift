import Foundation
import Testing
@testable import LumaTranslatorCore

@Suite("TranslationLanguage")
struct TranslationLanguageTests {
    @Test("All cases are representable")
    func allCases() {
        #expect(TranslationLanguage.allCases.count == 5)
    }

    @Test("Raw values match UserDefaults strings")
    func rawValues() {
        #expect(TranslationLanguage.auto.rawValue == "Auto Detect")
        #expect(TranslationLanguage.chinese.rawValue == "Chinese")
        #expect(TranslationLanguage.english.rawValue == "English")
        #expect(TranslationLanguage.japanese.rawValue == "Japanese")
        #expect(TranslationLanguage.korean.rawValue == "Korean")
    }

    @Test("from(languageCode) maps ISO codes")
    func fromLanguageCode() {
        #expect(TranslationLanguage.from(languageCode: "zh") == .chinese)
        #expect(TranslationLanguage.from(languageCode: "zh-Hans") == .chinese)
        #expect(TranslationLanguage.from(languageCode: "zh-Hant") == .chinese)
        #expect(TranslationLanguage.from(languageCode: "en") == .english)
        #expect(TranslationLanguage.from(languageCode: "ja") == .japanese)
        #expect(TranslationLanguage.from(languageCode: "ko") == .korean)
        #expect(TranslationLanguage.from(languageCode: "fr") == nil)
    }

    @Test("displayName returns correct default values")
    func displayName() {
        #expect(TranslationLanguage.auto.displayName == "Auto Detect")
        #expect(TranslationLanguage.chinese.displayName == "Chinese")
        #expect(TranslationLanguage.english.displayName == "English")
        #expect(TranslationLanguage.japanese.displayName == "Japanese")
        #expect(TranslationLanguage.korean.displayName == "Korean")
    }

    @Test("Codable round-trip")
    func codable() throws {
        let encoder = JSONEncoder()
        let decoder = JSONDecoder()
        for lang in TranslationLanguage.allCases {
            let data = try encoder.encode(lang)
            let decoded = try decoder.decode(TranslationLanguage.self, from: data)
            #expect(decoded == lang)
        }
    }
}
