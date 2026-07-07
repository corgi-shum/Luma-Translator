import XCTest
@testable import LumaTranslatorCore

final class TextCaptureProviderTests: XCTestCase {
    func testRequestStoresTargetPIDAndClipboardPolicy() {
        let request = TextCaptureRequest(targetAppPID: 42, allowsClipboardFallback: true)

        XCTAssertEqual(request.targetAppPID, 42)
        XCTAssertTrue(request.allowsClipboardFallback)
    }

    func testSuccessResultStoresTextAndSourceMetadata() {
        let result = TextCaptureResult.success(
            text: "Hello",
            sourceAppName: "Safari",
            sourceBundleID: "com.apple.Safari",
            source: "browserAppleScript"
        )

        XCTAssertEqual(result.text, "Hello")
        XCTAssertEqual(result.sourceAppName, "Safari")
        XCTAssertEqual(result.sourceBundleID, "com.apple.Safari")
        XCTAssertEqual(result.source, "browserAppleScript")
        XCTAssertNil(result.failureReason)
    }

    func testFailureResultStoresReasonAndSourceMetadata() {
        let result = TextCaptureResult.failure(
            reason: .selectionUnavailable,
            sourceAppName: "Preview",
            sourceBundleID: "com.apple.Preview"
        )

        XCTAssertNil(result.text)
        XCTAssertEqual(result.sourceAppName, "Preview")
        XCTAssertEqual(result.sourceBundleID, "com.apple.Preview")
        XCTAssertEqual(result.failureReason, .selectionUnavailable)
    }
}
