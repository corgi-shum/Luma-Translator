import Testing
@testable import LumaTranslatorCore
@testable import LumaTranslatorServices

@Suite("LanguageDetector")
struct LanguageDetectorTests {
    let detector = LanguageDetector()

    @Test("Detects Chinese text")
    func detectChinese() {
        let result = detector.detectLanguage(for: "你好世界")
        #expect(result == .chinese)
    }

    @Test("Detects English text")
    func detectEnglish() {
        let result = detector.detectLanguage(for: "Hello, this is a test sentence in English.")
        #expect(result == .english)
    }

    @Test("Detects Japanese text")
    func detectJapanese() {
        let result = detector.detectLanguage(for: "こんにちは世界、これは日本語のテストです。")
        #expect(result == .japanese)
    }

    @Test("Detects Korean text")
    func detectKorean() {
        let result = detector.detectLanguage(for: "안녕하세요 세계입니다 이것은 한국어 테스트입니다.")
        #expect(result == .korean)
    }

    @Test("Returns nil for empty string")
    func emptyString() {
        let result = detector.detectLanguage(for: "")
        #expect(result == nil)
    }

    @Test("Returns nil for single character")
    func singleCharacter() {
        let result = detector.detectLanguage(for: "a")
        #expect(result == nil)
    }
}
