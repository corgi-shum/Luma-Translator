import XCTest
@testable import LumaTranslatorCore

final class TranslationStreamEventTests: XCTestCase {
    func testTranslationErrorPresentationStoresLocalizationKeysAndDetail() {
        let error = TranslationErrorPresentation(
            titleKey: "panel.error.title",
            messageKey: "panel.error.timeout",
            detail: "30s timeout"
        )

        XCTAssertEqual(error.titleKey, "panel.error.title")
        XCTAssertEqual(error.messageKey, "panel.error.timeout")
        XCTAssertEqual(error.detail, "30s timeout")
    }

    func testTranslationStreamEventSupportsTokenAndFailureEquality() {
        let timeout = TranslationErrorPresentation(
            titleKey: "panel.error.title",
            messageKey: "panel.error.timeout",
            detail: "30s timeout"
        )

        XCTAssertEqual(TranslationStreamEvent.token("Hello"), .token("Hello"))
        XCTAssertEqual(TranslationStreamEvent.failed(timeout), .failed(timeout))
        XCTAssertNotEqual(TranslationStreamEvent.token("Hello"), .failed(timeout))
    }
}
