import LumaTranslatorOnboarding
import XCTest

final class OnboardingPublicLocalizationTests: XCTestCase {
    func testWindowTitleUsesOnboardingOwnedLocalization() {
        XCTAssertEqual(OnboardingLocalization.windowTitle(language: "en"), "Set Up Luma Translator")
        XCTAssertEqual(OnboardingLocalization.windowTitle(language: "zh-Hans"), "设置 Luma Translator")
    }
}
