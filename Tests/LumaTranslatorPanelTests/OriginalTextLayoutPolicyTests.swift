import XCTest
@testable import LumaTranslatorPanel

final class OriginalTextLayoutPolicyTests: XCTestCase {
    func testExpandedHeightIsCappedAtSevenLines() {
        XCTAssertEqual(
            OriginalTextLayoutPolicy.maximumExpandedHeight(lineHeight: 22),
            154
        )
    }

    func testCollapsedTextUsesPreviewHeight() {
        XCTAssertEqual(
            OriginalTextLayoutPolicy.visibleHeight(
                isVisible: true,
                isExpanded: false,
                fullHeight: 240,
                previewHeight: 66,
                maximumExpandedHeight: 154
            ),
            66
        )
    }

    func testExpandedTextIsCappedAtMaximumHeight() {
        XCTAssertEqual(
            OriginalTextLayoutPolicy.visibleHeight(
                isVisible: true,
                isExpanded: true,
                fullHeight: 240,
                previewHeight: 66,
                maximumExpandedHeight: 154
            ),
            154
        )
    }

    func testHiddenOriginalTextContributesNoHeight() {
        XCTAssertEqual(
            OriginalTextLayoutPolicy.visibleHeight(
                isVisible: false,
                isExpanded: true,
                fullHeight: 240,
                previewHeight: 66,
                maximumExpandedHeight: 154
            ),
            0
        )
        XCTAssertEqual(
            OriginalTextLayoutPolicy.supplementalHeight(
                isVisible: false,
                visibleTextHeight: 66
            ),
            0
        )
    }

    func testExpandedOverflowEnablesIndependentScrolling() {
        XCTAssertTrue(
            OriginalTextLayoutPolicy.shouldScroll(
                isExpanded: true,
                fullHeight: 155,
                maximumExpandedHeight: 154
            )
        )
        XCTAssertFalse(
            OriginalTextLayoutPolicy.shouldScroll(
                isExpanded: false,
                fullHeight: 240,
                maximumExpandedHeight: 154
            )
        )
        XCTAssertFalse(
            OriginalTextLayoutPolicy.shouldScroll(
                isExpanded: true,
                fullHeight: 154.5,
                maximumExpandedHeight: 154
            )
        )
    }

    func testSupplementalHeightIncludesDividerAndSpacingOverhead() {
        XCTAssertEqual(
            OriginalTextLayoutPolicy.supplementalHeight(
                isVisible: true,
                visibleTextHeight: 66
            ),
            83
        )
    }
}
