import XCTest
@testable import LumaSelectionProbeCore

final class SelectionResolverDiagnosticsTests: XCTestCase {
    func testFailureCategoryReportsScanLimitFirst() {
        let attempt = scanAttempt(
            scanLimitReached: true,
            attempts: [
                diagnostic(strategy: .selectedText, outcome: .unsupported)
            ])

        XCTAssertEqual(SelectionResolver.failureCategory(for: attempt), .scanLimitReached)
    }

    func testFailureCategoryReportsSelectionNotFoundWhenNoAttemptsWereMade() {
        let attempt = scanAttempt(attempts: [])

        XCTAssertEqual(SelectionResolver.failureCategory(for: attempt), .selectionNotFoundInTree)
    }

    func testFailureCategoryReportsMarkerConversionFailure() {
        let attempt = scanAttempt(attempts: [
            diagnostic(strategy: .selectedTextMarkerRange, outcome: .conversionFailed)
        ])

        XCTAssertEqual(SelectionResolver.failureCategory(for: attempt), .textMarkerRangeConversionFailed)
    }

    func testFailureCategoryReportsSelectionRangeEmpty() {
        let attempt = scanAttempt(attempts: [
            diagnostic(strategy: .selectedText, outcome: .unsupported),
            diagnostic(strategy: .selectedRangeValue, outcome: .empty),
        ])

        XCTAssertEqual(SelectionResolver.failureCategory(for: attempt), .selectionRangeEmpty)
    }

    func testFailureCategoryReportsTextMarkerUnsupportedForMarkerOnlyUnsupportedAttempts() {
        let attempt = scanAttempt(attempts: [
            diagnostic(strategy: .selectedTextMarkerRange, outcome: .unsupported)
        ])

        XCTAssertEqual(SelectionResolver.failureCategory(for: attempt), .textMarkerRangeUnsupported)
    }

    func testFailureCategoryReportsSelectionNotFoundForAllAXErrorAttempts() {
        let attempt = scanAttempt(attempts: [
            diagnostic(strategy: .selectedText, outcome: .axError),
            diagnostic(strategy: .selectedRangeValue, outcome: .axError),
            diagnostic(strategy: .selectedTextMarkerRange, outcome: .axError),
        ])

        XCTAssertEqual(SelectionResolver.failureCategory(for: attempt), .selectionNotFoundInTree)
    }

    func testFailureCategoryDoesNotReportMarkerUnsupportedWhenMixedWithAXError() {
        let attempt = scanAttempt(attempts: [
            diagnostic(strategy: .selectedTextMarkerRange, outcome: .unsupported),
            diagnostic(strategy: .selectedText, outcome: .axError),
        ])

        XCTAssertEqual(SelectionResolver.failureCategory(for: attempt), .selectionNotFoundInTree)
    }

    func testFailureCategoryReportsSelectionAttributesUnsupportedWhenMostAttemptsAreUnsupported() {
        let attempt = scanAttempt(attempts: [
            diagnostic(strategy: .selectedText, outcome: .unsupported),
            diagnostic(strategy: .selectedRangeStringForRange, outcome: .unsupported),
            diagnostic(strategy: .selectedRangeValue, outcome: .unsupported),
            diagnostic(strategy: .selectedTextMarkerRange, outcome: .unsupported),
        ])

        XCTAssertEqual(SelectionResolver.failureCategory(for: attempt), .selectionAttributesUnsupported)
    }

    func testBestCandidateRoleUsesMostRecentAttemptRole() {
        let attempt = scanAttempt(attempts: [
            diagnostic(strategy: .selectedText, role: nil, outcome: .unsupported),
            diagnostic(strategy: .selectedRangeValue, role: "AXTextArea", outcome: .unsupported),
            diagnostic(strategy: .selectedTextMarkerRange, role: "AXWebArea", outcome: .axError),
        ])

        XCTAssertEqual(SelectionResolver.bestCandidateRole(for: attempt), "AXWebArea")
    }

    private func scanAttempt(
        scanLimitReached: Bool = false,
        attempts: [StrategyAttemptDiagnostic]
    ) -> AXTreeScanAttempt {
        AXTreeScanAttempt(
            result: nil,
            scannedNodeCount: attempts.isEmpty ? 0 : 1,
            scanLimitReached: scanLimitReached,
            attempts: attempts
        )
    }

    private func diagnostic(
        strategy: ExtractionStrategy,
        role: String? = "AXWebArea",
        outcome: StrategyAttemptOutcome
    ) -> StrategyAttemptDiagnostic {
        StrategyAttemptDiagnostic(
            strategy: strategy,
            role: role,
            attribute: strategy.rawValue,
            outcome: outcome
        )
    }
}
