import XCTest
@testable import LumaSelectionProbeCore

final class LumaSelectionProbeCoreSmokeTests: XCTestCase {
    func testSelectionResultDebugLogLineCompiles() {
        let result = SelectionResult.failure(
            source: .none,
            message: "test",
            appName: nil,
            bundleID: nil,
            durationMs: 0
        )

        XCTAssertFalse(result.success)
        XCTAssertTrue(result.debugLogLine.contains("source=none"))
    }
}
