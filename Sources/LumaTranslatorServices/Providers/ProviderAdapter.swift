import Foundation
import LumaTranslatorCore

public struct ChatMessage {
    public let role: String
    public let content: String
}

public protocol ProviderAdapter {
    func makeURLRequest(apiKey: String, baseURL: String) -> URLRequest
    func makeRequestBody(messages: [ChatMessage], model: String, stream: Bool) -> Data
    func parseStreamChunk(_ line: String) -> String?
    func makeModelsRequest(apiKey: String, baseURL: String) -> URLRequest
}

public enum ProviderAdapterFactory {
    public static func adapter(for provider: String) -> ProviderAdapter {
        switch provider {
        case "Anthropic": AnthropicAdapter()
        default: OpenAIAdapter()
        }
    }

    public static func adapter(for providerKind: ProviderKind) -> ProviderAdapter {
        switch providerKind {
        case .anthropic: AnthropicAdapter()
        case .openAICompatible: OpenAIAdapter()
        case .google: GoogleGeminiAdapter()
        }
    }
}
