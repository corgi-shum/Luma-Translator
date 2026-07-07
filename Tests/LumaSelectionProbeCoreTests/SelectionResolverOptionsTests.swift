import XCTest
@testable import LumaSelectionProbeCore

final class SelectionResolverOptionsTests: XCTestCase {
    func testDefaultOptionsDisableClipboardFallback() {
        XCTAssertFalse(SelectionResolveOptions.default.allowsClipboardFallback)
    }

    func testClipboardFallbackOptionCanBeEnabled() {
        let options = SelectionResolveOptions(allowsClipboardFallback: true)

        XCTAssertTrue(options.allowsClipboardFallback)
    }
}
