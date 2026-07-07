import Foundation
import LumaTranslatorCore
import LumaTranslatorServices

public protocol ModelEndpointManaging: AnyObject {
    func loadEndpoints() throws -> [ModelEndpoint]
    func activeEndpointID() -> UUID?
    func setActiveEndpoint(id: UUID) throws
    func upsertEndpoint(_ endpoint: ModelEndpoint, makeActive: Bool) throws
    func deleteEndpoint(id: UUID) throws
}

public protocol ModelCatalogProviding: AnyObject {
    func cachedCandidates(for endpoint: ModelEndpoint) -> [String]
    @MainActor
    func refreshModels(for endpoint: ModelEndpoint) async throws -> [String]
    @MainActor
    func testConnection(for endpoint: ModelEndpoint) async -> Result<Void, ModelCatalogError>
}

extension ModelEndpointStore: ModelEndpointManaging {}
extension ModelCatalogService: ModelCatalogProviding {}
