import XCTest
@testable import LumaTranslatorOnboarding

@MainActor
final class OnboardingPresentationControllerTests: XCTestCase {
    func testStartsInactive() {
        let controller = OnboardingPresentationController()

        XCTAssertFalse(controller.isActive)
    }

    func testAutomaticPresentationIsIgnoredWhenNotRequired() {
        let controller = OnboardingPresentationController()
        var callbackCount = 0
        controller.setPresentationHandler { callbackCount += 1 }

        controller.requestAutomaticPresentation(required: false)

        XCTAssertFalse(controller.isActive)
        XCTAssertEqual(callbackCount, 0)
    }

    func testAutomaticPresentationIsRequestedWhenRequired() {
        let controller = OnboardingPresentationController()
        var callbackCount = 0
        controller.setPresentationHandler { callbackCount += 1 }

        controller.requestAutomaticPresentation(required: true)

        XCTAssertTrue(controller.isActive)
        XCTAssertEqual(callbackCount, 1)
    }

    func testPendingRequestIsPresentedWhenHandlerRegisters() {
        let controller = OnboardingPresentationController()
        var callbackCount = 0

        controller.requestAutomaticPresentation(required: true)
        XCTAssertTrue(controller.isActive)
        XCTAssertEqual(callbackCount, 0)

        controller.setPresentationHandler { callbackCount += 1 }

        XCTAssertEqual(callbackCount, 1)
    }

    func testRepeatedRequestsWhileActiveRefocusExistingPresentation() {
        let controller = OnboardingPresentationController()
        var callbackCount = 0
        controller.setPresentationHandler { callbackCount += 1 }

        controller.requestAutomaticPresentation(required: true)
        controller.requestAutomaticPresentation(required: true)
        controller.requestAutomaticPresentation(required: true)

        XCTAssertTrue(controller.isActive)
        XCTAssertEqual(callbackCount, 3)
    }

    func testHandlerReregistrationDoesNotPresentWithoutANewRequest() {
        let controller = OnboardingPresentationController()
        var firstHandlerCount = 0
        var replacementHandlerCount = 0
        controller.setPresentationHandler { firstHandlerCount += 1 }
        controller.requestAutomaticPresentation(required: true)

        controller.setPresentationHandler { replacementHandlerCount += 1 }

        XCTAssertEqual(firstHandlerCount, 1)
        XCTAssertEqual(replacementHandlerCount, 0)
    }

    func testHandlerReregistrationReplacesStaleHandler() {
        let controller = OnboardingPresentationController()
        var firstHandlerCount = 0
        var replacementHandlerCount = 0
        controller.setPresentationHandler { firstHandlerCount += 1 }
        controller.requestAutomaticPresentation(required: true)
        controller.setPresentationHandler { replacementHandlerCount += 1 }

        controller.requestAutomaticPresentation(required: true)

        XCTAssertEqual(firstHandlerCount, 1)
        XCTAssertEqual(replacementHandlerCount, 1)
    }

    func testClearedHandlerIsReleasedAndNextRequestWaitsForRegistration() {
        let controller = OnboardingPresentationController()
        var firstHandlerCount = 0
        var replacementHandlerCount = 0
        weak var releasedOwner: HandlerOwner?
        do {
            let owner = HandlerOwner {
                firstHandlerCount += 1
            }
            releasedOwner = owner
            controller.setPresentationHandler {
                owner.invoke()
            }
        }

        XCTAssertNotNil(releasedOwner)
        controller.clearPresentationHandler()
        controller.requestAutomaticPresentation(required: true)

        XCTAssertNil(releasedOwner)
        XCTAssertEqual(firstHandlerCount, 0)
        XCTAssertTrue(controller.isActive)

        controller.setPresentationHandler {
            replacementHandlerCount += 1
        }

        XCTAssertEqual(replacementHandlerCount, 1)
    }

    func testEndingPresentationCancelsPendingRequest() {
        let controller = OnboardingPresentationController()
        var callbackCount = 0
        controller.requestAutomaticPresentation(required: true)

        controller.endPresentation()
        controller.setPresentationHandler {
            callbackCount += 1
        }

        XCTAssertFalse(controller.isActive)
        XCTAssertEqual(callbackCount, 0)
    }

    func testMultiplePendingRequestsCoalesceIntoOneDelivery() {
        let controller = OnboardingPresentationController()
        var callbackCount = 0

        controller.requestAutomaticPresentation(required: true)
        controller.requestAutomaticPresentation(required: true)
        controller.requestAutomaticPresentation(required: true)
        controller.setPresentationHandler {
            callbackCount += 1
        }

        XCTAssertTrue(controller.isActive)
        XCTAssertEqual(callbackCount, 1)
    }

    func testCallbackReentrancyDoesNotDuplicateActiveSession() {
        let controller = OnboardingPresentationController()
        var callbackCount = 0
        var replacementHandlerCount = 0
        controller.setPresentationHandler {
            callbackCount += 1
            controller.requestAutomaticPresentation(required: true)
        }

        controller.requestAutomaticPresentation(required: true)

        XCTAssertTrue(controller.isActive)
        XCTAssertEqual(callbackCount, 1)

        controller.setPresentationHandler {
            replacementHandlerCount += 1
        }

        XCTAssertEqual(replacementHandlerCount, 0)
    }

    func testReentrantLifecycleDeliversPendingRequestToReplacementHandler() {
        let controller = OnboardingPresentationController()
        var departingHandlerCount = 0
        var replacementHandlerCount = 0
        controller.setPresentationHandler {
            departingHandlerCount += 1
            controller.clearPresentationHandler()
            controller.requestAutomaticPresentation(required: true)
            controller.setPresentationHandler {
                replacementHandlerCount += 1
            }
        }

        controller.requestAutomaticPresentation(required: true)

        XCTAssertTrue(controller.isActive)
        XCTAssertEqual(departingHandlerCount, 1)
        XCTAssertEqual(replacementHandlerCount, 1)
    }

    func testEndingPresentationAllowsAutomaticReopen() {
        let controller = OnboardingPresentationController()
        var callbackCount = 0
        controller.setPresentationHandler { callbackCount += 1 }
        controller.requestAutomaticPresentation(required: true)
        let firstSessionID = controller.sessionID

        controller.endPresentation()

        XCTAssertFalse(controller.isActive)
        XCTAssertEqual(callbackCount, 1)

        controller.requestAutomaticPresentation(required: true)

        XCTAssertTrue(controller.isActive)
        XCTAssertEqual(callbackCount, 2)
        XCTAssertNotEqual(controller.sessionID, firstSessionID)
    }

    func testRepeatedRequestKeepsCurrentSessionIdentity() {
        let controller = OnboardingPresentationController()
        controller.setPresentationHandler {}
        controller.requestAutomaticPresentation(required: true)
        let sessionID = controller.sessionID

        controller.requestAutomaticPresentation(required: true)

        XCTAssertEqual(controller.sessionID, sessionID)
    }
}

private final class HandlerOwner {
    private let handler: () -> Void

    init(handler: @escaping () -> Void) {
        self.handler = handler
    }

    func invoke() {
        handler()
    }
}
