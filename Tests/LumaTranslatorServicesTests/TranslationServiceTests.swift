import XCTest
@testable import LumaTranslatorServices
import LumaTranslatorCore

final class OpenAIAdapterTests: XCTestCase {
    private let sut = OpenAIAdapter()

    func testMakeURLRequestSetsCorrectURLAndHeaders() {
        let request = sut.makeURLRequest(apiKey: "sk-test", baseURL: "https://api.openai.com/v1")
        XCTAssertEqual(request.url?.absoluteString, "https://api.openai.com/v1/chat/completions")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer sk-test")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
    }

    func testMakeRequestBodyContainsModelAndStream() throws {
        let messages = [ChatMessage(role: "user", content: "Hello")]
        let body = sut.makeRequestBody(messages: messages, model: "gpt-4", stream: true)
        let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
        XCTAssertEqual(json?["model"] as? String, "gpt-4")
        XCTAssertEqual(json?["stream"] as? Bool, true)
    }

    func testMakeRequestBodyContainsMessages() throws {
        let messages = [
            ChatMessage(role: "system", content: "You are a translator."),
            ChatMessage(role: "user", content: "Translate this: Hello"),
        ]
        let body = sut.makeRequestBody(messages: messages, model: "gpt-4", stream: false)
        let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
        let msgs = json?["messages"] as? [[String: String]]
        XCTAssertEqual(msgs?.count, 2)
        XCTAssertEqual(msgs?.first?["role"], "system")
    }

    func testParseStreamChunkExtractsContent() {
        let line = #"data: {"choices":[{"delta":{"content":"Hello"}}]}"#
        let result = sut.parseStreamChunk(line)
        XCTAssertEqual(result, "Hello")
    }

    func testParseStreamChunkReturnsNilForDone() {
        XCTAssertNil(sut.parseStreamChunk("data: [DONE]"))
    }

    func testParseStreamChunkReturnsNilForMalformedJSON() {
        XCTAssertNil(sut.parseStreamChunk("data: {bad json"))
    }

    func testParseStreamChunkReturnsNilForNoContent() {
        let line = #"data: {"choices":[{"delta":{}}]}"#
        XCTAssertNil(sut.parseStreamChunk(line))
    }

    func testMakeModelsRequestUsesGETAndModelsEndpoint() {
        let request = sut.makeModelsRequest(apiKey: "sk-test", baseURL: "https://api.openai.com/v1")
        XCTAssertEqual(request.url?.absoluteString, "https://api.openai.com/v1/models")
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer sk-test")
    }

    func testMakeModelsRequestOmitsAuthorizationWhenAPIKeyIsEmpty() {
        let request = sut.makeModelsRequest(apiKey: "", baseURL: "http://localhost:11434/v1")
        XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))
    }

    func testParseModelsResponseExtractsModelIDs() throws {
        let data = """
            {"data":[{"id":"gpt-4.1"},{"id":"gpt-4.1-mini"},{"object":"model"}]}
            """.data(using: .utf8)!

        XCTAssertEqual(try sut.parseModelsResponse(data), ["gpt-4.1", "gpt-4.1-mini"])
    }

    func testParseModelsResponseReturnsEmptyForMissingData() throws {
        let data = #"{"object":"list"}"#.data(using: .utf8)!

        XCTAssertEqual(try sut.parseModelsResponse(data), [])
    }
}

final class AnthropicAdapterTests: XCTestCase {
    private let sut = AnthropicAdapter()

    func testMakeURLRequestSetsCorrectURLAndHeaders() {
        let request = sut.makeURLRequest(apiKey: "sk-ant-test", baseURL: "https://api.anthropic.com/v1")
        XCTAssertEqual(request.url?.absoluteString, "https://api.anthropic.com/v1/messages")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.value(forHTTPHeaderField: "x-api-key"), "sk-ant-test")
        XCTAssertEqual(request.value(forHTTPHeaderField: "anthropic-version"), "2023-06-01")
    }

    func testMakeRequestBodySeparatesSystemFromMessages() throws {
        let messages = [
            ChatMessage(role: "system", content: "You translate."),
            ChatMessage(role: "user", content: "Hello"),
        ]
        let body = sut.makeRequestBody(messages: messages, model: "claude-sonnet-4-20250514", stream: true)
        let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
        XCTAssertEqual(json?["model"] as? String, "claude-sonnet-4-20250514")
        XCTAssertEqual(json?["stream"] as? Bool, true)
        XCTAssertEqual(json?["system"] as? String, "You translate.")
        let msgs = json?["messages"] as? [[String: String]]
        XCTAssertEqual(msgs?.count, 1)
        XCTAssertEqual(msgs?.first?["role"], "user")
    }

    func testParseStreamChunkExtractsTextFromContentBlockDelta() {
        let line = #"data: {"type":"content_block_delta","delta":{"type":"text_delta","text":"Bonjour"}}"#
        let result = sut.parseStreamChunk(line)
        XCTAssertEqual(result, "Bonjour")
    }

    func testParseStreamChunkReturnsNilForMessageStop() {
        let line = #"data: {"type":"message_stop"}"#
        XCTAssertNil(sut.parseStreamChunk(line))
    }

    func testParseStreamChunkReturnsNilForNonTextDelta() {
        let line = #"data: {"type":"ping"}"#
        XCTAssertNil(sut.parseStreamChunk(line))
    }

    func testAdapterFactoryReturnsAnthropicForProvider() {
        let adapter = ProviderAdapterFactory.adapter(for: "Anthropic")
        XCTAssertTrue(adapter is AnthropicAdapter)
    }

    func testAdapterFactoryReturnsOpenAIByDefault() {
        let adapter = ProviderAdapterFactory.adapter(for: "OpenAI")
        XCTAssertTrue(adapter is OpenAIAdapter)
    }

    func testAdapterFactoryReturnsAnthropicForProviderKind() {
        let adapter = ProviderAdapterFactory.adapter(for: ProviderKind.anthropic)
        XCTAssertTrue(adapter is AnthropicAdapter)
    }

    func testAdapterFactoryReturnsOpenAIForOpenAICompatibleProviderKind() {
        let adapter = ProviderAdapterFactory.adapter(for: ProviderKind.openAICompatible)
        XCTAssertTrue(adapter is OpenAIAdapter)
    }

    func testMakeModelsRequestUsesGETAndModelsEndpoint() {
        let request = sut.makeModelsRequest(apiKey: "sk-ant-test", baseURL: "https://api.anthropic.com/v1")
        XCTAssertEqual(request.url?.absoluteString, "https://api.anthropic.com/v1/models")
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.value(forHTTPHeaderField: "x-api-key"), "sk-ant-test")
        XCTAssertEqual(request.value(forHTTPHeaderField: "anthropic-version"), "2023-06-01")
        XCTAssertNil(request.httpBody)
    }

    func testParseModelsResponseExtractsAnthropicModelIDs() throws {
        let data = """
            {"data":[{"id":"claude-sonnet-4-20250514"},{"id":"claude-3-5-haiku-20241022"}]}
            """.data(using: .utf8)!

        XCTAssertEqual(try sut.parseModelsResponse(data), ["claude-3-5-haiku-20241022", "claude-sonnet-4-20250514"])
    }
}

final class ModelCatalogServiceTests: XCTestCase {
    func testRefreshModelsRejectsInvalidBaseURL() async throws {
        let endpoint = ModelEndpoint(
            displayName: "Broken",
            providerKind: .openAICompatible,
            baseURL: "not a url",
            defaultModel: "model",
            allowsEmptyAPIKey: true
        )
        let service = ModelCatalogService(keychainService: KeychainServiceMock())

        do {
            _ = try await service.refreshModels(for: endpoint)
            XCTFail("Expected invalidBaseURL")
        } catch let error as ModelCatalogError {
            XCTAssertEqual(error, .invalidBaseURL)
        }
    }

    func testRefreshModelsRejectsBaseURLWithQuery() async throws {
        let endpoint = ModelEndpoint(
            displayName: "Broken",
            providerKind: .openAICompatible,
            baseURL: "https://example.com/v1?token=abc",
            defaultModel: "model",
            allowsEmptyAPIKey: true
        )
        let service = ModelCatalogService(keychainService: KeychainServiceMock())

        do {
            _ = try await service.refreshModels(for: endpoint)
            XCTFail("Expected invalidBaseURL")
        } catch let error as ModelCatalogError {
            XCTAssertEqual(error, .invalidBaseURL)
        }
    }

    func testConnectionFailureUsesConnectionTestErrorMessage() async throws {
        let endpoint = ModelEndpoint(
            displayName: "Broken",
            providerKind: .openAICompatible,
            baseURL: "https://example.com/v1",
            defaultModel: "model",
            apiKeyReference: "test-key",
            allowsEmptyAPIKey: false
        )
        let keychain = KeychainServiceMock()
        keychain.storedKeysByAccount["test-key"] = "sk-test"
        let service = ModelCatalogService(
            keychainService: keychain, session: makeURLSession(statusCode: 401, data: Data()))

        let result = await service.testConnection(for: endpoint)

        XCTAssertEqual(result.failureDescription, "Connection test failed with HTTP 401.")
    }

    func testRefreshModelsFetchesAnthropicModels() async throws {
        let endpoint = ModelEndpoint(
            displayName: "Anthropic",
            providerKind: .anthropic,
            baseURL: "https://api.anthropic.com/v1",
            defaultModel: "claude-sonnet-4-20250514",
            apiKeyReference: "anthropic-key",
            allowsEmptyAPIKey: false
        )
        let keychain = KeychainServiceMock()
        keychain.storedKeysByAccount["anthropic-key"] = "sk-ant-test"
        let data = """
            {"data":[{"id":"claude-sonnet-4-20250514"},{"id":"claude-opus-4-20250514"}]}
            """.data(using: .utf8)!
        let session = makeURLSession()
        MockURLProtocol.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://api.anthropic.com/v1/models")
            XCTAssertEqual(request.httpMethod, "GET")
            XCTAssertEqual(request.value(forHTTPHeaderField: "x-api-key"), "sk-ant-test")
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }
        defer { MockURLProtocol.requestHandler = nil }
        let service = ModelCatalogService(keychainService: keychain, session: session)

        let models = try await service.refreshModels(for: endpoint)

        XCTAssertEqual(models, ["claude-opus-4-20250514", "claude-sonnet-4-20250514"])
    }
}

final class TranslationServiceTests: XCTestCase {
    override func setUp() {
        super.setUp()
        UserDefaults.standard.removeObject(forKey: SettingsStore.Keys.baseURL)
    }

    override func tearDown() {
        UserDefaults.standard.removeObject(forKey: SettingsStore.Keys.baseURL)
        super.tearDown()
    }

    func testBaseURLDefaultsPerProvider() {
        let mock = KeychainServiceMock(apiKey: "sk-test")
        let svc = TranslationService(keychainService: mock, endpointStore: makeEmptyEndpointStore())
        svc.updateProvider("OpenAI")
        XCTAssertEqual(svc.currentBaseURL, "https://api.openai.com/v1")

        svc.updateProvider("Anthropic")
        XCTAssertEqual(svc.currentBaseURL, "https://api.anthropic.com/v1")

        svc.updateProvider("Local")
        XCTAssertEqual(svc.currentBaseURL, "http://localhost:11434/v1")
    }

    func testCustomBaseURLOverridesOpenAIDefault() {
        let mock = KeychainServiceMock(apiKey: "sk-test")
        let svc = TranslationService(keychainService: mock, endpointStore: makeEmptyEndpointStore())
        svc.updateProvider("OpenAI")
        svc.updateBaseURL("https://custom.api.com/v1")
        XCTAssertEqual(svc.currentBaseURL, "https://custom.api.com/v1")
    }

    func testCurrentBaseURLUsesActiveEndpoint() throws {
        let suiteName = "TranslationServiceTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let endpoint = ModelEndpointTemplate.openRouter.makeEndpoint()
        let store = ModelEndpointStore(defaults: defaults)
        try store.saveEndpoints([endpoint], activeID: endpoint.id)

        let svc = TranslationService(keychainService: KeychainServiceMock(apiKey: "sk-test"), endpointStore: store)

        XCTAssertEqual(svc.currentBaseURL, "https://openrouter.ai/api/v1")
    }

    func testRequestSettingsPreferCapturedModelAndPreserveTerms() {
        let suiteName = "TranslationServiceTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }
        defaults.set("gpt-from-defaults", forKey: SettingsStore.Keys.modelName)
        defaults.set(false, forKey: SettingsStore.Keys.preserveTerms)
        let request = TranslationRequest(
            text: "Hello",
            sourceLanguage: "English",
            targetLanguage: "Chinese",
            modelName: "gpt-from-request",
            preserveTerms: true
        )

        let settings = TranslationService.resolveRequestSettings(
            request,
            snapshot: UserDefaultsAppPreferences(defaults: defaults).translationSnapshot()
        )

        XCTAssertEqual(settings.model, "gpt-from-request")
        XCTAssertEqual(settings.preserveTerms, true)
    }

    func testFrozenRequestCapturesPreferencesAndActiveEndpoint() throws {
        let suiteName = "TranslationServiceTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }
        defaults.set("frozen-model", forKey: SettingsStore.Keys.modelName)
        defaults.set(false, forKey: SettingsStore.Keys.preserveTerms)
        defaults.set("Frozen prompt.", forKey: SettingsStore.Keys.translationSystemPrompt)
        let endpoint = ModelEndpoint(
            displayName: "Frozen",
            providerKind: .openAICompatible,
            baseURL: "https://frozen.example/v1",
            defaultModel: "endpoint-model",
            allowsEmptyAPIKey: true
        )
        let store = ModelEndpointStore(defaults: defaults)
        try store.saveEndpoints([endpoint], activeID: endpoint.id)
        let service = TranslationService(
            keychainService: KeychainServiceMock(),
            endpointStore: store,
            translationPreferences: UserDefaultsAppPreferences(defaults: defaults),
            defaults: defaults
        )

        let frozen = service.frozenRequest(
            TranslationRequest(
                text: "Hello",
                sourceLanguage: "English",
                targetLanguage: "Chinese"
            )
        )

        XCTAssertEqual(frozen.modelName, "endpoint-model")
        XCTAssertEqual(frozen.preserveTerms, false)
        XCTAssertEqual(frozen.systemPrompt, "Frozen prompt.")
        XCTAssertEqual(frozen.endpoint, endpoint)
    }

    func testFrozenRequestExplicitModelOverridesActiveEndpointDefault() throws {
        let suiteName = "TranslationServiceTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let endpoint = ModelEndpoint(
            displayName: "ModelScope",
            providerKind: .openAICompatible,
            baseURL: "https://api-inference.modelscope.cn/v1",
            defaultModel: "step-fun-model",
            allowsEmptyAPIKey: false
        )
        let store = ModelEndpointStore(defaults: defaults)
        try store.saveEndpoints([endpoint], activeID: endpoint.id)
        let service = TranslationService(
            keychainService: KeychainServiceMock(),
            endpointStore: store,
            translationPreferences: UserDefaultsAppPreferences(defaults: defaults),
            defaults: defaults
        )

        let frozen = service.frozenRequest(
            TranslationRequest(
                text: "Hello",
                sourceLanguage: "English",
                targetLanguage: "Chinese",
                modelName: "explicit-model"
            )
        )

        XCTAssertEqual(frozen.modelName, "explicit-model")
        XCTAssertEqual(frozen.endpoint, endpoint)
    }

    func testRequestSettingsFallBackToDeclaredDefaultsWhenUnset() {
        let suiteName = "TranslationServiceTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let request = TranslationRequest(
            text: "Hello",
            sourceLanguage: "English",
            targetLanguage: "Chinese"
        )

        let settings = TranslationService.resolveRequestSettings(
            request,
            snapshot: UserDefaultsAppPreferences(defaults: defaults).translationSnapshot()
        )

        XCTAssertEqual(settings.model, SettingsStore.Defaults.modelName)
        XCTAssertEqual(settings.preserveTerms, SettingsStore.Defaults.preserveTerms)
    }

    func testRequestSettingsUseStoredFalsePreserveTermsWhenSet() {
        let suiteName = "TranslationServiceTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }
        defaults.set("gpt-from-defaults", forKey: SettingsStore.Keys.modelName)
        defaults.set(false, forKey: SettingsStore.Keys.preserveTerms)
        let request = TranslationRequest(
            text: "Hello",
            sourceLanguage: "English",
            targetLanguage: "Chinese"
        )

        let settings = TranslationService.resolveRequestSettings(
            request,
            snapshot: UserDefaultsAppPreferences(defaults: defaults).translationSnapshot()
        )

        XCTAssertEqual(settings.model, "gpt-from-defaults")
        XCTAssertEqual(settings.preserveTerms, false)
    }

    func testInitializerUsesCustomDefaultsForTranslationPreferencesWhenNotExplicitlyInjected() async {
        let suiteName = "TranslationServiceTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }
        defaults.set("suite-model", forKey: SettingsStore.Keys.modelName)
        defaults.set(false, forKey: SettingsStore.Keys.preserveTerms)
        defaults.set("Suite system prompt.", forKey: SettingsStore.Keys.translationSystemPrompt)
        nonisolated(unsafe) var capturedRequest: URLRequest?
        let session = makeURLSession()
        MockURLProtocol.requestHandler = { request in
            capturedRequest = request
            return (
                HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
                Data()
            )
        }
        defer { MockURLProtocol.requestHandler = nil }
        let service = TranslationService(
            keychainService: KeychainServiceMock(apiKey: "sk-test"),
            endpointStore: makeEmptyEndpointStore(),
            session: session,
            defaults: defaults
        )

        _ = await collectEvents(
            from: service.translate(
                TranslationRequest(text: "Hello", sourceLanguage: "English", targetLanguage: "Chinese")
            )
        )

        let request = try? XCTUnwrap(capturedRequest)
        let json = request.flatMap { try? requestJSON(from: $0) }
        XCTAssertEqual(json?["model"] as? String, "suite-model")
        let messages = json?["messages"] as? [[String: Any]]
        let systemPrompt = messages?.first?["content"] as? String
        XCTAssertTrue(systemPrompt?.contains("Suite system prompt.") == true)
        XCTAssertFalse(systemPrompt?.contains("Preserve proper nouns") == true)
    }

    func testRequestSettingsResolveStoredSystemPrompt() {
        let suiteName = "TranslationServiceTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }
        defaults.set("Custom translator base prompt.", forKey: SettingsStore.Keys.translationSystemPrompt)
        let request = TranslationRequest(
            text: "Hello",
            sourceLanguage: "English",
            targetLanguage: "Chinese"
        )

        let settings = TranslationService.resolveRequestSettings(
            request,
            snapshot: UserDefaultsAppPreferences(defaults: defaults).translationSnapshot()
        )

        XCTAssertEqual(settings.systemPrompt, "Custom translator base prompt.")
    }

    func testRequestSettingsFallBackToDefaultSystemPromptWhenUnset() {
        let suiteName = "TranslationServiceTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let request = TranslationRequest(
            text: "Hello",
            sourceLanguage: "English",
            targetLanguage: "Chinese"
        )

        let settings = TranslationService.resolveRequestSettings(
            request,
            snapshot: UserDefaultsAppPreferences(defaults: defaults).translationSnapshot()
        )

        XCTAssertEqual(settings.systemPrompt, SettingsStore.Defaults.translationSystemPrompt)
    }

    func testRequestModelOverridesActiveEndpointDefaultModel() async throws {
        let suiteName = "TranslationServiceTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let endpoint = ModelEndpoint(
            displayName: "OpenAI",
            providerKind: .openAICompatible,
            baseURL: "https://api.openai.com/v1",
            defaultModel: "endpoint-model",
            apiKeyReference: "openai-key",
            allowsEmptyAPIKey: false
        )
        let store = ModelEndpointStore(defaults: defaults)
        try store.saveEndpoints([endpoint], activeID: endpoint.id)
        let keychain = KeychainServiceMock()
        keychain.storedKeysByAccount["openai-key"] = "sk-test"
        var capturedRequest: URLRequest?
        let service = TranslationService(
            keychainService: keychain,
            endpointStore: store,
            session: makeStreamingURLSession { capturedRequest = $0 }
        )
        let request = TranslationRequest(
            text: "Hello",
            sourceLanguage: "English",
            targetLanguage: "Chinese",
            modelName: "request-model",
            preserveTerms: false
        )

        _ = await collectEvents(from: service.translate(request))

        let json = try requestJSON(from: XCTUnwrap(capturedRequest))
        XCTAssertEqual(json["model"] as? String, "request-model")
    }

    func testTranslateFrozenRequestIgnoresLaterEndpointAndPromptChanges() async throws {
        let suiteName = "TranslationServiceTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }
        defaults.set("Original prompt.", forKey: SettingsStore.Keys.translationSystemPrompt)
        let original = ModelEndpoint(
            displayName: "Original",
            providerKind: .openAICompatible,
            baseURL: "https://original.example/v1",
            defaultModel: "original-model",
            allowsEmptyAPIKey: true
        )
        let replacement = ModelEndpoint(
            displayName: "Replacement",
            providerKind: .openAICompatible,
            baseURL: "https://replacement.example/v1",
            defaultModel: "replacement-model",
            allowsEmptyAPIKey: true
        )
        let store = ModelEndpointStore(defaults: defaults)
        try store.saveEndpoints([original, replacement], activeID: original.id)
        var capturedRequest: URLRequest?
        let service = TranslationService(
            keychainService: KeychainServiceMock(),
            endpointStore: store,
            session: makeStreamingURLSession { capturedRequest = $0 },
            translationPreferences: UserDefaultsAppPreferences(defaults: defaults),
            defaults: defaults
        )
        let frozen = service.frozenRequest(
            TranslationRequest(
                text: "Hello",
                sourceLanguage: "English",
                targetLanguage: "Chinese"
            )
        )
        defaults.set("Replacement prompt.", forKey: SettingsStore.Keys.translationSystemPrompt)
        try store.setActiveEndpoint(id: replacement.id)

        _ = await collectEvents(from: service.translate(frozen))

        let sent = try XCTUnwrap(capturedRequest)
        XCTAssertEqual(sent.url?.absoluteString, "https://original.example/v1/chat/completions")
        let json = try requestJSON(from: sent)
        XCTAssertEqual(json["model"] as? String, frozen.modelName)
        let messages = json["messages"] as? [[String: String]]
        XCTAssertTrue(messages?.first?["content"]?.contains("Original prompt.") == true)
        XCTAssertFalse(messages?.first?["content"]?.contains("Replacement prompt.") == true)
    }

    func testBuildTranslationPromptUsesDefaultBasePrompt() {
        let prompt = TranslationService.buildSystemPrompt(preserveTerms: false)

        XCTAssertEqual(prompt, SettingsStore.Defaults.translationSystemPrompt)
    }

    func testBuildTranslationPromptUsesCustomBasePrompt() {
        let prompt = TranslationService.buildSystemPrompt(
            basePrompt: "Translate like a concise technical editor.",
            preserveTerms: false
        )

        XCTAssertEqual(prompt, "Translate like a concise technical editor.")
    }

    func testBuildTranslationPromptPreservesWhitespaceInNonblankCustomBasePrompt() {
        let prompt = TranslationService.buildSystemPrompt(
            basePrompt: "  Custom prompt.  ",
            preserveTerms: false
        )

        XCTAssertEqual(prompt, "  Custom prompt.  ")
    }

    func testBuildTranslationPromptFallsBackToDefaultWhenBasePromptIsBlank() {
        let prompt = TranslationService.buildSystemPrompt(
            basePrompt: "   \n\t",
            preserveTerms: false
        )

        XCTAssertEqual(prompt, SettingsStore.Defaults.translationSystemPrompt)
    }

    func testBuildTranslationPromptIncludesDetectedLanguage() {
        let prompt = TranslationService.buildSystemPrompt(
            basePrompt: "Translate carefully.",
            preserveTerms: false,
            detectedLanguage: .japanese
        )

        XCTAssertEqual(
            prompt,
            "Translate carefully. The source language has been detected as Japanese."
        )
    }

    func testBuildTranslationPromptIncludesPreserveTerms() {
        let prompt = TranslationService.buildSystemPrompt(
            basePrompt: "Translate carefully.",
            preserveTerms: true
        )

        XCTAssertEqual(
            prompt,
            "Translate carefully. Preserve product names, proper nouns, and technical terms in their original form."
        )
    }

    func testBuildTranslationPromptCombinesCustomBaseAndRuntimeRules() {
        let prompt = TranslationService.buildSystemPrompt(
            basePrompt: "Translate carefully.",
            preserveTerms: true,
            detectedLanguage: .korean
        )

        XCTAssertEqual(
            prompt,
            "Translate carefully. The source language has been detected as Korean. Preserve product names, proper nouns, and technical terms in their original form."
        )
    }

    func testTranslateDetectedChineseUsesSecondaryTargetInUserPrompt() async throws {
        var capturedRequest: URLRequest?
        let service = TranslationService(
            keychainService: KeychainServiceMock(apiKey: "sk-test"),
            endpointStore: makeEmptyEndpointStore(),
            session: makeStreamingURLSession { capturedRequest = $0 }
        )
        let request = TranslationRequest(
            text: "你好世界，这是中文测试。",
            sourceLanguage: "Auto Detect",
            targetLanguage: "Chinese",
            secondaryTargetLanguage: "English",
            preserveTerms: false
        )

        _ = await collectEvents(from: service.translate(request))

        let messages = try requestMessages(from: XCTUnwrap(capturedRequest))
        XCTAssertEqual(messages.first?["role"], "system")
        XCTAssertEqual(
            messages.first?["content"],
            "You are a professional translator. Translate the user's text accurately and naturally. The source language has been detected as Chinese."
        )
        XCTAssertEqual(messages.last?["role"], "user")
        XCTAssertEqual(messages.last?["content"], "Translate the following Chinese text to English:\n\n你好世界，这是中文测试。")
    }

    func testTranslateDetectedKoreanUsesPrimaryTargetInUserPrompt() async throws {
        var capturedRequest: URLRequest?
        let service = TranslationService(
            keychainService: KeychainServiceMock(apiKey: "sk-test"),
            endpointStore: makeEmptyEndpointStore(),
            session: makeStreamingURLSession { capturedRequest = $0 }
        )
        let request = TranslationRequest(
            text: "안녕하세요 세계입니다 이것은 한국어 테스트입니다.",
            sourceLanguage: "Auto Detect",
            targetLanguage: "Chinese",
            secondaryTargetLanguage: "English",
            preserveTerms: false
        )

        _ = await collectEvents(from: service.translate(request))

        let messages = try requestMessages(from: XCTUnwrap(capturedRequest))
        XCTAssertEqual(
            messages.first?["content"],
            "You are a professional translator. Translate the user's text accurately and naturally. The source language has been detected as Korean."
        )
        XCTAssertEqual(
            messages.last?["content"], "Translate the following Korean text to Chinese:\n\n안녕하세요 세계입니다 이것은 한국어 테스트입니다.")
    }

    func testTranslateManualChineseUsesSecondaryTargetInUserPrompt() async throws {
        var capturedRequest: URLRequest?
        let service = TranslationService(
            keychainService: KeychainServiceMock(apiKey: "sk-test"),
            endpointStore: makeEmptyEndpointStore(),
            session: makeStreamingURLSession { capturedRequest = $0 }
        )
        let request = TranslationRequest(
            text: "你好",
            sourceLanguage: "Chinese",
            targetLanguage: "Chinese",
            secondaryTargetLanguage: "English",
            preserveTerms: false
        )

        _ = await collectEvents(from: service.translate(request))

        let messages = try requestMessages(from: XCTUnwrap(capturedRequest))
        XCTAssertEqual(messages.first?["content"], SettingsStore.Defaults.translationSystemPrompt)
        XCTAssertEqual(messages.last?["content"], "Translate the following Chinese text to English:\n\n你好")
    }

    func testTranslateDetectionFailureUsesAutoDetectPromptToPrimaryTarget() async throws {
        var capturedRequest: URLRequest?
        let service = TranslationService(
            keychainService: KeychainServiceMock(apiKey: "sk-test"),
            endpointStore: makeEmptyEndpointStore(),
            session: makeStreamingURLSession { capturedRequest = $0 }
        )
        let request = TranslationRequest(
            text: "x",
            sourceLanguage: "Auto Detect",
            targetLanguage: "Chinese",
            secondaryTargetLanguage: "English",
            preserveTerms: false
        )

        _ = await collectEvents(from: service.translate(request))

        let messages = try requestMessages(from: XCTUnwrap(capturedRequest))
        XCTAssertEqual(messages.first?["content"], SettingsStore.Defaults.translationSystemPrompt)
        XCTAssertEqual(
            messages.last?["content"], "Detect the source language and translate the following text to Chinese:\n\nx")
    }

    func testResolvedRequestDetectedChineseUsesSecondaryTarget() {
        let service = TranslationService(
            keychainService: KeychainServiceMock(apiKey: "sk-test"),
            endpointStore: makeEmptyEndpointStore()
        )
        let request = TranslationRequest(
            text: "你好世界，这是中文测试。",
            sourceLanguage: "Auto Detect",
            targetLanguage: "Chinese",
            secondaryTargetLanguage: "English",
            modelName: "captured-model",
            preserveTerms: true
        )

        let resolved = service.resolvedRequest(request)

        XCTAssertEqual(resolved.text, "你好世界，这是中文测试。")
        XCTAssertEqual(resolved.sourceLanguage, "Chinese")
        XCTAssertEqual(resolved.targetLanguage, "English")
        XCTAssertEqual(resolved.secondaryTargetLanguage, "English")
        XCTAssertEqual(resolved.modelName, "captured-model")
        XCTAssertEqual(resolved.preserveTerms, true)
    }

    func testTranslateEmitsMissingAPIKeyFailure() async {
        let service = TranslationService(
            keychainService: KeychainServiceMock(), endpointStore: makeEmptyEndpointStore())
        let request = TranslationRequest(text: "Hello", sourceLanguage: "English", targetLanguage: "Chinese")

        let events = await collectEvents(from: service.translate(request))

        XCTAssertEqual(
            events,
            [
                .failed(TranslationErrorPresentation(messageKey: "panel.error.missingAPIKey"))
            ])
    }

    func testTranslateEmitsHTTPFailureWithStatusAndProviderMessage() async {
        let body = #"{"error":{"message":"Invalid API key provided. Please check your key."}}"#.data(using: .utf8)!
        let service = TranslationService(
            keychainService: KeychainServiceMock(apiKey: "sk-test"),
            endpointStore: makeEmptyEndpointStore(),
            session: makeURLSession(statusCode: 401, data: body)
        )
        let request = TranslationRequest(text: "Hello", sourceLanguage: "English", targetLanguage: "Chinese")

        let events = await collectEvents(from: service.translate(request))

        XCTAssertEqual(
            events,
            [
                .failed(
                    TranslationErrorPresentation(
                        messageKey: "panel.error.http",
                        detail: "HTTP 401 · Invalid API key provided. Please check your key."
                    ))
            ])
    }

    func testTranslateEmitsTimeoutFailure() async {
        let service = TranslationService(
            keychainService: KeychainServiceMock(apiKey: "sk-test"),
            endpointStore: makeEmptyEndpointStore(),
            session: makeFailingURLSession(error: URLError(.timedOut))
        )
        let request = TranslationRequest(text: "Hello", sourceLanguage: "English", targetLanguage: "Chinese")

        let events = await collectEvents(from: service.translate(request))

        XCTAssertEqual(
            events,
            [
                .failed(
                    TranslationErrorPresentation(messageKey: "panel.error.timeout", detail: "The request timed out."))
            ])
    }

    func testTranslateEmitsNetworkFailure() async {
        let service = TranslationService(
            keychainService: KeychainServiceMock(apiKey: "sk-test"),
            endpointStore: makeEmptyEndpointStore(),
            session: makeFailingURLSession(error: URLError(.cannotFindHost))
        )
        let request = TranslationRequest(text: "Hello", sourceLanguage: "English", targetLanguage: "Chinese")

        let events = await collectEvents(from: service.translate(request))

        XCTAssertEqual(
            events,
            [
                .failed(
                    TranslationErrorPresentation(
                        messageKey: "panel.error.network",
                        detail: "A server with the specified hostname could not be found."))
            ])
    }
}

private func makeEmptyEndpointStore() -> ModelEndpointStore {
    let suiteName = "TranslationServiceTests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suiteName)!
    defaults.removePersistentDomain(forName: suiteName)
    return ModelEndpointStore(defaults: defaults)
}

private func collectEvents(from stream: AsyncStream<TranslationStreamEvent>) async -> [TranslationStreamEvent] {
    var events: [TranslationStreamEvent] = []
    for await event in stream {
        events.append(event)
    }
    return events
}

private extension Result where Failure == ModelCatalogError {
    var failureDescription: String? {
        guard case .failure(let error) = self else { return nil }
        return error.errorDescription
    }
}

private func makeURLSession(statusCode: Int = 200, data: Data = Data()) -> URLSession {
    MockURLProtocol.requestHandler = { request in
        (HTTPURLResponse(url: request.url!, statusCode: statusCode, httpVersion: nil, headerFields: nil)!, data)
    }
    let configuration = URLSessionConfiguration.ephemeral
    configuration.protocolClasses = [MockURLProtocol.self]
    return URLSession(configuration: configuration)
}

private func makeStreamingURLSession(capture: @escaping (URLRequest) -> Void) -> URLSession {
    MockURLProtocol.requestHandler = { request in
        capture(request)
        let data = "data: [DONE]\n\n".data(using: .utf8)!
        return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
    }
    let configuration = URLSessionConfiguration.ephemeral
    configuration.protocolClasses = [MockURLProtocol.self]
    return URLSession(configuration: configuration)
}

private func requestMessages(from request: URLRequest) throws -> [[String: String]] {
    let body = try requestBodyData(from: request)
    let json = try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: Any])
    return try XCTUnwrap(json["messages"] as? [[String: String]])
}

private func requestJSON(from request: URLRequest) throws -> [String: Any] {
    let body = try requestBodyData(from: request)
    return try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: Any])
}

private func requestBodyData(from request: URLRequest) throws -> Data {
    if let httpBody = request.httpBody {
        return httpBody
    }

    let stream = try XCTUnwrap(request.httpBodyStream)
    stream.open()
    defer { stream.close() }

    var data = Data()
    let bufferSize = 1024
    let buffer = UnsafeMutablePointer<UInt8>.allocate(capacity: bufferSize)
    defer { buffer.deallocate() }

    while stream.hasBytesAvailable {
        let readCount = stream.read(buffer, maxLength: bufferSize)
        if readCount < 0 {
            throw stream.streamError ?? URLError(.cannotDecodeContentData)
        }
        if readCount == 0 {
            break
        }
        data.append(buffer, count: readCount)
    }

    return data
}

private func makeFailingURLSession(error: Error) -> URLSession {
    MockURLProtocol.requestHandler = { _ in throw error }
    let configuration = URLSessionConfiguration.ephemeral
    configuration.protocolClasses = [MockURLProtocol.self]
    return URLSession(configuration: configuration)
}

private final class MockURLProtocol: URLProtocol, @unchecked Sendable {
    nonisolated(unsafe) static var requestHandler: ((URLRequest) throws -> (HTTPURLResponse, Data))?

    override class func canInit(with request: URLRequest) -> Bool {
        true
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

    override func startLoading() {
        guard let handler = Self.requestHandler else {
            client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
            return
        }
        do {
            let (response, data) = try handler(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}

private final class KeychainServiceMock: KeychainProvider, @unchecked Sendable {
    var storedKey: String?
    var storedKeysByAccount: [String: String] = [:]

    init(apiKey: String? = nil) { storedKey = apiKey }

    func contains(account: String) -> Bool {
        storedKeysByAccount[account] != nil
    }

    func retrieve() -> String? { storedKey }

    func retrieve(account: String) -> String? {
        storedKeysByAccount[account]
    }
}
