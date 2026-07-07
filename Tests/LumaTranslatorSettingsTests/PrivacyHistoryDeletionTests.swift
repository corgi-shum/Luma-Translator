import XCTest
@testable import LumaTranslatorSettings

final class PrivacyHistoryDeletionTests: XCTestCase {
    func testFailureKeepsSavingEnabledAndReturnsLocalizedError() {
        var savingEnabled = true

        let error = PrivacyHistoryDeletion.confirm(
            deleteAll: { throw CocoaError(.fileWriteUnknown) },
            setSavingEnabled: { savingEnabled = $0 }
        )

        XCTAssertTrue(savingEnabled)
        XCTAssertNotNil(error)
    }

    func testSuccessDisablesSavingAfterDeletion() {
        var savingEnabled = true
        var deleted = false

        let error = PrivacyHistoryDeletion.confirm(
            deleteAll: { deleted = true },
            setSavingEnabled: { savingEnabled = $0 }
        )

        XCTAssertTrue(deleted)
        XCTAssertFalse(savingEnabled)
        XCTAssertNil(error)
    }
}
