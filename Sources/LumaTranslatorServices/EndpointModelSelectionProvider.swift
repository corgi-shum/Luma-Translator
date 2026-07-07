import Foundation
import LumaTranslatorCore

public protocol EndpointModelSelectingStore: AnyObject {
    func activeEndpoint() throws -> ModelEndpoint
    func upsertEndpoint(_ endpoint: ModelEndpoint, makeActive: Bool) throws
}

extension ModelEndpointStore: EndpointModelSelectingStore {}

public final class EndpointModelSelectionProvider: TranslationModelSelectionProviding {
    private let endpointStore: any EndpointModelSelectingStore
    private let catalogService: ModelCatalogService

    public init(
        endpointStore: any EndpointModelSelectingStore = ModelEndpointStore(),
        catalogService: ModelCatalogService = ModelCatalogService(keychainService: KeychainService())
    ) {
        self.endpointStore = endpointStore
        self.catalogService = catalogService
    }

    public func modelMenuState() -> TranslationModelMenuState {
        guard let endpoint = try? endpointStore.activeEndpoint() else {
            return TranslationModelMenuState(
                currentModelName: SettingsStore.Defaults.modelName,
                candidateModelNames: []
            )
        }

        return TranslationModelMenuState(
            currentModelName: endpoint.defaultModel,
            candidateModelNames: catalogService.cachedCandidates(for: endpoint)
        )
    }

    @discardableResult
    public func selectModel(named modelName: String) throws -> Bool {
        let normalized = modelName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalized.isEmpty else { return false }

        var endpoint = try endpointStore.activeEndpoint()
        guard endpoint.defaultModel != normalized else { return false }

        endpoint.defaultModel = normalized
        endpoint.updatedAt = Date()
        try endpointStore.upsertEndpoint(endpoint, makeActive: true)
        return true
    }
}
