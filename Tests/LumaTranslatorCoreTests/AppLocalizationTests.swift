import XCTest
@testable import LumaTranslatorCore

final class AppLocalizationTests: XCTestCase {
    private var suiteName: String!
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        suiteName = "AppLocalizationTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        suiteName = nil
        super.tearDown()
    }

    func testSharedLocalizationResolvesSettingsAndPanelKeys() {
        XCTAssertEqual(AppLocalization.string("category.general"), "General")
        XCTAssertEqual(AppLocalization.string("panel.translating"), "Translating...")
        XCTAssertEqual(AppLocalization.string("panel.model"), "Model")
        XCTAssertEqual(AppLocalization.string("panel.openModelSettings"), "Open Model Settings...")
    }

    func testSharedLocalizationResolvesEnhancedTextCapturePrivacyKeys() {
        XCTAssertEqual(AppLocalization.string("settings.privacy.textCapture"), "Text Capture")
        XCTAssertEqual(AppLocalization.string("settings.privacy.enhancedTextCapture"), "Enhanced Text Capture")
        XCTAssertEqual(
            AppLocalization.string("settings.privacy.enhancedTextCapture.description"),
            "When regular Accessibility capture cannot read selected text, temporarily use Copy to read it. This improves compatibility but may briefly affect clipboard contents."
        )
    }

    func testSharedLocalizationResolvesPanelErrorKeys() {
        XCTAssertEqual(AppLocalization.string("panel.error.title"), "Unable to Complete Translation")
        XCTAssertEqual(AppLocalization.string("panel.error.missingAPIKey"), "Add an API key in Model settings.")
        XCTAssertEqual(AppLocalization.string("panel.error.http"), "The model service returned an error.")
        XCTAssertEqual(
            AppLocalization.string("panel.error.timeout"), "The request timed out. Check your network or try again.")
        XCTAssertEqual(AppLocalization.string("panel.error.network"), "Unable to connect to the model service.")
        XCTAssertEqual(AppLocalization.string("panel.error.unknown"), "An unexpected error occurred.")
        XCTAssertEqual(AppLocalization.string("panel.error.partial"), "Translation stopped before completion.")
    }

    func testOperationErrorPresentationFactoriesUseExpectedKeys() {
        XCTAssertEqual(
            AppOperationErrorPresentation.accessibilityPermissionMissing.titleKey, "operationError.accessibility.title")
        XCTAssertEqual(
            AppOperationErrorPresentation.accessibilityPermissionMissing.messageKey,
            "operationError.accessibility.message")
        XCTAssertEqual(
            AppOperationErrorPresentation.accessibilityPermissionMissing.symbolName, "exclamationmark.triangle.fill")
        XCTAssertEqual(AppOperationErrorPresentation.accessibilityPermissionMissing.severity, .warning)
        XCTAssertEqual(AppOperationErrorPresentation.accessibilityPermissionMissing.action, .openAccessibilitySettings)
        XCTAssertEqual(AppOperationErrorPresentation.accessibilityPermissionMissing.autoDismissSeconds, 0)

        XCTAssertEqual(AppOperationErrorPresentation.noSelection.titleKey, "operationError.noSelection.title")
        XCTAssertEqual(AppOperationErrorPresentation.noSelection.messageKey, "operationError.noSelection.message")
        XCTAssertEqual(AppOperationErrorPresentation.noSelection.symbolName, "info.circle.fill")
        XCTAssertEqual(AppOperationErrorPresentation.noSelection.severity, .info)
        XCTAssertNil(AppOperationErrorPresentation.noSelection.action)
        XCTAssertEqual(AppOperationErrorPresentation.noSelection.autoDismissSeconds, 4)

        XCTAssertEqual(
            AppOperationErrorPresentation.clipboardFallbackUnavailable.titleKey,
            "operationError.clipboardFallback.title")
        XCTAssertEqual(
            AppOperationErrorPresentation.clipboardFallbackUnavailable.messageKey,
            "operationError.clipboardFallback.message")
        XCTAssertEqual(AppOperationErrorPresentation.clipboardFallbackUnavailable.symbolName, "doc.on.clipboard.fill")
        XCTAssertEqual(AppOperationErrorPresentation.clipboardFallbackUnavailable.severity, .info)
        XCTAssertNil(AppOperationErrorPresentation.clipboardFallbackUnavailable.action)
        XCTAssertEqual(AppOperationErrorPresentation.clipboardFallbackUnavailable.autoDismissSeconds, 4)

        XCTAssertEqual(
            AppOperationErrorPresentation.modelSettingsIncomplete.titleKey, "operationError.modelSettings.title")
        XCTAssertEqual(
            AppOperationErrorPresentation.modelSettingsIncomplete.messageKey, "operationError.modelSettings.message")
        XCTAssertEqual(AppOperationErrorPresentation.modelSettingsIncomplete.symbolName, "key.fill")
        XCTAssertEqual(AppOperationErrorPresentation.modelSettingsIncomplete.severity, .warning)
        XCTAssertEqual(AppOperationErrorPresentation.modelSettingsIncomplete.action, .openModelSettings)
        XCTAssertEqual(AppOperationErrorPresentation.modelSettingsIncomplete.autoDismissSeconds, 8)
    }

    func testOperationErrorLocalizationKeysExist() {
        XCTAssertEqual(AppLocalization.string("operationError.accessibility.title"), "Accessibility Permission Needed")
        XCTAssertEqual(
            AppLocalization.string("operationError.noSelection.message"), "Select text and press Option + Space again.")
        XCTAssertEqual(AppLocalization.string("operationError.action.openModelSettings"), "Open Model Settings")
    }

    func testSharedLocalizationFormatsParameterizedKeys() {
        XCTAssertEqual(AppLocalization.format("settings.about.versionBuild", "1.2.3", "45"), "Version 1.2.3 (45)")
        XCTAssertEqual(AppLocalization.format("settings.privacy.historyCount", 2), "You have 2 saved translation(s).")
    }

    @MainActor
    func testExplicitLanguageManagerResolvesEnglishAboutStrings() {
        let manager = LanguageManager(defaults: defaults)

        manager.setLanguage("en")

        XCTAssertEqual(AppLocalization.string("settings.about.title", languageManager: manager), "About")
        XCTAssertEqual(AppLocalization.string("settings.about.updates", languageManager: manager), "Updates")
        XCTAssertEqual(
            AppLocalization.string("settings.about.checkNow", languageManager: manager), "Check for Updates…")
        XCTAssertEqual(
            AppLocalization.string("settings.about.automaticChecks", languageManager: manager),
            "Check for updates automatically"
        )
        XCTAssertEqual(
            AppLocalization.string("settings.about.automaticChecks.description", languageManager: manager),
            "Periodically check for new versions in the background."
        )
        XCTAssertEqual(
            AppLocalization.string("settings.about.updatesUnavailable", languageManager: manager),
            "Update checking is unavailable in this build."
        )
        XCTAssertEqual(AppLocalization.string("settings.about.links", languageManager: manager), "Links")
        XCTAssertEqual(AppLocalization.string("settings.about.github", languageManager: manager), "GitHub")
        XCTAssertEqual(
            AppLocalization.string("settings.about.github.description", languageManager: manager),
            "View source code and releases."
        )
        XCTAssertEqual(AppLocalization.string("settings.about.feedback", languageManager: manager), "Feedback")
        XCTAssertEqual(
            AppLocalization.string("settings.about.feedback.description", languageManager: manager),
            "Report a problem or suggest an improvement."
        )
        XCTAssertEqual(AppLocalization.string("settings.about.open", languageManager: manager), "Open")
        XCTAssertEqual(
            AppLocalization.format("settings.about.versionBuild", languageManager: manager, "1.2.3", "45"),
            "Version 1.2.3 (45)"
        )
        XCTAssertEqual(
            AppLocalization.format("settings.about.installedVersion", languageManager: manager, "1.2.3", "45"),
            "Version 1.2.3 (45)"
        )
    }

    @MainActor
    func testExplicitLanguageManagerResolvesEnglishStrings() {
        let manager = LanguageManager(defaults: defaults)

        manager.setLanguage("en")

        XCTAssertEqual(AppLocalization.string("category.general", languageManager: manager), "General")
        XCTAssertEqual(AppLocalization.string("panel.translating", languageManager: manager), "Translating...")
    }

    @MainActor
    func testExplicitLanguageManagerResolvesDynamicPanelErrorKeys() {
        let manager = LanguageManager(defaults: defaults)
        let titleKey = "panel.error.title"
        let messageKey = "panel.error.network"

        manager.setLanguage("en")

        XCTAssertEqual(AppLocalization.string(titleKey, languageManager: manager), "Unable to Complete Translation")
        XCTAssertEqual(
            AppLocalization.string(messageKey, languageManager: manager), "Unable to connect to the model service.")
    }

    @MainActor
    func testExplicitLanguageManagerResolvesSimplifiedChineseStrings() {
        let manager = LanguageManager(defaults: defaults)

        manager.setLanguage("zh-Hans")

        XCTAssertEqual(AppLocalization.string("category.general", languageManager: manager), "通用")
        XCTAssertEqual(AppLocalization.string("panel.translating", languageManager: manager), "翻译中...")
        XCTAssertEqual(AppLocalization.string("panel.model", languageManager: manager), "模型")
        XCTAssertEqual(AppLocalization.string("panel.openModelSettings", languageManager: manager), "打开模型设置...")
        XCTAssertEqual(AppLocalization.string("panel.error.title", languageManager: manager), "无法完成翻译")
        XCTAssertEqual(AppLocalization.string("panel.error.timeout", languageManager: manager), "请求超时。请检查网络或稍后重试。")
        XCTAssertEqual(
            AppLocalization.string("operationError.accessibility.title", languageManager: manager), "需要辅助功能权限")
        XCTAssertEqual(
            AppLocalization.string("operationError.noSelection.message", languageManager: manager),
            "请选择一段文本后再次按 Option + Space。")
        XCTAssertEqual(
            AppLocalization.string("operationError.action.openModelSettings", languageManager: manager), "打开模型设置")
    }

    @MainActor
    func testExplicitLanguageManagerFormatsParameterizedKeys() {
        let manager = LanguageManager(defaults: defaults)

        manager.setLanguage("zh-Hans")

        XCTAssertEqual(
            AppLocalization.format("settings.about.versionBuild", languageManager: manager, "1.2.3", "45"),
            "版本 1.2.3 (45)"
        )
        XCTAssertEqual(
            AppLocalization.format("settings.about.installedVersion", languageManager: manager, "1.2.3", "45"),
            "版本 1.2.3 (45)"
        )
    }

    @MainActor
    func testExplicitLanguageManagerResolvesSimplifiedChineseAboutStrings() {
        let manager = LanguageManager(defaults: defaults)

        manager.setLanguage("zh-Hans")

        XCTAssertEqual(AppLocalization.string("settings.about.title", languageManager: manager), "关于")
        XCTAssertEqual(AppLocalization.string("settings.about.updates", languageManager: manager), "更新")
        XCTAssertEqual(AppLocalization.string("settings.about.checkNow", languageManager: manager), "检查更新…")
        XCTAssertEqual(
            AppLocalization.string("settings.about.automaticChecks", languageManager: manager),
            "自动检查更新"
        )
        XCTAssertEqual(
            AppLocalization.string("settings.about.automaticChecks.description", languageManager: manager),
            "定期在后台检查新版本。"
        )
        XCTAssertEqual(
            AppLocalization.string("settings.about.updatesUnavailable", languageManager: manager),
            "此构建版本不支持检查更新。"
        )
        XCTAssertEqual(AppLocalization.string("settings.about.links", languageManager: manager), "链接")
        XCTAssertEqual(AppLocalization.string("settings.about.github", languageManager: manager), "GitHub")
        XCTAssertEqual(
            AppLocalization.string("settings.about.github.description", languageManager: manager),
            "查看源代码和发布版本。"
        )
        XCTAssertEqual(AppLocalization.string("settings.about.feedback", languageManager: manager), "反馈")
        XCTAssertEqual(
            AppLocalization.string("settings.about.feedback.description", languageManager: manager),
            "报告问题或提出改进建议。"
        )
        XCTAssertEqual(AppLocalization.string("settings.about.open", languageManager: manager), "打开")
    }

    @MainActor
    func testExplicitLanguageManagerResolvesModelsSettingsStrings() {
        let manager = LanguageManager(defaults: defaults)

        manager.setLanguage("zh-Hans")

        XCTAssertEqual(AppLocalization.string("settings.models.name", languageManager: manager), "名称")
        XCTAssertEqual(AppLocalization.string("settings.models.modelList", languageManager: manager), "模型列表")
        XCTAssertEqual(AppLocalization.string("settings.models.refreshModels", languageManager: manager), "刷新模型")
        XCTAssertEqual(AppLocalization.string("settings.models.connected", languageManager: manager), "已连接")
        XCTAssertEqual(AppLocalization.string("settings.models.retry", languageManager: manager), "重试")
        XCTAssertEqual(AppLocalization.string("settings.models.deleteEndpoint", languageManager: manager), "删除端点")
        XCTAssertEqual(AppLocalization.string("settings.models.addEndpoint", languageManager: manager), "添加端点")
        XCTAssertEqual(AppLocalization.string("settings.models.customModel", languageManager: manager), "自定义...")
        XCTAssertEqual(AppLocalization.string("settings.models.refresh.success", languageManager: manager), "模型已刷新。")
        XCTAssertEqual(AppLocalization.string("settings.models.status.untested", languageManager: manager), "未测试")
    }
}
