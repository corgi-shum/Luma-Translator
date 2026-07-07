import CoreGraphics
import XCTest
@testable import LumaTranslatorCore
import LumaTranslatorServices
@testable import LumaTranslatorAppCore

@MainActor
final class AppCoordinatorEnhancedTextCaptureTests: XCTestCase {
    nonisolated(unsafe) private var originalAppLanguage: Any?

    override func setUp() {
        super.setUp()
        originalAppLanguage = UserDefaults.standard.object(forKey: SettingsStore.Keys.appLanguage)
    }

    override func tearDown() {
        restore(originalAppLanguage, key: SettingsStore.Keys.appLanguage)
        super.tearDown()
    }

    func testSuccessfulStandardCaptureDoesNotAllowClipboardFallback() async {
        let captureProvider = RecordingTextCaptureProvider(results: [
            .success(text: "Hello", sourceAppName: "Notes", sourceBundleID: "com.apple.Notes", source: "axSelectedText")
        ])
        let translationProvider = RecordingTranslationProvider()
        let panel = RecordingPanel()
        let shortcuts = RecordingShortcutHandler()
        let coordinator = makeCoordinator(
            captureProvider: captureProvider,
            translationProvider: translationProvider,
            panel: panel,
            shortcuts: shortcuts
        )

        coordinator.start()
        await shortcuts.trigger(.globalTranslate)
        await waitUntil { panel.shownRequests.count == 1 }

        XCTAssertEqual(captureProvider.requests.map(\.allowsClipboardFallback), [false])
        XCTAssertEqual(translationProvider.requests.map(\.text), ["Hello"])
        XCTAssertEqual(panel.shownRequests.map(\.text), ["Hello"])
    }

    func testPanelReceivesResolvedRequestForDisplayAndRetry() async {
        let preferences = RecordingAppPreferences()
        preferences.translation = TranslationPreferencesSnapshot(
            sourceLanguage: "Auto Detect",
            primaryTargetLanguage: "Chinese",
            secondaryTargetLanguage: "English",
            modelName: "test-model",
            preserveTerms: true,
            systemPrompt: SettingsStore.Defaults.translationSystemPrompt
        )

        let captureProvider = RecordingTextCaptureProvider(results: [
            .success(
                text: "你好世界，这是中文测试。",
                sourceAppName: "Notes",
                sourceBundleID: "com.apple.Notes",
                source: "accessibility"
            )
        ])
        let translationProvider = RecordingTranslationProvider()
        translationProvider.resolvedRequestOverride = TranslationRequest(
            text: "你好世界，这是中文测试。",
            sourceLanguage: "Chinese",
            targetLanguage: "English",
            secondaryTargetLanguage: "English"
        )
        let panel = RecordingPanel()
        let shortcuts = RecordingShortcutHandler()
        let coordinator = makeCoordinator(
            captureProvider: captureProvider,
            translationProvider: translationProvider,
            panel: panel,
            shortcuts: shortcuts,
            preferences: preferences
        )

        coordinator.start()
        await shortcuts.trigger(.globalTranslate)
        await waitUntil { panel.shownRequests.count == 1 }

        XCTAssertEqual(translationProvider.requests.first?.sourceLanguage, "Auto Detect")
        XCTAssertEqual(translationProvider.requests.first?.targetLanguage, "Chinese")
        XCTAssertEqual(translationProvider.requests.first?.secondaryTargetLanguage, "English")
        XCTAssertEqual(panel.shownRequests.first?.sourceLanguage, "Chinese")
        XCTAssertEqual(panel.shownRequests.first?.targetLanguage, "English")
        XCTAssertEqual(panel.shownRequests.first?.secondaryTargetLanguage, "English")
    }

    func testFailurePromptsAndRetryEnablesClipboardFallback() async {
        let captureProvider = RecordingTextCaptureProvider(results: [
            .failure(reason: .selectionUnavailable, sourceAppName: "Notes", sourceBundleID: "com.apple.Notes"),
            .success(
                text: "Retry text", sourceAppName: "Notes", sourceBundleID: "com.apple.Notes", source: "clipboardCopy"),
        ])
        let translationProvider = RecordingTranslationProvider()
        let panel = RecordingPanel()
        let shortcuts = RecordingShortcutHandler()
        let prompt = RecordingEnhancedTextCapturePrompt(decision: .enableAndRetry)
        let preferences = RecordingAppPreferences()
        let coordinator = makeCoordinator(
            captureProvider: captureProvider,
            translationProvider: translationProvider,
            panel: panel,
            shortcuts: shortcuts,
            prompt: prompt,
            preferences: preferences
        )

        coordinator.start()
        await shortcuts.trigger(.globalTranslate)
        await waitUntil { panel.shownRequests.count == 1 }

        XCTAssertEqual(captureProvider.requests.map(\.allowsClipboardFallback), [false, true])
        XCTAssertEqual(prompt.presentationCount, 1)
        XCTAssertEqual(preferences.enhancedTextCaptureWrites, [true])
        XCTAssertEqual(translationProvider.requests.map(\.text), ["Retry text"])
        XCTAssertEqual(panel.shownRequests.map(\.text), ["Retry text"])
    }

    func testFailureDeclineDoesNotTranslate() async {
        let captureProvider = RecordingTextCaptureProvider(results: [
            .failure(reason: .selectionUnavailable, sourceAppName: "Notes", sourceBundleID: "com.apple.Notes")
        ])
        let translationProvider = RecordingTranslationProvider()
        let panel = RecordingPanel()
        let shortcuts = RecordingShortcutHandler()
        let prompt = RecordingEnhancedTextCapturePrompt(decision: .decline)
        let coordinator = makeCoordinator(
            captureProvider: captureProvider,
            translationProvider: translationProvider,
            panel: panel,
            shortcuts: shortcuts,
            prompt: prompt
        )

        coordinator.start()
        await shortcuts.trigger(.globalTranslate)
        await waitUntil { prompt.presentationCount == 1 }

        XCTAssertEqual(captureProvider.requests.map(\.allowsClipboardFallback), [false])
        XCTAssertEqual(prompt.presentationCount, 1)
        XCTAssertTrue(translationProvider.requests.isEmpty)
        XCTAssertTrue(panel.shownRequests.isEmpty)
    }

    func testAccessibilityPermissionFailureDoesNotPromptOrRetry() async {
        let captureProvider = RecordingTextCaptureProvider(results: [
            .failure(reason: .accessibilityPermissionMissing, sourceAppName: "Notes", sourceBundleID: "com.apple.Notes")
        ])
        let translationProvider = RecordingTranslationProvider()
        let panel = RecordingPanel()
        let shortcuts = RecordingShortcutHandler()
        let prompt = RecordingEnhancedTextCapturePrompt(decision: .enableAndRetry)
        let coordinator = makeCoordinator(
            captureProvider: captureProvider,
            translationProvider: translationProvider,
            panel: panel,
            shortcuts: shortcuts,
            prompt: prompt
        )

        coordinator.start()
        await shortcuts.trigger(.globalTranslate)
        await waitUntil { captureProvider.requests.count == 1 }

        XCTAssertEqual(captureProvider.requests.map(\.allowsClipboardFallback), [false])
        XCTAssertEqual(prompt.presentationCount, 0)
        XCTAssertTrue(translationProvider.requests.isEmpty)
        XCTAssertTrue(panel.shownRequests.isEmpty)
    }

    func testMalformedCaptureResultDoesNotPromptTranslateOrShowOperationError() async {
        let malformedResult = TextCaptureResult(
            text: nil,
            sourceAppName: nil,
            sourceBundleID: nil,
            source: "none",
            failureReason: nil
        )
        let captureProvider = RecordingTextCaptureProvider(results: [malformedResult])
        let translationProvider = RecordingTranslationProvider()
        let panel = RecordingPanel()
        let shortcuts = RecordingShortcutHandler()
        let prompt = RecordingEnhancedTextCapturePrompt(decision: .enableAndRetry)
        let operationErrorPresenter = RecordingOperationErrorPresenter()
        let coordinator = makeCoordinator(
            captureProvider: captureProvider,
            translationProvider: translationProvider,
            panel: panel,
            shortcuts: shortcuts,
            prompt: prompt,
            operationErrorPresenter: operationErrorPresenter
        )

        coordinator.start()
        await shortcuts.trigger(.globalTranslate)
        await waitUntil { captureProvider.requests.count == 1 }

        XCTAssertEqual(prompt.presentationCount, 0)
        XCTAssertTrue(translationProvider.requests.isEmpty)
        XCTAssertTrue(panel.shownRequests.isEmpty)
        XCTAssertTrue(operationErrorPresenter.shownErrors.isEmpty)
    }

    func testAccessibilityPermissionFailureShowsOperationError() async {
        let captureProvider = RecordingTextCaptureProvider(results: [
            .failure(reason: .accessibilityPermissionMissing, sourceAppName: "Notes", sourceBundleID: "com.apple.Notes")
        ])
        let translationProvider = RecordingTranslationProvider()
        let panel = RecordingPanel()
        let shortcuts = RecordingShortcutHandler()
        let operationErrors = RecordingOperationErrorPresenter()
        let coordinator = makeCoordinator(
            captureProvider: captureProvider,
            translationProvider: translationProvider,
            panel: panel,
            shortcuts: shortcuts,
            operationErrorPresenter: operationErrors
        )

        coordinator.start()
        await shortcuts.trigger(.globalTranslate)
        await waitUntil { operationErrors.shownErrors.count == 1 }

        XCTAssertEqual(operationErrors.shownErrors, [.accessibilityPermissionMissing])
        XCTAssertTrue(translationProvider.requests.isEmpty)
        XCTAssertTrue(panel.shownRequests.isEmpty)
    }

    func testDeclinedEnhancedCaptureShowsNoSelectionOperationError() async {
        let captureProvider = RecordingTextCaptureProvider(results: [
            .failure(reason: .selectionUnavailable, sourceAppName: "Notes", sourceBundleID: "com.apple.Notes")
        ])
        let translationProvider = RecordingTranslationProvider()
        let panel = RecordingPanel()
        let shortcuts = RecordingShortcutHandler()
        let prompt = RecordingEnhancedTextCapturePrompt(decision: .decline)
        let operationErrors = RecordingOperationErrorPresenter()
        let coordinator = makeCoordinator(
            captureProvider: captureProvider,
            translationProvider: translationProvider,
            panel: panel,
            shortcuts: shortcuts,
            prompt: prompt,
            operationErrorPresenter: operationErrors
        )

        coordinator.start()
        await shortcuts.trigger(.globalTranslate)
        await waitUntil { operationErrors.shownErrors.count == 1 }

        XCTAssertEqual(prompt.presentationCount, 1)
        XCTAssertEqual(operationErrors.shownErrors, [.noSelection])
        XCTAssertTrue(translationProvider.requests.isEmpty)
        XCTAssertTrue(panel.shownRequests.isEmpty)
    }

    func testCancelledEnhancedCapturePromptDoesNotShowOperationErrorOrTranslate() async {
        let captureProvider = RecordingTextCaptureProvider(results: [
            .failure(reason: .selectionUnavailable, sourceAppName: "Notes", sourceBundleID: "com.apple.Notes")
        ])
        let translationProvider = RecordingTranslationProvider()
        let panel = RecordingPanel()
        let shortcuts = RecordingShortcutHandler()
        let prompt = RecordingEnhancedTextCapturePrompt(decision: .cancelled)
        let operationErrors = RecordingOperationErrorPresenter()
        let coordinator = makeCoordinator(
            captureProvider: captureProvider,
            translationProvider: translationProvider,
            panel: panel,
            shortcuts: shortcuts,
            prompt: prompt,
            operationErrorPresenter: operationErrors
        )

        coordinator.start()
        await shortcuts.trigger(.globalTranslate)
        await waitUntil { prompt.presentationCount == 1 }

        XCTAssertEqual(captureProvider.requests.map(\.allowsClipboardFallback), [false])
        XCTAssertEqual(prompt.presentationCount, 1)
        XCTAssertTrue(translationProvider.requests.isEmpty)
        XCTAssertTrue(panel.shownRequests.isEmpty)
        XCTAssertTrue(operationErrors.shownErrors.isEmpty)
    }

    func testEnhancedCaptureAlreadyEnabledDoesNotPromptAndShowsClipboardFallbackError() async {
        let preferences = RecordingAppPreferences()
        preferences.enhancedTextCapture = true

        let captureProvider = RecordingTextCaptureProvider(results: [
            .failure(reason: .clipboardFallbackUnavailable, sourceAppName: "Notes", sourceBundleID: "com.apple.Notes")
        ])
        let translationProvider = RecordingTranslationProvider()
        let panel = RecordingPanel()
        let shortcuts = RecordingShortcutHandler()
        let prompt = RecordingEnhancedTextCapturePrompt(decision: .enableAndRetry)
        let operationErrors = RecordingOperationErrorPresenter()
        let coordinator = makeCoordinator(
            captureProvider: captureProvider,
            translationProvider: translationProvider,
            panel: panel,
            shortcuts: shortcuts,
            prompt: prompt,
            operationErrorPresenter: operationErrors,
            preferences: preferences
        )

        coordinator.start()
        await shortcuts.trigger(.globalTranslate)
        await waitUntil { operationErrors.shownErrors.count == 1 }

        XCTAssertEqual(captureProvider.requests.map(\.allowsClipboardFallback), [true])
        XCTAssertEqual(prompt.presentationCount, 0)
        XCTAssertEqual(operationErrors.shownErrors, [.clipboardFallbackUnavailable])
        XCTAssertTrue(translationProvider.requests.isEmpty)
        XCTAssertTrue(panel.shownRequests.isEmpty)
    }

    func testSuccessfulCaptureDismissesOperationErrorPresenter() async {
        let captureProvider = RecordingTextCaptureProvider(results: [
            .success(text: "Hello", sourceAppName: "Notes", sourceBundleID: "com.apple.Notes", source: "axSelectedText")
        ])
        let translationProvider = RecordingTranslationProvider()
        let panel = RecordingPanel()
        let shortcuts = RecordingShortcutHandler()
        let operationErrors = RecordingOperationErrorPresenter()
        let coordinator = makeCoordinator(
            captureProvider: captureProvider,
            translationProvider: translationProvider,
            panel: panel,
            shortcuts: shortcuts,
            operationErrorPresenter: operationErrors
        )

        coordinator.start()
        await shortcuts.trigger(.globalTranslate)
        await waitUntil { panel.shownRequests.count == 1 }

        XCTAssertEqual(operationErrors.dismissCount, 1)
        XCTAssertTrue(operationErrors.shownErrors.isEmpty)
    }

    func testEnhancedCaptureRetrySuccessDismissesOperationErrorPresenter() async {
        let captureProvider = RecordingTextCaptureProvider(results: [
            .failure(reason: .selectionUnavailable, sourceAppName: "Notes", sourceBundleID: "com.apple.Notes"),
            .success(
                text: "Retry text", sourceAppName: "Notes", sourceBundleID: "com.apple.Notes", source: "clipboardCopy"),
        ])
        let translationProvider = RecordingTranslationProvider()
        let panel = RecordingPanel()
        let shortcuts = RecordingShortcutHandler()
        let prompt = RecordingEnhancedTextCapturePrompt(decision: .enableAndRetry)
        let operationErrors = RecordingOperationErrorPresenter()
        let coordinator = makeCoordinator(
            captureProvider: captureProvider,
            translationProvider: translationProvider,
            panel: panel,
            shortcuts: shortcuts,
            prompt: prompt,
            operationErrorPresenter: operationErrors
        )

        coordinator.start()
        await shortcuts.trigger(.globalTranslate)
        await waitUntil { panel.shownRequests.count == 1 }

        XCTAssertEqual(operationErrors.dismissCount, 1)
        XCTAssertTrue(operationErrors.shownErrors.isEmpty)
    }

    func testMissingRequiredAPIKeyShowsModelSettingsOperationError() async {
        let captureProvider = RecordingTextCaptureProvider(results: [
            .success(text: "Hello", sourceAppName: "Notes", sourceBundleID: "com.apple.Notes", source: "axSelectedText")
        ])
        let translationProvider = RecordingTranslationProvider()
        let panel = RecordingPanel()
        let shortcuts = RecordingShortcutHandler()
        let operationErrors = RecordingOperationErrorPresenter()
        let modelChecker = RecordingModelConfigurationChecker()
        modelChecker.missingRequiredAPIKey = true
        let coordinator = makeCoordinator(
            captureProvider: captureProvider,
            translationProvider: translationProvider,
            panel: panel,
            shortcuts: shortcuts,
            operationErrorPresenter: operationErrors,
            modelConfigurationChecker: modelChecker
        )

        coordinator.start()
        await shortcuts.trigger(.globalTranslate)
        await waitUntil { operationErrors.shownErrors.count == 1 }

        XCTAssertEqual(modelChecker.checkCount, 1)
        XCTAssertEqual(operationErrors.shownErrors, [.modelSettingsIncomplete])
        XCTAssertTrue(translationProvider.requests.isEmpty)
        XCTAssertTrue(panel.shownRequests.isEmpty)
    }

    func testModelPreflightPassStartsTranslation() async {
        let captureProvider = RecordingTextCaptureProvider(results: [
            .success(text: "Hello", sourceAppName: "Notes", sourceBundleID: "com.apple.Notes", source: "axSelectedText")
        ])
        let translationProvider = RecordingTranslationProvider()
        let panel = RecordingPanel()
        let shortcuts = RecordingShortcutHandler()
        let operationErrors = RecordingOperationErrorPresenter()
        let modelChecker = RecordingModelConfigurationChecker()
        modelChecker.missingRequiredAPIKey = false
        let coordinator = makeCoordinator(
            captureProvider: captureProvider,
            translationProvider: translationProvider,
            panel: panel,
            shortcuts: shortcuts,
            operationErrorPresenter: operationErrors,
            modelConfigurationChecker: modelChecker
        )

        coordinator.start()
        await shortcuts.trigger(.globalTranslate)
        await waitUntil { panel.shownRequests.count == 1 }

        XCTAssertEqual(modelChecker.checkCount, 1)
        XCTAssertEqual(operationErrors.dismissCount, 1)
        XCTAssertEqual(translationProvider.requests.map(\.text), ["Hello"])
    }

    func testModelPreflightReportsMissingRequiredBlankAPIKey() throws {
        let defaults = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: defaultsSuiteName) }
        let endpointStore = ModelEndpointStore(defaults: defaults)
        let keychain = RecordingKeychainProvider()
        let endpoint = makeEndpoint(allowsEmptyAPIKey: false)
        try endpointStore.saveEndpoints([endpoint], activeID: endpoint.id)
        keychain.values[endpoint.apiKeyReference] = "  \n"
        let preflight = ModelConfigurationPreflight(
            endpointStore: endpointStore,
            keychainService: keychain
        )

        XCTAssertTrue(preflight.activeEndpointMissingRequiredAPIKey())
    }

    func testModelPreflightReportsMissingRequiredDefaultEndpointAPIKey() throws {
        let defaults = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: defaultsSuiteName) }
        let endpointStore = ModelEndpointStore(defaults: defaults)
        let keychain = RecordingKeychainProvider()
        let preflight = ModelConfigurationPreflight(
            endpointStore: endpointStore,
            keychainService: keychain
        )

        XCTAssertTrue(preflight.activeEndpointMissingRequiredAPIKey())
    }

    func testModelPreflightAcceptsLegacyDefaultAPIKeyForMigratedEndpoint() throws {
        let defaults = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: defaultsSuiteName) }
        let endpointStore = ModelEndpointStore(defaults: defaults)
        let keychain = RecordingKeychainProvider()
        keychain.defaultValue = "legacy-key"
        let preflight = ModelConfigurationPreflight(
            endpointStore: endpointStore,
            keychainService: keychain
        )

        XCTAssertFalse(preflight.activeEndpointMissingRequiredAPIKey())
    }

    func testModelPreflightAllowsEmptyAPIKeyEndpoint() throws {
        let defaults = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: defaultsSuiteName) }
        let endpointStore = ModelEndpointStore(defaults: defaults)
        let keychain = RecordingKeychainProvider()
        let endpoint = makeEndpoint(allowsEmptyAPIKey: true)
        try endpointStore.saveEndpoints([endpoint], activeID: endpoint.id)
        let preflight = ModelConfigurationPreflight(
            endpointStore: endpointStore,
            keychainService: keychain
        )

        XCTAssertFalse(preflight.activeEndpointMissingRequiredAPIKey())
    }

    func testEnhancedTextCapturePromptCopyUsesEnglishFallbackLiterals() {
        let copy = EnhancedTextCapturePromptCopy(preferredLanguages: ["en-US"])

        XCTAssertEqual(copy.title, "Enable Enhanced Text Capture?")
        XCTAssertEqual(
            copy.message,
            "The current app does not expose selected text through Accessibility. Luma Translator can temporarily use Copy when regular capture fails. This improves compatibility but may briefly affect clipboard contents."
        )
        XCTAssertEqual(copy.enableAndRetryButton, "Enable and Retry")
        XCTAssertEqual(copy.declineButton, "Not Now")
        XCTAssertNotEqual(copy.title, "selection.enhancedTextCapture.prompt.title")
        XCTAssertNotEqual(copy.message, "selection.enhancedTextCapture.prompt.message")
        XCTAssertNotEqual(copy.enableAndRetryButton, "selection.enhancedTextCapture.prompt.enableAndRetry")
        XCTAssertNotEqual(copy.declineButton, "selection.enhancedTextCapture.prompt.decline")
    }

    func testEnhancedTextCapturePromptCopyDoesNotReplaceValidLocalizationWithFallback() {
        UserDefaults.standard.set("en", forKey: SettingsStore.Keys.appLanguage)

        let copy = EnhancedTextCapturePromptCopy(preferredLanguages: ["zh-Hans-US"])

        XCTAssertEqual(copy.title, "Enable Enhanced Text Capture?")
        XCTAssertEqual(
            copy.message,
            "The current app does not expose selected text through Accessibility. Luma Translator can temporarily use Copy when regular capture fails. This improves compatibility but may briefly affect clipboard contents."
        )
        XCTAssertEqual(copy.enableAndRetryButton, "Enable and Retry")
        XCTAssertEqual(copy.declineButton, "Not Now")
    }

    private func makeCoordinator(
        captureProvider: RecordingTextCaptureProvider,
        translationProvider: RecordingTranslationProvider,
        panel: RecordingPanel,
        shortcuts: RecordingShortcutHandler,
        prompt: RecordingEnhancedTextCapturePrompt = RecordingEnhancedTextCapturePrompt(decision: .decline),
        operationErrorPresenter: RecordingOperationErrorPresenter = RecordingOperationErrorPresenter(),
        modelConfigurationChecker: RecordingModelConfigurationChecker = RecordingModelConfigurationChecker(),
        preferences: RecordingAppPreferences = RecordingAppPreferences()
    ) -> AppCoordinator {
        let captureWorkflow = CaptureWorkflow(
            textCaptureProvider: captureProvider,
            capturePreferences: preferences,
            enhancedTextCapturePrompt: prompt
        )
        let translationSessionCoordinator = TranslationSessionCoordinator(
            translationProvider: translationProvider,
            translationPreferences: preferences,
            modelConfigurationChecker: modelConfigurationChecker,
            operationErrorPresenter: operationErrorPresenter,
            panel: panel
        )
        return AppCoordinator(
            captureWorkflow: captureWorkflow,
            translationSessionCoordinator: translationSessionCoordinator,
            panel: panel,
            shortcutManager: shortcuts,
            ignoredAppsManager: AllowingIgnoredAppsChecker(),
            operationErrorPresenter: operationErrorPresenter,
            frontmostApplication: { nil }
        )
    }

    nonisolated private func restore(_ value: Any?, key: String) {
        if let value {
            UserDefaults.standard.set(value, forKey: key)
        } else {
            UserDefaults.standard.removeObject(forKey: key)
        }
    }

    private var defaultsSuiteName: String {
        "AppCoordinatorEnhancedTextCaptureTests.\(name)"
    }

    private func makeIsolatedDefaults() -> UserDefaults {
        let defaults = UserDefaults(suiteName: defaultsSuiteName)!
        defaults.removePersistentDomain(forName: defaultsSuiteName)
        return defaults
    }

    private func makeEndpoint(allowsEmptyAPIKey: Bool) -> ModelEndpoint {
        ModelEndpoint(
            displayName: "Test",
            providerKind: .openAICompatible,
            baseURL: "https://example.test/v1",
            defaultModel: "test-model",
            allowsEmptyAPIKey: allowsEmptyAPIKey
        )
    }

    private func waitUntil(
        timeoutNanoseconds: UInt64 = 1_000_000_000,
        condition: @escaping @MainActor () -> Bool
    ) async {
        let deadline = ContinuousClock.now.advanced(by: .nanoseconds(Int64(timeoutNanoseconds)))
        while !condition() {
            if ContinuousClock.now >= deadline {
                XCTFail("Timed out waiting for async coordinator work")
                return
            }
            try? await Task.sleep(nanoseconds: 5_000_000)
        }
    }
}

private final class RecordingAppPreferences:
    CapturePreferencesReading,
    CapturePreferencesWriting,
    TranslationPreferencesReading,
    @unchecked Sendable
{
    var enhancedTextCapture = false
    var translation = TranslationPreferencesSnapshot(
        sourceLanguage: "English",
        primaryTargetLanguage: "Chinese",
        secondaryTargetLanguage: "English",
        modelName: "test-model",
        preserveTerms: true,
        systemPrompt: SettingsStore.Defaults.translationSystemPrompt
    )
    private(set) var enhancedTextCaptureWrites: [Bool] = []

    func captureSnapshot() -> CapturePreferencesSnapshot {
        CapturePreferencesSnapshot(enhancedTextCapture: enhancedTextCapture)
    }

    func setEnhancedTextCapture(_ enabled: Bool) {
        enhancedTextCaptureWrites.append(enabled)
        enhancedTextCapture = enabled
    }

    func translationSnapshot() -> TranslationPreferencesSnapshot {
        translation
    }
}

private final class RecordingTextCaptureProvider: TextCaptureProvider, @unchecked Sendable {
    private(set) var requests: [TextCaptureRequest] = []
    private var results: [TextCaptureResult]

    init(results: [TextCaptureResult]) {
        self.results = results
    }

    func captureSelectedText(_ request: TextCaptureRequest) async -> TextCaptureResult {
        requests.append(request)
        return results.removeFirst()
    }
}

private final class RecordingTranslationProvider: TranslationProvider, TranslationRequestResolving {
    private(set) var requests: [TranslationRequest] = []
    var resolvedRequestOverride: TranslationRequest?

    func resolvedRequest(_ request: TranslationRequest) -> TranslationRequest {
        resolvedRequestOverride ?? request
    }

    func translate(_ request: TranslationRequest) -> AsyncStream<TranslationStreamEvent> {
        requests.append(request)
        return AsyncStream { continuation in
            continuation.yield(.token("Translated"))
            continuation.finish()
        }
    }
}

@MainActor
private final class RecordingPanel: TranslationPanelProtocol {
    private(set) var shownRequests: [TranslationRequest] = []

    func showTranslation(
        session: any TranslationSessionControlling,
        stream: AsyncStream<TranslationStreamEvent>,
        anchor: CGPoint?
    ) {
        shownRequests.append(session.request)
    }

    func hide() {}
    func retranslateCurrentSession() {}
}

@MainActor
private final class RecordingShortcutHandler: ShortcutHandling {
    private var handlers: [ShortcutManager.ShortcutSlot: () -> Void] = [:]

    func setHandler(for slot: ShortcutManager.ShortcutSlot, action: @escaping () -> Void) {
        handlers[slot] = action
    }

    func activateGlobalMonitors() {}
    func deactivateGlobalMonitors() {}

    func trigger(_ slot: ShortcutManager.ShortcutSlot) async {
        handlers[slot]?()
        await Task.yield()
    }
}

private final class AllowingIgnoredAppsChecker: IgnoredAppChecking {
    func isIgnored(bundleID: String) -> Bool { false }
}

private final class RecordingEnhancedTextCapturePrompt: EnhancedTextCapturePrompting {
    private let decision: EnhancedTextCapturePromptDecision
    private(set) var presentationCount = 0

    init(decision: EnhancedTextCapturePromptDecision) {
        self.decision = decision
    }

    func promptToEnableEnhancedTextCapture() async -> EnhancedTextCapturePromptDecision {
        presentationCount += 1
        return decision
    }
}

private final class RecordingModelConfigurationChecker: ModelConfigurationChecking, @unchecked Sendable {
    var missingRequiredAPIKey = false
    private(set) var checkCount = 0

    func activeEndpointMissingRequiredAPIKey() -> Bool {
        checkCount += 1
        return missingRequiredAPIKey
    }
}

private final class RecordingKeychainProvider: KeychainProvider, @unchecked Sendable {
    var values: [String: String] = [:]
    var defaultValue: String?

    func contains(account: String) -> Bool {
        values[account] != nil
    }

    func retrieve() -> String? {
        defaultValue
    }

    func retrieve(account: String) -> String? {
        values[account]
    }
}

@MainActor
private final class RecordingOperationErrorPresenter: OperationErrorPresenting {
    private(set) var shownErrors: [AppOperationErrorPresentation] = []
    private(set) var dismissCount = 0

    func showOperationError(_ error: AppOperationErrorPresentation) {
        shownErrors.append(error)
    }

    func dismissOperationError() {
        dismissCount += 1
    }
}
