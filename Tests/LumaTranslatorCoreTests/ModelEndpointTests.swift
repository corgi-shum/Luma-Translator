import XCTest
@testable import LumaTranslatorCore

final class ModelEndpointTests: XCTestCase {
    func testOpenAITemplateDefaults() {
        let endpoint = ModelEndpointTemplate.openAI.makeEndpoint()
        XCTAssertEqual(endpoint.displayName, "OpenAI")
        XCTAssertEqual(endpoint.providerKind, .openAICompatible)
        XCTAssertEqual(endpoint.baseURL, "https://api.openai.com/v1")
        XCTAssertEqual(endpoint.defaultModel, "gpt-4.1")
        XCTAssertFalse(endpoint.allowsEmptyAPIKey)
        XCTAssertTrue(endpoint.cachedModels.isEmpty)
        XCTAssertFalse(endpoint.apiKeyReference.isEmpty)
    }

    func testOllamaTemplateAllowsEmptyAPIKey() {
        let endpoint = ModelEndpointTemplate.ollama.makeEndpoint()
        XCTAssertEqual(endpoint.displayName, "Ollama")
        XCTAssertEqual(endpoint.providerKind, .openAICompatible)
        XCTAssertEqual(endpoint.baseURL, "http://localhost:11434/v1")
        XCTAssertEqual(endpoint.defaultModel, "llama3.1")
        XCTAssertTrue(endpoint.allowsEmptyAPIKey)
    }

    func testAnthropicTemplateUsesDedicatedProviderKind() {
        let endpoint = ModelEndpointTemplate.anthropic.makeEndpoint()
        XCTAssertEqual(endpoint.providerKind, .anthropic)
        XCTAssertEqual(endpoint.baseURL, "https://api.anthropic.com/v1")
        XCTAssertEqual(endpoint.defaultModel, "claude-sonnet-4-20250514")
    }

    func testEndpointCodableRoundTrips() throws {
        let now = Date(timeIntervalSince1970: 1_780_236_000)
        let endpoint = ModelEndpoint(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000123")!,
            displayName: "OpenRouter",
            providerKind: .openAICompatible,
            baseURL: "https://openrouter.ai/api/v1",
            defaultModel: "openai/gpt-4.1",
            apiKeyReference: "model-endpoint.00000000-0000-0000-0000-000000000123.api-key",
            allowsEmptyAPIKey: false,
            cachedModels: ["openai/gpt-4.1"],
            createdAt: now,
            updatedAt: now
        )

        let data = try JSONEncoder().encode(endpoint)
        let decoded = try JSONDecoder().decode(ModelEndpoint.self, from: data)

        XCTAssertEqual(decoded, endpoint)
    }

    func testNewSettingsKeysAreStable() {
        XCTAssertEqual(SettingsStore.Keys.modelEndpoints, "models.endpoints")
        XCTAssertEqual(SettingsStore.Keys.activeModelEndpointID, "models.activeEndpointID")
    }
}
