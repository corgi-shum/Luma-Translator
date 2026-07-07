import Foundation

public enum ProviderKind: String, Codable, CaseIterable, Sendable {
    case openAICompatible
    case anthropic
    case google

    public var displayName: String {
        switch self {
        case .openAICompatible: "OpenAI Compatible"
        case .anthropic: "Anthropic"
        case .google: "Google Gemini"
        }
    }
}

public struct ModelEndpoint: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var displayName: String
    public var providerKind: ProviderKind
    public var baseURL: String
    public var defaultModel: String
    public var apiKeyReference: String
    public var allowsEmptyAPIKey: Bool
    public var cachedModels: [String]
    public var createdAt: Date
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        displayName: String,
        providerKind: ProviderKind,
        baseURL: String,
        defaultModel: String,
        apiKeyReference: String? = nil,
        allowsEmptyAPIKey: Bool,
        cachedModels: [String] = [],
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.displayName = displayName
        self.providerKind = providerKind
        self.baseURL = baseURL
        self.defaultModel = defaultModel
        self.apiKeyReference = apiKeyReference ?? Self.apiKeyReference(for: id)
        self.allowsEmptyAPIKey = allowsEmptyAPIKey
        self.cachedModels = cachedModels
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    public static func apiKeyReference(for id: UUID) -> String {
        "model-endpoint.\(id.uuidString).api-key"
    }
}

public enum ModelEndpointTemplate: String, CaseIterable, Identifiable, Sendable {
    case openAI
    case anthropic
    case openRouter
    case deepSeek
    case google
    case ollama
    case customOpenAICompatible

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .openAI: "OpenAI"
        case .anthropic: "Anthropic"
        case .openRouter: "OpenRouter"
        case .deepSeek: "DeepSeek"
        case .google: "Google Gemini"
        case .ollama: "Ollama"
        case .customOpenAICompatible: "Custom"
        }
    }

    public var providerKind: ProviderKind {
        switch self {
        case .anthropic: .anthropic
        case .google: .google
        default: .openAICompatible
        }
    }

    public var baseURL: String {
        switch self {
        case .openAI: "https://api.openai.com/v1"
        case .anthropic: "https://api.anthropic.com/v1"
        case .openRouter: "https://openrouter.ai/api/v1"
        case .deepSeek: "https://api.deepseek.com/v1"
        case .google: "https://generativelanguage.googleapis.com/v1beta"
        case .ollama: "http://localhost:11434/v1"
        case .customOpenAICompatible: ""
        }
    }

    public var defaultModel: String {
        switch self {
        case .openAI: "gpt-4.1"
        case .anthropic: "claude-sonnet-4-20250514"
        case .openRouter: "openai/gpt-4.1"
        case .deepSeek: "deepseek-chat"
        case .google: "gemini-2.5-flash"
        case .ollama: "llama3.1"
        case .customOpenAICompatible: ""
        }
    }

    public var allowsEmptyAPIKey: Bool {
        self == .ollama
    }

    public func makeEndpoint(id: UUID = UUID(), now: Date = Date()) -> ModelEndpoint {
        ModelEndpoint(
            id: id,
            displayName: displayName,
            providerKind: providerKind,
            baseURL: baseURL,
            defaultModel: defaultModel,
            allowsEmptyAPIKey: allowsEmptyAPIKey,
            createdAt: now,
            updatedAt: now
        )
    }
}
