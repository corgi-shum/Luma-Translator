import ApplicationServices
import XCTest
@testable import LumaSelectionProbeCore

final class AXTextExtractorStrategyTests: XCTestCase {
    func testStrategyOrderPrefersSelectedTextBeforeMarkerRange() {
        XCTAssertEqual(
            AXTextExtractor.strategyOrder,
            [
                .selectedText,
                .selectedRangeStringForRange,
                .selectedRangeValue,
                .selectedTextMarkerRange,
            ]
        )
    }

    func testEmptyStringsAreRejected() {
        XCTAssertNil(AXTextExtractor.normalizedSelection("   \n\t "))
        XCTAssertEqual(AXTextExtractor.normalizedSelection("  selected text  "), "selected text")
    }

    func testAttemptExtractionReturnsFailedAttemptsForElementWithoutSelection() {
        let extractor = AXTextExtractor()
        let element = AXUIElementCreateSystemWide()

        let attempt = extractor.attemptExtraction(from: element)

        XCTAssertNil(attempt.extraction)
        XCTAssertEqual(attempt.attempts.map(\.strategy), AXTextExtractor.strategyOrder)
        XCTAssertFalse(attempt.attempts.contains { $0.outcome == .success })
    }

    func testExtractRemainsNilForElementWithoutSelection() {
        let extractor = AXTextExtractor()
        let element = AXUIElementCreateSystemWide()

        XCTAssertNil(extractor.extract(from: element))
    }

    func testMissingSelectedRangeIsReportedAgainstSelectedTextRangeAttribute() {
        let extractor = AXTextExtractor()
        let element = AXUIElementCreateSystemWide()

        let attempt = extractor.attemptExtraction(from: element)

        XCTAssertEqual(
            attempt.attempts.first { $0.strategy == .selectedRangeStringForRange }?.attribute,
            kAXSelectedTextRangeAttribute as String
        )
        XCTAssertEqual(
            attempt.attempts.first { $0.strategy == .selectedRangeValue }?.attribute,
            kAXSelectedTextRangeAttribute as String
        )
    }
}
