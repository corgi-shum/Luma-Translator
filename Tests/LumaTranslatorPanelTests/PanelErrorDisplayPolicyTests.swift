import LumaTranslatorCore
import XCTest
@testable import LumaTranslatorPanel

final class PanelErrorDisplayPolicyTests: XCTestCase {
    @MainActor
    func testDistinguishesEmptyAndPartialFailures() {
        let error = TranslationErrorPresentation(
            messageKey: "panel.error.timeout",
            detail: "30s timeout"
        )

        XCTAssertEqual(
            PanelErrorDisplayPolicy.display(
                streamingState: .failed(error),
                translatedText: ""
            ),
            .empty(error)
        )
        XCTAssertEqual(
            PanelErrorDisplayPolicy.display(
                streamingState: .failed(error),
                translatedText: "Partial"
            ),
            .partial(error)
        )
        XCTAssertEqual(
            PanelErrorDisplayPolicy.display(
                streamingState: .completed,
                translatedText: "Done"
            ),
            .none
        )
    }
}
