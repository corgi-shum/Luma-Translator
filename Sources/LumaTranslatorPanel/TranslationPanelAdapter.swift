import AppKit
import LumaTranslatorCore

private enum TranslationPanelTargetLanguage: String, CaseIterable {
    case chinese = "Chinese"
    case english = "English"
    case japanese = "Japanese"
    case korean = "Korean"
}

/// Adapts LumaTranslatorPanel's concrete types to the TranslationPanelProtocol.
@MainActor
public final class TranslationPanelAdapter: TranslationPanelProtocol {
    private let panelPreferences: any PanelPreferencesReading
    private let clipboard: any ClipboardWriting
    private let presentsPanel: Bool
    private let onOpenSettings: (() -> Void)?
    private let onOpenModelSettings: (() -> Void)?
    private let modelSelectionProvider: (any TranslationModelMenuStateProviding)?
    private let viewModel = TranslationPanelViewModel()
    private var currentSession: (any TranslationSessionControlling)?
    private lazy var controller = FloatingTranslationPanelController(
        viewModel: viewModel,
        onRetranslate: { [weak self] in
            self?.retranslateCurrentSession()
        },
        onOpenSettings: onOpenSettings,
        onOpenModelSettings: onOpenModelSettings,
        modelMenuState: { [weak self] in
            self?.modelSelectionProvider?.modelMenuState()
        },
        onModelChange: { [weak self] modelName in
            self?.changeModel(modelName)
        },
        onTargetLanguageChange: { [weak self] languageRawValue in
            self?.changeTargetLanguage(languageRawValue)
        },
        onDismiss: { [weak self] in
            self?.currentSession = nil
        }
    )

    public init(
        panelPreferences: any PanelPreferencesReading,
        clipboard: any ClipboardWriting,
        presentsPanel: Bool = true,
        onOpenSettings: (() -> Void)? = nil,
        onOpenModelSettings: (() -> Void)? = nil,
        modelSelectionProvider: (any TranslationModelMenuStateProviding)? = nil
    ) {
        self.panelPreferences = panelPreferences
        self.clipboard = clipboard
        self.presentsPanel = presentsPanel
        self.onOpenSettings = onOpenSettings
        self.onOpenModelSettings = onOpenModelSettings ?? onOpenSettings
        self.modelSelectionProvider = modelSelectionProvider
        viewModel.onStreamCompleted = { [weak self] text in
            guard let self,
                self.panelPreferences.panelSnapshot().automaticallyCopyTranslation,
                !text.isEmpty
            else { return }
            self.clipboard.write(text)
        }
    }

    public func showTranslation(
        session: any TranslationSessionControlling,
        stream: AsyncStream<TranslationStreamEvent>,
        anchor: CGPoint?
    ) {
        currentSession = session
        let keepPosition = PanelRetriggerPolicy.shouldKeepPosition(isPinned: viewModel.isPinned)
        viewModel.resetForNewStream(keepPin: true)
        viewModel.setOriginalText(session.request.text)
        if presentsPanel {
            controller.present(
                anchor: anchor ?? NSEvent.mouseLocation,
                keepPosition: keepPosition
            )
        }
        viewModel.startRealStream(stream)
    }

    public func hide() {
        currentSession = nil
        controller.dismiss(cancelStream: true)
    }

    public func retranslateCurrentSession() {
        guard let currentSession else { return }
        restartTranslation(stream: currentSession.retry(), originalText: currentSession.request.text)
    }

    private func changeTargetLanguage(_ languageRawValue: String) {
        guard let targetLanguage = TranslationPanelTargetLanguage(rawValue: languageRawValue) else {
            return
        }
        guard let currentSession else { return }
        let stream = currentSession.changeTargetLanguage(to: targetLanguage.rawValue)
        restartTranslation(stream: stream, originalText: currentSession.request.text)
    }

    private func changeModel(_ modelName: String) {
        guard let currentSession,
            let stream = currentSession.changeModel(to: modelName)
        else { return }
        restartTranslation(stream: stream, originalText: currentSession.request.text)
    }

    private func restartTranslation(
        stream: AsyncStream<TranslationStreamEvent>,
        originalText: String
    ) {
        viewModel.beginActionRowRetirementIfNeeded()
        viewModel.prepareForRetranslation(keepPin: true)
        viewModel.setOriginalText(originalText)
        if presentsPanel {
            controller.restartInPlace()
        }
        viewModel.startRealStream(stream)
    }
}

#if DEBUG
    extension TranslationPanelAdapter {
        public func retranslateForTesting() {
            retranslateCurrentSession()
        }

        public func changeTargetLanguageForTesting(_ languageRawValue: String) {
            changeTargetLanguage(languageRawValue)
        }

        public func changeModelForTesting(_ modelName: String) {
            changeModel(modelName)
        }

        public func openSettingsForTesting() {
            onOpenSettings?()
        }

        public var isPinnedForTesting: Bool {
            viewModel.isPinned
        }

        public func setPinnedForTesting(_ isPinned: Bool) {
            viewModel.isPinned = isPinned
        }
    }
#endif
