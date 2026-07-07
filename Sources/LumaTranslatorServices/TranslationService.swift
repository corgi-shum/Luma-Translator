import Foundation
import Observation
import LumaTranslatorCore

@Observable
public final class TranslationService: @unchecked Sendable {
    static let maxErrorBodyBytes = 64 * 1024

    private let keychainService: any KeychainProvider
    private let endpointStore: ModelEndpointStore
    private let session: URLSession
    private let languageResolver: TranslationLanguageResolver
    private let translationPreferences: any TranslationPreferencesReading
    private let defaults: UserDefaults
    private var currentProvider = SettingsStore.Defaults.modelProvider
    private var customBaseURL = ""

    public var currentBaseURL: String {
        if endpointStore.hasStoredEndpoints(),
            let endpoint = try? endpointStore.activeEndpoint()
        {
            return endpoint.baseURL
        }
        let url = customBaseURL.isEmpty ? nil : customBaseURL
        switch currentProvider {
        case "Anthropic": return "https://api.anthropic.com/v1"
        case "Local": return "http://localhost:11434/v1"
        default: return url ?? "https://api.openai.com/v1"
        }
    }

    public init(
        keychainService: any KeychainProvider,
        endpointStore: ModelEndpointStore = ModelEndpointStore(),
        session: URLSession = .shared,
        languageResolver: TranslationLanguageResolver = TranslationLanguageResolver(),
        translationPreferences: (any TranslationPreferencesReading)? = nil,
        defaults: UserDefaults = .standard
    ) {
        self.keychainService = keychainService
        self.endpointStore = endpointStore
        self.session = session
        self.languageResolver = languageResolver
        self.translationPreferences =
            translationPreferences
            ?? UserDefaultsAppPreferences(defaults: defaults)
        self.defaults = defaults
        self.customBaseURL = defaults.string(forKey: SettingsStore.Keys.baseURL) ?? ""
    }

    public func updateProvider(_ provider: String) {
        currentProvider = provider
    }

    public func updateBaseURL(_ url: String) {
        customBaseURL = url
        defaults.set(url, forKey: SettingsStore.Keys.baseURL)
    }

    public func resolvedRequest(_ request: TranslationRequest) -> TranslationRequest {
        let resolvedLanguages = languageResolver.resolve(
            text: request.text,
            requestedSourceLanguage: request.sourceLanguage,
            primaryTargetLanguage: request.targetLanguage,
            secondaryTargetLanguage: request.secondaryTargetLanguage ?? SettingsStore.Defaults.secondaryTargetLanguage
        )

        return TranslationRequest(
            text: request.text,
            sourceLanguage: resolvedLanguages.sourceLanguage,
            targetLanguage: resolvedLanguages.targetLanguage,
            secondaryTargetLanguage: request.secondaryTargetLanguage,
            modelName: request.modelName,
            preserveTerms: request.preserveTerms,
            systemPrompt: request.systemPrompt,
            endpoint: request.endpoint
        )
    }

    public func translate(
        text: String,
        sourceLanguage: String,
        targetLanguage: String,
        secondaryTargetLanguage: String = SettingsStore.Defaults.secondaryTargetLanguage,
        model: String,
        preserveTerms: Bool,
        systemPrompt: String = SettingsStore.Defaults.translationSystemPrompt,
        endpoint frozenEndpoint: ModelEndpoint? = nil
    ) -> AsyncStream<TranslationStreamEvent> {
        AsyncStream { continuation in
            let task = Task {
                let endpoint =
                    frozenEndpoint
                    ?? (endpointStore.hasStoredEndpoints() ? try? endpointStore.activeEndpoint() : nil)
                let adapter =
                    endpoint.map { ProviderAdapterFactory.adapter(for: $0.providerKind) }
                    ?? ProviderAdapterFactory.adapter(for: currentProvider)
                let resolvedBaseURL = endpoint?.baseURL ?? currentBaseURL
                let resolvedModel =
                    model.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    ? (endpoint?.defaultModel ?? SettingsStore.Defaults.modelName)
                    : model
                let apiKey =
                    endpoint.flatMap { keychainService.retrieve(account: $0.apiKeyReference) }
                    ?? keychainService.retrieve()
                    ?? ""

                guard !apiKey.isEmpty || endpoint?.allowsEmptyAPIKey == true else {
                    print("[Translation] ERROR: No API key found")
                    continuation.yield(.failed(TranslationErrorPresentation(messageKey: "panel.error.missingAPIKey")))
                    continuation.finish()
                    return
                }

                let resolvedLanguages = languageResolver.resolve(
                    text: text,
                    requestedSourceLanguage: sourceLanguage,
                    primaryTargetLanguage: targetLanguage,
                    secondaryTargetLanguage: secondaryTargetLanguage
                )
                let finalSystemPrompt = Self.buildSystemPrompt(
                    basePrompt: systemPrompt,
                    preserveTerms: preserveTerms,
                    detectedLanguage: resolvedLanguages.detectedLanguage
                )
                let userPrompt: String
                if resolvedLanguages.isSourceUnresolved {
                    userPrompt =
                        "Detect the source language and translate the following text to \(resolvedLanguages.targetLanguage):\n\n\(text)"
                } else {
                    userPrompt =
                        "Translate the following \(resolvedLanguages.sourceLanguage) text to \(resolvedLanguages.targetLanguage):\n\n\(text)"
                }
                let messages = [
                    ChatMessage(role: "system", content: finalSystemPrompt),
                    ChatMessage(role: "user", content: userPrompt),
                ]

                var request = adapter.makeURLRequest(apiKey: apiKey, baseURL: resolvedBaseURL)
                request.httpBody = adapter.makeRequestBody(messages: messages, model: resolvedModel, stream: true)
                print(
                    "[Translation] Provider: \(endpoint?.providerKind.rawValue ?? currentProvider), URL: \(resolvedBaseURL), Model: \(resolvedModel)"
                )
                print(
                    "[Translation] Request: \(resolvedLanguages.sourceLanguage) → \(resolvedLanguages.targetLanguage), text length: \(text.count)"
                )

                do {
                    let (bytes, response) = try await session.bytes(for: request)
                    guard let httpResponse = response as? HTTPURLResponse else {
                        print("[Translation] ERROR: Invalid response type")
                        continuation.yield(.failed(TranslationErrorPresentation(messageKey: "panel.error.unknown")))
                        continuation.finish()
                        return
                    }
                    print("[Translation] Response status: \(httpResponse.statusCode)")
                    guard (200...299).contains(httpResponse.statusCode) else {
                        print("[Translation] ERROR: HTTP \(httpResponse.statusCode)")
                        let errorData = try? await Self.data(from: bytes, maxBytes: Self.maxErrorBodyBytes)
                        continuation.yield(
                            .failed(Self.httpFailurePresentation(statusCode: httpResponse.statusCode, data: errorData)))
                        continuation.finish()
                        return
                    }
                    var tokenCount = 0
                    for try await line in bytes.lines {
                        if let token = adapter.parseStreamChunk(line) {
                            tokenCount += 1
                            continuation.yield(.token(token))
                        }
                    }
                    print("[Translation] Stream complete, \(tokenCount) tokens received")
                } catch {
                    print("[Translation] ERROR: \(error)")
                    if let presentationError = Self.presentationError(for: error) {
                        continuation.yield(.failed(presentationError))
                    }
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    public func testConnection() async -> Bool {
        let endpoint = endpointStore.hasStoredEndpoints() ? try? endpointStore.activeEndpoint() : nil
        let adapter =
            endpoint.map { ProviderAdapterFactory.adapter(for: $0.providerKind) }
            ?? ProviderAdapterFactory.adapter(for: currentProvider)
        let baseURL = endpoint?.baseURL ?? currentBaseURL
        let apiKey =
            endpoint.flatMap { keychainService.retrieve(account: $0.apiKeyReference) }
            ?? keychainService.retrieve()
            ?? ""
        guard !apiKey.isEmpty || endpoint?.allowsEmptyAPIKey == true else { return false }
        let request = adapter.makeModelsRequest(apiKey: apiKey, baseURL: baseURL)
        do {
            let (_, response) = try await session.data(for: request)
            guard let httpResponse = response as? HTTPURLResponse else { return false }
            return (200...299).contains(httpResponse.statusCode)
        } catch {
            return false
        }
    }

    static func buildSystemPrompt(
        basePrompt: String? = SettingsStore.Defaults.translationSystemPrompt,
        preserveTerms: Bool,
        detectedLanguage: TranslationLanguage? = nil
    ) -> String {
        TranslationPromptBuilder().build(
            basePrompt: basePrompt,
            preserveTerms: preserveTerms,
            detectedLanguage: detectedLanguage
        )
    }

    static func resolveRequestSettings(
        _ request: TranslationRequest,
        snapshot: TranslationPreferencesSnapshot
    ) -> (model: String, preserveTerms: Bool, systemPrompt: String) {
        let model =
            request.modelName
            ?? snapshot.modelName
        let preserveTerms =
            request.preserveTerms
            ?? snapshot.preserveTerms
        return (model, preserveTerms, request.systemPrompt ?? snapshot.systemPrompt)
    }

    static func presentationError(
        for error: Error,
        fallbackDetail: String? = nil
    ) -> TranslationErrorPresentation? {
        if error is CancellationError {
            return nil
        }

        if let urlError = error as? URLError {
            switch urlError.code {
            case .timedOut:
                return TranslationErrorPresentation(
                    messageKey: "panel.error.timeout",
                    detail: "The request timed out."
                )
            case .cancelled:
                return nil
            case .cannotFindHost:
                return TranslationErrorPresentation(
                    messageKey: "panel.error.network",
                    detail: "A server with the specified hostname could not be found."
                )
            default:
                return TranslationErrorPresentation(
                    messageKey: "panel.error.network",
                    detail: urlError.localizedDescription
                )
            }
        }

        return TranslationErrorPresentation(
            messageKey: "panel.error.unknown",
            detail: fallbackDetail ?? error.localizedDescription
        )
    }

    static func httpFailurePresentation(statusCode: Int, data: Data? = nil) -> TranslationErrorPresentation {
        let providerMessage = data.flatMap(shortProviderMessage(from:))
        let detail = [statusDetail(statusCode), providerMessage]
            .compactMap { $0 }
            .joined(separator: " · ")
        return TranslationErrorPresentation(
            messageKey: "panel.error.http",
            detail: detail.isEmpty ? nil : detail
        )
    }

    static func statusDetail(_ statusCode: Int) -> String {
        "HTTP \(statusCode)"
    }

    static func shortProviderMessage(from data: Data) -> String? {
        guard !data.isEmpty,
            let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else { return nil }

        let candidates: [Any?] = [
            (object["error"] as? [String: Any])?["message"],
            object["message"],
            object["detail"],
        ]

        for candidate in candidates {
            guard let raw = candidate as? String else { continue }
            let collapsed =
                raw
                .replacingOccurrences(of: "\n", with: " ")
                .replacingOccurrences(of: "\r", with: " ")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard !collapsed.isEmpty else { continue }
            return String(collapsed.prefix(160))
        }

        return nil
    }

    private static func data(from bytes: URLSession.AsyncBytes, maxBytes: Int) async throws -> Data {
        var data = Data()
        for try await byte in bytes {
            guard data.count < maxBytes else { break }
            data.append(byte)
        }
        return data
    }
}

extension TranslationService:
    TranslationProvider,
    TranslationRequestResolving,
    TranslationRequestFreezing
{
    public func frozenRequest(_ request: TranslationRequest) -> TranslationRequest {
        let endpoint =
            request.endpoint
            ?? (endpointStore.hasStoredEndpoints() ? try? endpointStore.activeEndpoint() : nil)
        let settings: (model: String, preserveTerms: Bool, systemPrompt: String)
        if let model = request.modelName,
            let preserveTerms = request.preserveTerms,
            let systemPrompt = request.systemPrompt
        {
            settings = (model, preserveTerms, systemPrompt)
        } else {
            settings = Self.resolveRequestSettings(
                request,
                snapshot: translationPreferences.translationSnapshot()
            )
        }
        return TranslationRequest(
            text: request.text,
            sourceLanguage: request.sourceLanguage,
            targetLanguage: request.targetLanguage,
            secondaryTargetLanguage: request.secondaryTargetLanguage,
            modelName: request.modelName ?? endpoint?.defaultModel ?? settings.model,
            preserveTerms: settings.preserveTerms,
            systemPrompt: settings.systemPrompt,
            endpoint: endpoint
        )
    }

    public func translate(_ request: TranslationRequest) -> AsyncStream<TranslationStreamEvent> {
        let settings: (model: String, preserveTerms: Bool, systemPrompt: String)
        if let model = request.modelName,
            let preserveTerms = request.preserveTerms,
            let systemPrompt = request.systemPrompt
        {
            settings = (model, preserveTerms, systemPrompt)
        } else {
            settings = Self.resolveRequestSettings(
                request,
                snapshot: translationPreferences.translationSnapshot()
            )
        }
        return translate(
            text: request.text,
            sourceLanguage: request.sourceLanguage,
            targetLanguage: request.targetLanguage,
            secondaryTargetLanguage: request.secondaryTargetLanguage ?? SettingsStore.Defaults.secondaryTargetLanguage,
            model: settings.model,
            preserveTerms: settings.preserveTerms,
            systemPrompt: settings.systemPrompt,
            endpoint: request.endpoint
        )
    }
}
