import XCTest
@testable import LumaTranslatorOnboarding

final class OnboardingStepTests: XCTestCase {
    func testAllCasesFollowOnboardingOrder() {
        XCTAssertEqual(
            OnboardingStep.allCases,
            [.welcome, .accessibility, .workflow, .ready]
        )
    }

    func testWelcomeNavigation() {
        XCTAssertNil(OnboardingStep.welcome.previous)
        XCTAssertEqual(OnboardingStep.welcome.next, .accessibility)
    }

    func testInteriorNavigation() {
        XCTAssertEqual(OnboardingStep.accessibility.previous, .welcome)
        XCTAssertEqual(OnboardingStep.accessibility.next, .workflow)
        XCTAssertEqual(OnboardingStep.workflow.previous, .accessibility)
        XCTAssertEqual(OnboardingStep.workflow.next, .ready)
    }

    func testReadyNavigation() {
        XCTAssertEqual(OnboardingStep.ready.previous, .workflow)
        XCTAssertNil(OnboardingStep.ready.next)
    }
}
