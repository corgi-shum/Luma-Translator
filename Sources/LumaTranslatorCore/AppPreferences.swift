public struct CapturePreferencesSnapshot: Sendable, Equatable {
    public let enhancedTextCapture: Bool

    public init(enhancedTextCapture: Bool) {
        self.enhancedTextCapture = enhancedTextCapture
    }
}

public struct TranslationPreferencesSnapshot: Sendable, Equatable {
    public let sourceLanguage: String
    public let primaryTargetLanguage: String
    public let secondaryTargetLanguage: String
    public let modelName: String
    public let preserveTerms: Bool
    public let systemPrompt: String

    public init(
        sourceLanguage: String,
        primaryTargetLanguage: String,
        secondaryTargetLanguage: String,
        modelName: String,
        preserveTerms: Bool,
        systemPrompt: String
    ) {
        self.sourceLanguage = sourceLanguage
        self.primaryTargetLanguage = primaryTargetLanguage
        self.secondaryTargetLanguage = secondaryTargetLanguage
        self.modelName = modelName
        self.preserveTerms = preserveTerms
        self.systemPrompt = systemPrompt
    }
}

public struct PanelPreferencesSnapshot: Sendable, Equatable {
    public let automaticallyCopyTranslation: Bool

    public init(automaticallyCopyTranslation: Bool) {
        self.automaticallyCopyTranslation = automaticallyCopyTranslation
    }
}

public protocol CapturePreferencesReading: Sendable {
    func captureSnapshot() -> CapturePreferencesSnapshot
}

public protocol CapturePreferencesWriting: Sendable {
    func setEnhancedTextCapture(_ enabled: Bool)
}

public protocol TranslationPreferencesReading: Sendable {
    func translationSnapshot() -> TranslationPreferencesSnapshot
}

public protocol TranslationPreferencesWriting: Sendable {
    func setPrimaryTargetLanguage(_ language: String)
}

public protocol PanelPreferencesReading: Sendable {
    func panelSnapshot() -> PanelPreferencesSnapshot
}
