import Foundation
import LumaTranslatorCore

public enum ModelEndpointStoreError: Error, Equatable {
    case activeEndpointDeletionWouldLeaveNoEndpoints
}

public final class ModelEndpointStore: @unchecked Sendable {
    private static let sharedLock = NSRecursiveLock()

    private let defaults: UserDefaults
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func loadEndpoints() throws -> [ModelEndpoint] {
        Self.sharedLock.lock()
        defer { Self.sharedLock.unlock() }
        return try loadEndpointsLocked()
    }

    public func saveEndpoints(_ endpoints: [ModelEndpoint], activeID: UUID?) throws {
        Self.sharedLock.lock()
        defer { Self.sharedLock.unlock() }
        try saveEndpointsLocked(endpoints, activeID: activeID)
    }

    public func activeEndpointID() -> UUID? {
        Self.sharedLock.lock()
        defer { Self.sharedLock.unlock() }
        return activeEndpointIDLocked()
    }

    public func hasStoredEndpoints() -> Bool {
        Self.sharedLock.lock()
        defer { Self.sharedLock.unlock() }
        guard let data = defaults.data(forKey: SettingsStore.Keys.modelEndpoints),
            let endpoints = try? decoder.decode([ModelEndpoint].self, from: data)
        else {
            return false
        }
        return !endpoints.isEmpty
    }

    public func activeEndpoint() throws -> ModelEndpoint {
        Self.sharedLock.lock()
        defer { Self.sharedLock.unlock() }
        let endpoints = try loadEndpointsLocked()
        if let activeID = activeEndpointIDLocked(),
            let endpoint = endpoints.first(where: { $0.id == activeID })
        {
            return endpoint
        }
        let fallback = endpoints[0]
        try saveEndpointsLocked(endpoints, activeID: fallback.id)
        return fallback
    }

    public func upsertEndpoint(_ endpoint: ModelEndpoint, makeActive: Bool) throws {
        Self.sharedLock.lock()
        defer { Self.sharedLock.unlock() }
        var endpoints = try loadEndpointsLocked()
        if let index = endpoints.firstIndex(where: { $0.id == endpoint.id }) {
            endpoints[index] = endpoint
        } else {
            endpoints.append(endpoint)
        }
        try saveEndpointsLocked(endpoints, activeID: makeActive ? endpoint.id : activeEndpointIDLocked())
    }

    public func deleteEndpoint(id: UUID) throws {
        Self.sharedLock.lock()
        defer { Self.sharedLock.unlock() }
        var endpoints = try loadEndpointsLocked()
        endpoints.removeAll { $0.id == id }
        guard !endpoints.isEmpty else {
            throw ModelEndpointStoreError.activeEndpointDeletionWouldLeaveNoEndpoints
        }
        let nextActive = activeEndpointIDLocked() == id ? endpoints[0].id : activeEndpointIDLocked()
        try saveEndpointsLocked(endpoints, activeID: nextActive)
    }

    public func setActiveEndpoint(id: UUID) throws {
        Self.sharedLock.lock()
        defer { Self.sharedLock.unlock() }
        let endpoints = try loadEndpointsLocked()
        guard endpoints.contains(where: { $0.id == id }) else { return }
        try saveEndpointsLocked(endpoints, activeID: id)
    }

    private func loadEndpointsLocked() throws -> [ModelEndpoint] {
        if let data = defaults.data(forKey: SettingsStore.Keys.modelEndpoints) {
            let endpoints = try decoder.decode([ModelEndpoint].self, from: data)
            if !endpoints.isEmpty {
                return endpoints
            }
        }

        let migrated = [makeLegacyEndpoint()]
        try saveEndpointsLocked(migrated, activeID: migrated[0].id)
        return migrated
    }

    private func saveEndpointsLocked(_ endpoints: [ModelEndpoint], activeID: UUID?) throws {
        let data = try encoder.encode(endpoints)
        defaults.set(data, forKey: SettingsStore.Keys.modelEndpoints)
        if let activeID {
            defaults.set(activeID.uuidString, forKey: SettingsStore.Keys.activeModelEndpointID)
        } else {
            defaults.removeObject(forKey: SettingsStore.Keys.activeModelEndpointID)
        }
    }

    private func activeEndpointIDLocked() -> UUID? {
        guard let raw = defaults.string(forKey: SettingsStore.Keys.activeModelEndpointID) else {
            return nil
        }
        return UUID(uuidString: raw)
    }

    private func makeLegacyEndpoint() -> ModelEndpoint {
        let provider = defaults.string(forKey: SettingsStore.Keys.modelProvider) ?? SettingsStore.Defaults.modelProvider
        let model = defaults.string(forKey: SettingsStore.Keys.modelName) ?? SettingsStore.Defaults.modelName
        let customBaseURL = defaults.string(forKey: SettingsStore.Keys.baseURL) ?? ""

        let template: ModelEndpointTemplate
        switch provider {
        case "Anthropic":
            template = .anthropic
        case "Local":
            template = .ollama
        default:
            template = .openAI
        }

        var endpoint = template.makeEndpoint()
        endpoint.displayName = provider
        endpoint.defaultModel = model
        if !customBaseURL.isEmpty || provider == "OpenAI" {
            endpoint.baseURL = customBaseURL.isEmpty ? template.baseURL : customBaseURL
        }
        endpoint.updatedAt = Date()
        return endpoint
    }
}
