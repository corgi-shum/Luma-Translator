import LumaTranslatorCore

@MainActor
public final class TranslationSessionCoordinator {
    private let translationProvider: any TranslationProvider
    private let translationPreferences: any TranslationPreferencesReading
    private let targetLanguageWriter: (any TranslationPreferencesWriting)?
    private let modelSelectionProvider: (any TranslationModelSelectionProviding)?
    private let modelConfigurationChecker: any ModelConfigurationChecking
    private let operationErrorPresenter: any OperationErrorPresenting
    private let panel: any TranslationPanelProtocol
    private let onTranslationCompleted: ((CompletedTranslation) -> Void)?
    private var currentSession: TranslationSession?

    public init(
        translationProvider: any TranslationProvider,
        translationPreferences: any TranslationPreferencesReading,
        targetLanguageWriter: (any TranslationPreferencesWriting)? = nil,
        modelSelectionProvider: (any TranslationModelSelectionProviding)? = nil,
        modelConfigurationChecker: any ModelConfigurationChecking,
        operationErrorPresenter: any OperationErrorPresenting,
        panel: any TranslationPanelProtocol,
        onTranslationCompleted: ((CompletedTranslation) -> Void)? = nil
    ) {
        self.translationProvider = translationProvider
        self.translationPreferences = translationPreferences
        self.targetLanguageWriter =
            targetLanguageWriter ?? (translationPreferences as? any TranslationPreferencesWriting)
        self.modelSelectionProvider = modelSelectionProvider
        self.modelConfigurationChecker = modelConfigurationChecker
        self.operationErrorPresenter = operationErrorPresenter
        self.panel = panel
        self.onTranslationCompleted = onTranslationCompleted
    }

    public func start(captured result: TextCaptureResult) {
        guard let text = result.text else { return }
        guard !modelConfigurationChecker.activeEndpointMissingRequiredAPIKey() else {
            operationErrorPresenter.showOperationError(.modelSettingsIncomplete)
            return
        }

        let preferences = translationPreferences.translationSnapshot()
        let initialRequest = TranslationRequest(
            text: text,
            sourceLanguage: preferences.sourceLanguage,
            targetLanguage: preferences.primaryTargetLanguage,
            secondaryTargetLanguage: preferences.secondaryTargetLanguage,
            modelName: nil,
            preserveTerms: preferences.preserveTerms,
            systemPrompt: preferences.systemPrompt
        )
        let frozenRequest =
            (translationProvider as? any TranslationRequestFreezing)?
            .frozenRequest(initialRequest)
            ?? initialRequest
        let snapshot = TranslationSessionSnapshot(request: frozenRequest)
        currentSession?.cancel()
        let session = TranslationSession(
            snapshot: snapshot,
            provider: translationProvider,
            targetLanguageWriter: self.targetLanguageWriter,
            modelSelectionProvider: modelSelectionProvider,
            onTranslationCompleted: onTranslationCompleted
        )
        currentSession = session
        let stream = session.start()

        operationErrorPresenter.dismissOperationError()
        panel.showTranslation(session: session, stream: stream, anchor: nil)
    }
}
