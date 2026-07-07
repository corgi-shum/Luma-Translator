import XCTest
import LumaTranslatorCore
@testable import LumaTranslatorAppCore

@MainActor
final class AccessibilityPermissionAlertControllerTests: XCTestCase {
    func testRefreshShowsPersistentAccessibilityErrorWhenPermissionIsMissing() {
        let presenter = PermissionAlertRecordingPresenter()
        let controller = AccessibilityPermissionAlertController(
            isPermissionGranted: { false },
            presenter: presenter
        )

        controller.refresh()

        XCTAssertEqual(presenter.shownErrors, [.accessibilityPermissionMissing])
        XCTAssertEqual(presenter.shownErrors.first?.autoDismissSeconds, 0)
    }

    func testRepeatedMissingRefreshDoesNotRepresentTheSameError() {
        let presenter = PermissionAlertRecordingPresenter()
        let controller = AccessibilityPermissionAlertController(
            isPermissionGranted: { false },
            presenter: presenter
        )

        controller.refresh()
        controller.refresh()

        XCTAssertEqual(presenter.shownErrors, [.accessibilityPermissionMissing])
    }

    func testRefreshDismissesOwnedErrorAfterPermissionIsGranted() {
        var isGranted = false
        let presenter = PermissionAlertRecordingPresenter()
        let controller = AccessibilityPermissionAlertController(
            isPermissionGranted: { isGranted },
            presenter: presenter
        )
        controller.refresh()

        isGranted = true
        controller.refresh()

        XCTAssertEqual(presenter.dismissCount, 1)
    }

    func testGrantedPermissionDoesNotDismissUnrelatedErrors() {
        let presenter = PermissionAlertRecordingPresenter()
        let controller = AccessibilityPermissionAlertController(
            isPermissionGranted: { true },
            presenter: presenter
        )

        controller.refresh()

        XCTAssertEqual(presenter.dismissCount, 0)
        XCTAssertTrue(presenter.shownErrors.isEmpty)
    }
}

@MainActor
private final class PermissionAlertRecordingPresenter: OperationErrorPresenting {
    private(set) var shownErrors: [AppOperationErrorPresentation] = []
    private(set) var dismissCount = 0

    func showOperationError(_ error: AppOperationErrorPresentation) {
        shownErrors.append(error)
    }

    func dismissOperationError() {
        dismissCount += 1
    }
}
