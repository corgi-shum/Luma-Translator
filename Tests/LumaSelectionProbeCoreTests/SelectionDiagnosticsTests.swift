import XCTest
@testable import LumaSelectionProbeCore

final class SelectionDiagnosticsTests: XCTestCase {
    func testFailureSummaryIncludesCategoryAndBestCandidate() {
        let diagnostics = SelectionDiagnostics(
            failureCategory: .textMarkerRangeUnsupported,
            roots: [
                RootDiagnostic(source: .focusedWindow, role: "AXWindow", subrole: nil)
            ],
            attempts: [
                StrategyAttemptDiagnostic(
                    strategy: .selectedTextMarkerRange,
                    role: "AXWebArea",
                    attribute: "AXSelectedTextMarkerRange",
                    outcome: .unsupported
                )
            ],
            scannedNodeCount: 42,
            scanLimitReached: false,
            bestCandidateRole: "AXWebArea",
            bestCandidateSubrole: nil
        )

        XCTAssertEqual(
            diagnostics.shortFailureSummary,
            "textMarkerRangeUnsupported; best=AXWebArea; scanned=42"
        )
        XCTAssertTrue(diagnostics.debugSummary.contains("root=focusedWindow:AXWindow"))
        XCTAssertTrue(
            diagnostics.debugSummary.contains("selectedTextMarkerRange@AXWebArea:AXSelectedTextMarkerRange=unsupported")
        )
    }
}
