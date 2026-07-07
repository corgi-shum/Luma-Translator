import Foundation

/// A translation request specifying source text, language pair, and optional same-session model settings.
public struct TranslationRequest: Sendable {
    public let text: String
    public let sourceLanguage: String
    public let targetLanguage: String
    public let secondaryTargetLanguage: String?
    public let modelName: String?
    public let preserveTerms: Bool?
    public let systemPrompt: String?
    public let endpoint: ModelEndpoint?

    public init(
        text: String,
        sourceLanguage: String,
        targetLanguage: String,
        secondaryTargetLanguage: String? = nil,
        modelName: String? = nil,
        preserveTerms: Bool? = nil,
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

    public init(
        text: String,
        sourceLanguage: String,
        targetLanguage: String,
        modelName: String? = nil,
        preserveTerms: Bool? = nil,
        systemPrompt: String? = nil,
        endpoint: ModelEndpoint? = nil
    ) {
        self.init(
            text: text,
            sourceLanguage: sourceLanguage,
            targetLanguage: targetLanguage,
            secondaryTargetLanguage: nil,
            modelName: modelName,
            preserveTerms: preserveTerms,
            systemPrompt: systemPrompt,
            endpoint: endpoint
        )
    }
}

/// Protocol for performing streaming translations.
public protocol TranslationProvider {
    /// Translates text and returns ordered token/failure events.
    func translate(_ request: TranslationRequest) -> AsyncStream<TranslationStreamEvent>
}

/// Optional capability for providers that can resolve display/history request metadata.
public protocol TranslationRequestResolving {
    func resolvedRequest(_ request: TranslationRequest) -> TranslationRequest
}

public protocol TranslationRequestFreezing {
    func frozenRequest(_ request: TranslationRequest) -> TranslationRequest
}
