import Foundation
import LumaTranslatorCore

public enum ModelCatalogError: LocalizedError, Equatable {
    case missingAPIKey
    case invalidBaseURL
    case requestFailed(Int)
    case connectionTestFailed(Int)
    case connectionFailed(String)

    public var errorDescription: String? {
        switch self {
        case .missingAPIKey:
            "API key is required for this endpoint."
        case .invalidBaseURL:
            "Base URL is not valid."
        case .requestFailed(let status):
            "Model list request failed with HTTP \(status)."
        case .connectionTestFailed(let status):
            "Connection test failed with HTTP \(status)."
        case .connectionFailed(let message):
            "Connection failed: \(message)"
        }
    }
}

open class ModelCatalogService: @unchecked Sendable {
    private let keychainService: any KeychainProvider
    private let session: URLSession

    public init(keychainService: any KeychainProvider, session: URLSession = .shared) {
        self.keychainService = keychainService
        self.session = session
    }

    public func cachedCandidates(for endpoint: ModelEndpoint) -> [String] {
        if endpoint.providerKind == .anthropic {
            return [
                "claude-sonnet-4-20250514",
                "claude-opus-4-20250514",
                "claude-3-5-haiku-20241022",
            ]
        }
        if endpoint.providerKind == .google {
            return [
                "gemini-2.5-flash",
                "gemini-2.5-pro",
                "gemini-2.0-flash",
            ]
        }
        return endpoint.cachedModels
    }

    open func refreshModels(for endpoint: ModelEndpoint) async throws -> [String] {
        switch endpoint.providerKind {
        case .anthropic:
            return try await fetchAnthropicModels(for: endpoint)
        case .google:
            return try await fetchGoogleModels(for: endpoint)
        case .openAICompatible:
            return try await fetchOpenAICompatibleModels(for: endpoint)
        }
    }

    public func testConnection(for endpoint: ModelEndpoint) async -> Result<Void, ModelCatalogError> {
        let apiKey = keychainService.retrieve(account: endpoint.apiKeyReference) ?? ""
        if apiKey.isEmpty && !endpoint.allowsEmptyAPIKey {
            return .failure(.missingAPIKey)
        }

        guard let baseURL = URL(string: endpoint.baseURL),
            let scheme = baseURL.scheme?.lowercased(),
            ["http", "https"].contains(scheme),
            baseURL.host?.isEmpty == false
        else {
            return .failure(.invalidBaseURL)
        }

        do {
            let request: URLRequest
            switch endpoint.providerKind {
            case .anthropic:
                let adapter = AnthropicAdapter()
                request = adapter.makeModelsRequest(apiKey: apiKey, baseURL: endpoint.baseURL)
            case .google:
                let adapter = GoogleGeminiAdapter()
                request = adapter.makeModelsRequest(apiKey: apiKey, baseURL: endpoint.baseURL)
            case .openAICompatible:
                let adapter = OpenAIAdapter()
                request = adapter.makeModelsRequest(apiKey: apiKey, baseURL: endpoint.baseURL)
            }

            let (_, response) = try await session.data(for: request)
            guard let httpResponse = response as? HTTPURLResponse else {
                return .failure(.connectionFailed("No HTTP response"))
            }
            guard (200...299).contains(httpResponse.statusCode) else {
                return .failure(.connectionTestFailed(httpResponse.statusCode))
            }
            return .success(())
        } catch {
            return .failure(.connectionFailed(error.localizedDescription))
        }
    }

    private func fetchOpenAICompatibleModels(for endpoint: ModelEndpoint) async throws -> [String] {
        guard let baseURL = URL(string: endpoint.baseURL),
            let scheme = baseURL.scheme?.lowercased(),
            ["http", "https"].contains(scheme),
            baseURL.host?.isEmpty == false,
            baseURL.query == nil,
            baseURL.fragment == nil
        else {
            throw ModelCatalogError.invalidBaseURL
        }
        let apiKey = keychainService.retrieve(account: endpoint.apiKeyReference) ?? ""
        if apiKey.isEmpty && !endpoint.allowsEmptyAPIKey {
            throw ModelCatalogError.missingAPIKey
        }
        let adapter = OpenAIAdapter()
        let request = adapter.makeModelsRequest(apiKey: apiKey, baseURL: endpoint.baseURL)
        let (data, response) = try await session.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw ModelCatalogError.requestFailed(-1)
        }
        guard (200...299).contains(httpResponse.statusCode) else {
            throw ModelCatalogError.requestFailed(httpResponse.statusCode)
        }
        return try adapter.parseModelsResponse(data)
    }

    private func fetchAnthropicModels(for endpoint: ModelEndpoint) async throws -> [String] {
        guard let baseURL = URL(string: endpoint.baseURL),
            let scheme = baseURL.scheme?.lowercased(),
            ["http", "https"].contains(scheme),
            baseURL.host?.isEmpty == false,
            baseURL.query == nil,
            baseURL.fragment == nil
        else {
            throw ModelCatalogError.invalidBaseURL
        }
        let apiKey = keychainService.retrieve(account: endpoint.apiKeyReference) ?? ""
        if apiKey.isEmpty && !endpoint.allowsEmptyAPIKey {
            throw ModelCatalogError.missingAPIKey
        }
        let adapter = AnthropicAdapter()
        let request = adapter.makeModelsRequest(apiKey: apiKey, baseURL: endpoint.baseURL)
        let (data, response) = try await session.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw ModelCatalogError.requestFailed(-1)
        }
        guard (200...299).contains(httpResponse.statusCode) else {
            throw ModelCatalogError.requestFailed(httpResponse.statusCode)
        }
        return try adapter.parseModelsResponse(data)
    }

    private func fetchGoogleModels(for endpoint: ModelEndpoint) async throws -> [String] {
        let apiKey = keychainService.retrieve(account: endpoint.apiKeyReference) ?? ""
        if apiKey.isEmpty && !endpoint.allowsEmptyAPIKey {
            throw ModelCatalogError.missingAPIKey
        }
        let adapter = GoogleGeminiAdapter()
        let request = adapter.makeModelsRequest(apiKey: apiKey, baseURL: endpoint.baseURL)
        let (data, response) = try await session.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw ModelCatalogError.requestFailed(-1)
        }
        guard (200...299).contains(httpResponse.statusCode) else {
            throw ModelCatalogError.requestFailed(httpResponse.statusCode)
        }
        return try adapter.parseModelsResponse(data)
    }
}
