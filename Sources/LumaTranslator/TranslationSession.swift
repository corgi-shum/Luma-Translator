import Foundation
import LumaTranslatorCore

public struct CompletedTranslation: Equatable, Sendable {
    public let originalText: String
    public let translatedText: String
    public let sourceLanguage: String
    public let targetLanguage: String
    public let modelName: String
    public let provider: String

    public init(
        originalText: String,
        translatedText: String,
        sourceLanguage: String,
        targetLanguage: String,
        modelName: String,
        provider: String
    ) {
        self.originalText = originalText
        self.translatedText = translatedText
        self.sourceLanguage = sourceLanguage
        self.targetLanguage = targetLanguage
        self.modelName = modelName
        self.provider = provider
    }
}

public struct TranslationSessionSnapshot: Equatable, Sendable {
    public let text: String
    public let sourceLanguage: String
    public let targetLanguage: String
    public let secondaryTargetLanguage: String
    public let modelName: String
    public let preserveTerms: Bool
    public let systemPrompt: String?
    public let endpoint: ModelEndpoint?

    public init(
        text: String,
        sourceLanguage: String,
        targetLanguage: String,
        secondaryTargetLanguage: String,
        modelName: String,
        preserveTerms: Bool,
        systemPrompt: String? = nil,
        endpoint: ModelEndpoint? = nil
    ) {
        self.text = text
        self.sourceLanguage = sourceLanguage
        self.targetLanguage = targetLanguage
        self.secondaryTargetLanguage = secondaryTargetLanguage
        self.modelName = modelName
        self.preserveTerms = preserveTerms
        self.systemPrompt = systemPrompt
        self.endpoint = endpoint
    }

    public func changingTargetLanguage(to targetLanguage: String) -> Self {
        Self(
            text: text,
            sourceLanguage: sourceLanguage,
            targetLanguage: targetLanguage,
            secondaryTargetLanguage: secondaryTargetLanguage,
            modelName: modelName,
            preserveTerms: preserveTerms,
            systemPrompt: systemPrompt,
            endpoint: endpoint
        )
    }

    public func changingModel(to modelName: String) -> Self {
        Self(
            text: text,
            sourceLanguage: sourceLanguage,
            targetLanguage: targetLanguage,
            secondaryTargetLanguage: secondaryTargetLanguage,
            modelName: modelName,
            preserveTerms: preserveTerms,
            systemPrompt: systemPrompt,
            endpoint: endpoint
        )
    }

    public var request: TranslationRequest {
        TranslationRequest(
            text: text,
            sourceLanguage: sourceLanguage,
            targetLanguage: targetLanguage,
            secondaryTargetLanguage: secondaryTargetLanguage,
            modelName: modelName,
            preserveTerms: preserveTerms,
            systemPrompt: systemPrompt,
            endpoint: endpoint
        )
    }

    public init(request: TranslationRequest) {
        self.init(
            text: request.text,
            sourceLanguage: request.sourceLanguage,
            targetLanguage: request.targetLanguage,
            secondaryTargetLanguage: request.secondaryTargetLanguage
                ?? SettingsStore.Defaults.secondaryTargetLanguage,
            modelName: request.modelName ?? SettingsStore.Defaults.modelName,
            preserveTerms: request.preserveTerms ?? SettingsStore.Defaults.preserveTerms,
            systemPrompt: request.systemPrompt,
            endpoint: request.endpoint
        )
    }
}

@MainActor
public final class TranslationSession: TranslationSessionControlling {
    public private(set) var snapshot: TranslationSessionSnapshot

    private let provider: any TranslationProvider
    private let targetLanguageWriter: (any TranslationPreferencesWriting)?
    private let modelSelectionProvider: (any TranslationModelSelectionProviding)?
    private let onTranslationCompleted: ((CompletedTranslation) -> Void)?
    private var activeTask: Task<Void, Never>?
    private var generation = 0

    public init(
        snapshot: TranslationSessionSnapshot,
        provider: any TranslationProvider,
        targetLanguageWriter: (any TranslationPreferencesWriting)? = nil,
        modelSelectionProvider: (any TranslationModelSelectionProviding)? = nil,
        onTranslationCompleted: ((CompletedTranslation) -> Void)? = nil
    ) {
        self.snapshot = snapshot
        self.provider = provider
        self.targetLanguageWriter = targetLanguageWriter
        self.modelSelectionProvider = modelSelectionProvider
        self.onTranslationCompleted = onTranslationCompleted
    }

    public var request: TranslationRequest {
        let rawRequest = snapshot.request
        return (provider as? any TranslationRequestResolving)?.resolvedRequest(rawRequest) ?? rawRequest
    }

    public func start() -> AsyncStream<TranslationStreamEvent> {
        beginTranslation()
    }

    public func retry() -> AsyncStream<TranslationStreamEvent> {
        beginTranslation()
    }

    public func changeTargetLanguage(
        to targetLanguage: String
    ) -> AsyncStream<TranslationStreamEvent> {
        targetLanguageWriter?.setPrimaryTargetLanguage(targetLanguage)
        snapshot = snapshot.changingTargetLanguage(to: targetLanguage)
        return beginTranslation()
    }

    public func changeModel(to modelName: String) -> AsyncStream<TranslationStreamEvent>? {
        if let modelSelectionProvider {
            guard (try? modelSelectionProvider.selectModel(named: modelName)) == true else {
                return nil
            }
        }
        snapshot = snapshot.changingModel(to: modelName)
        return beginTranslation()
    }

    public func cancel() {
        generation += 1
        activeTask?.cancel()
        activeTask = nil
    }

    private func beginTranslation() -> AsyncStream<TranslationStreamEvent> {
        activeTask?.cancel()
        generation += 1
        let currentGeneration = generation
        let completionRequest = request
        let upstream = provider.translate(snapshot.request)
        let (stream, continuation) = AsyncStream<TranslationStreamEvent>.makeStream()

        continuation.onTermination = { [weak self] _ in
            Task { @MainActor in
                self?.cancel(generation: currentGeneration)
            }
        }

        let task = Task { @MainActor [weak self] in
            defer { continuation.finish() }
            var translatedText = ""
            var failed = false
            for await event in upstream {
                guard !Task.isCancelled else { return }
                guard let self, self.generation == currentGeneration else { return }
                switch event {
                case .token(let text):
                    translatedText += text
                case .failed:
                    failed = true
                }
                continuation.yield(event)
            }
            guard !Task.isCancelled,
                let self,
                self.generation == currentGeneration,
                !failed,
                !translatedText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            else { return }
            self.onTranslationCompleted?(
                CompletedTranslation(
                    originalText: completionRequest.text,
                    translatedText: translatedText,
                    sourceLanguage: completionRequest.sourceLanguage,
                    targetLanguage: completionRequest.targetLanguage,
                    modelName: completionRequest.modelName ?? SettingsStore.Defaults.modelName,
                    provider: completionRequest.endpoint?.displayName
                        ?? SettingsStore.Defaults.modelProvider
                )
            )
        }
        activeTask = task
        return stream
    }

    private func cancel(generation candidate: Int) {
        guard generation == candidate else { return }
        generation += 1
        activeTask?.cancel()
        activeTask = nil
    }
}
