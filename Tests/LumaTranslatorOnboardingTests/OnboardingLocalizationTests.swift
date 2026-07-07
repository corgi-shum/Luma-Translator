import XCTest
@testable import LumaTranslatorOnboarding

final class OnboardingLocalizationTests: XCTestCase {
    private let expectedKeys = [
        "onboarding.productName",
        "onboarding.window.title",
        "onboarding.step.welcome",
        "onboarding.step.accessibility",
        "onboarding.step.workflow",
        "onboarding.step.ready",
        "onboarding.step.status.current",
        "onboarding.step.status.completed",
        "onboarding.welcome.title",
        "onboarding.welcome.body",
        "onboarding.welcome.duration",
        "onboarding.accessibility.title",
        "onboarding.accessibility.body",
        "onboarding.accessibility.path.systemSettings",
        "onboarding.accessibility.path.privacy",
        "onboarding.accessibility.path.accessibility",
        "onboarding.accessibility.status.required",
        "onboarding.accessibility.status.waiting",
        "onboarding.accessibility.status.granted",
        "onboarding.accessibility.error.openFailed",
        "onboarding.accessibility.openSettings",
        "onboarding.accessibility.retry",
        "onboarding.workflow.title",
        "onboarding.workflow.select",
        "onboarding.workflow.translate",
        "onboarding.workflow.result",
        "onboarding.workflow.showHide",
        "onboarding.workflow.retranslate",
        "onboarding.ready.title",
        "onboarding.ready.body",
        "onboarding.ready.modelWarning",
        "onboarding.action.back",
        "onboarding.action.continue",
        "onboarding.action.start",
        "onboarding.action.configureModels",
    ]

    func testStringUsesRequestedSimplifiedChineseLocalization() {
        XCTAssertEqual(
            OnboardingLocalization.string("onboarding.welcome.title", language: "zh-Hans"),
            "欢迎使用 Luma Translator"
        )
    }

    func testStringFallsBackToEnglishForUnknownLanguage() {
        XCTAssertEqual(
            OnboardingLocalization.string("onboarding.action.continue", language: "fr"),
            "Continue"
        )
    }

    func testWelcomeBodyIncludesMenuBarAndShortcutWorkflowInBothLanguages() {
        XCTAssertEqual(
            OnboardingLocalization.string("onboarding.welcome.body", language: "en"),
            "Luma Translator lives in the menu bar. Select text in any app and press the global shortcut to translate it."
        )
        XCTAssertEqual(
            OnboardingLocalization.string("onboarding.welcome.body", language: "zh-Hans"),
            "Luma Translator 常驻菜单栏。在任意应用中选择文本并按下全局快捷键即可翻译。"
        )
    }

    func testEveryExpectedKeyResolvesInBothSupportedLanguages() {
        for language in ["en", "zh-Hans"] {
            for key in expectedKeys {
                let value = OnboardingLocalization.string(key, language: language)
                XCTAssertFalse(value.isEmpty, "\(key) is empty for \(language)")
                XCTAssertNotEqual(value, key, "\(key) is unresolved for \(language)")
            }
        }
    }

    func testProductNameIsLocalizedConsistently() {
        XCTAssertEqual(
            OnboardingLocalization.string("onboarding.productName", language: "en"),
            "Luma Translator"
        )
        XCTAssertEqual(
            OnboardingLocalization.string("onboarding.productName", language: "zh-Hans"),
            "Luma Translator"
        )
    }

    func testUnknownLanguageFallsBackToEnglishForEveryExpectedKey() {
        for key in expectedKeys {
            XCTAssertEqual(
                OnboardingLocalization.string(key, language: "fr"),
                OnboardingLocalization.string(key, language: "en"),
                "\(key) did not fall back to English"
            )
        }
    }
}
