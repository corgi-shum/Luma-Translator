import Foundation
import LumaTranslatorCore
import LumaTranslatorServices

public protocol ModelConfigurationChecking: Sendable {
    func activeEndpointMissingRequiredAPIKey() -> Bool
}

public struct ModelConfigurationPreflight: ModelConfigurationChecking {
    private let endpointStore: ModelEndpointStore
    private let keychainService: any KeychainProvider

    public init(
        endpointStore: ModelEndpointStore = ModelEndpointStore(),
        keychainService: any KeychainProvider
    ) {
        self.endpointStore = endpointStore
        self.keychainService = keychainService
    }

    public func activeEndpointMissingRequiredAPIKey() -> Bool {
        guard let endpoint = try? endpointStore.activeEndpoint(),
            !endpoint.allowsEmptyAPIKey
        else {
            return false
        }

        let apiKey =
            keychainService.retrieve(account: endpoint.apiKeyReference)
            ?? keychainService.retrieve()
            ?? ""
        return apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

public struct PassingModelConfigurationChecker: ModelConfigurationChecking {
    public init() {}
    public func activeEndpointMissingRequiredAPIKey() -> Bool { false }
}
