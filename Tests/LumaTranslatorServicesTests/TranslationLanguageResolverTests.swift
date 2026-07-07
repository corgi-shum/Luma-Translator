import XCTest
@testable import LumaTranslatorCore
@testable import LumaTranslatorServices

final class TranslationLanguageResolverTests: XCTestCase {
    func testAutoDetectKoreanUsesPrimaryTarget() {
        let resolver = TranslationLanguageResolver(detector: StubLanguageDetector(language: .korean))

        let result = resolver.resolve(
            text: "안녕하세요",
            requestedSourceLanguage: "Auto Detect",
            primaryTargetLanguage: "Chinese",
            secondaryTargetLanguage: "English"
        )

        XCTAssertEqual(result.sourceLanguage, "Korean")
        XCTAssertEqual(result.targetLanguage, "Chinese")
        XCTAssertEqual(result.detectedLanguage, .korean)
        XCTAssertFalse(result.isSourceUnresolved)
    }

    func testAutoDetectJapaneseUsesPrimaryTarget() {
        let resolver = TranslationLanguageResolver(detector: StubLanguageDetector(language: .japanese))

        let result = resolver.resolve(
            text: "こんにちは",
            requestedSourceLanguage: "Auto Detect",
            primaryTargetLanguage: "Chinese",
            secondaryTargetLanguage: "English"
        )

        XCTAssertEqual(result.sourceLanguage, "Japanese")
        XCTAssertEqual(result.targetLanguage, "Chinese")
        XCTAssertEqual(result.detectedLanguage, .japanese)
        XCTAssertFalse(result.isSourceUnresolved)
    }

    func testAutoDetectEnglishUsesPrimaryTargetWhenPrimaryIsChinese() {
        let resolver = TranslationLanguageResolver(detector: StubLanguageDetector(language: .english))

        let result = resolver.resolve(
            text: "Hello",
            requestedSourceLanguage: "Auto Detect",
            primaryTargetLanguage: "Chinese",
            secondaryTargetLanguage: "English"
        )

        XCTAssertEqual(result.sourceLanguage, "English")
        XCTAssertEqual(result.targetLanguage, "Chinese")
        XCTAssertEqual(result.detectedLanguage, .english)
        XCTAssertFalse(result.isSourceUnresolved)
    }

    func testAutoDetectChineseUsesSecondaryTargetWhenPrimaryIsChinese() {
        let resolver = TranslationLanguageResolver(detector: StubLanguageDetector(language: .chinese))

        let result = resolver.resolve(
            text: "你好",
            requestedSourceLanguage: "Auto Detect",
            primaryTargetLanguage: "Chinese",
            secondaryTargetLanguage: "English"
        )

        XCTAssertEqual(result.sourceLanguage, "Chinese")
        XCTAssertEqual(result.targetLanguage, "English")
        XCTAssertEqual(result.detectedLanguage, .chinese)
        XCTAssertFalse(result.isSourceUnresolved)
    }

    func testManualChineseUsesSecondaryTargetWhenPrimaryIsChinese() {
        let resolver = TranslationLanguageResolver(detector: StubLanguageDetector(language: .english))

        let result = resolver.resolve(
            text: "你好",
            requestedSourceLanguage: "Chinese",
            primaryTargetLanguage: "Chinese",
            secondaryTargetLanguage: "English"
        )

        XCTAssertEqual(result.sourceLanguage, "Chinese")
        XCTAssertEqual(result.targetLanguage, "English")
        XCTAssertNil(result.detectedLanguage)
        XCTAssertFalse(result.isSourceUnresolved)
    }

    func testManualEnglishUsesPrimaryTargetWhenPrimaryIsChinese() {
        let resolver = TranslationLanguageResolver(detector: StubLanguageDetector(language: .chinese))

        let result = resolver.resolve(
            text: "Hello",
            requestedSourceLanguage: "English",
            primaryTargetLanguage: "Chinese",
            secondaryTargetLanguage: "English"
        )

        XCTAssertEqual(result.sourceLanguage, "English")
        XCTAssertEqual(result.targetLanguage, "Chinese")
        XCTAssertNil(result.detectedLanguage)
        XCTAssertFalse(result.isSourceUnresolved)
    }

    func testDetectionFailureKeepsAutoDetectAndUsesPrimaryTarget() {
        let resolver = TranslationLanguageResolver(detector: StubLanguageDetector(language: nil))

        let result = resolver.resolve(
            text: "x",
            requestedSourceLanguage: "Auto Detect",
            primaryTargetLanguage: "Chinese",
            secondaryTargetLanguage: "English"
        )

        XCTAssertEqual(result.sourceLanguage, "Auto Detect")
        XCTAssertEqual(result.targetLanguage, "Chinese")
        XCTAssertNil(result.detectedLanguage)
        XCTAssertTrue(result.isSourceUnresolved)
    }

    func testSamePrimaryAndSecondaryTargetDoesNotCrash() {
        let resolver = TranslationLanguageResolver(detector: StubLanguageDetector(language: .chinese))

        let result = resolver.resolve(
            text: "你好",
            requestedSourceLanguage: "Chinese",
            primaryTargetLanguage: "Chinese",
            secondaryTargetLanguage: "Chinese"
        )

        XCTAssertEqual(result.sourceLanguage, "Chinese")
        XCTAssertEqual(result.targetLanguage, "Chinese")
        XCTAssertNil(result.detectedLanguage)
        XCTAssertFalse(result.isSourceUnresolved)
    }
}

private struct StubLanguageDetector: LanguageDetecting {
    let language: TranslationLanguage?

    func detectLanguage(for text: String) -> TranslationLanguage? {
        language
    }
}
