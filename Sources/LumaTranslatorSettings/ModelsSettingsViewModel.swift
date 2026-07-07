import Foundation
import Observation
import SwiftUI
import LumaTranslatorCore
import LumaTranslatorServices

public enum ConnectionState: Sendable, Equatable {
    case untested
    case testing
    case success
    case failure(String)

    public static func == (lhs: ConnectionState, rhs: ConnectionState) -> Bool {
        switch (lhs, rhs) {
        case (.untested, .untested), (.testing, .testing), (.success, .success): true
        case (.failure, .failure): true
        default: false
        }
    }

    public var color: Color {
        switch self {
        case .untested: .gray
        case .testing: .orange
        case .success: .green
        case .failure: .red
        }
    }

    @MainActor
    public func label(languageManager: LanguageManager) -> String {
        switch self {
        case .untested: AppLocalization.string("settings.models.status.untested", languageManager: languageManager)
        case .testing: AppLocalization.string("settings.models.status.testing", languageManager: languageManager)
        case .success: AppLocalization.string("settings.models.status.success", languageManager: languageManager)
        case .failure: AppLocalization.string("settings.models.status.failure", languageManager: languageManager)
        }
    }
}

public enum RefreshState: Equatable {
    case idle
    case refreshing
    case success
    case failure(String)
}

@MainActor
@Observable
public final class ModelsSettingsViewModel {
    public private(set) var endpoints: [ModelEndpoint] = []
    public var selectedEndpointID: UUID?
    public var modelCandidates: [String] = []
    public var refreshState: RefreshState = .idle
    public var statusMessage = ""

    public var connectionTestState: ConnectionState = .untested
    public var endpointConnectionStatus: [UUID: ConnectionState] = [:]

    private let endpointManager: any ModelEndpointManaging
    private let catalog: any ModelCatalogProviding
    private let autoRevertDelay: Duration
    private var autoRevertTask: Task<Void, Never>?

    public var selectedEndpoint: ModelEndpoint? {
        endpoints.first { $0.id == selectedEndpointID }
    }

    public var refreshFailureMessage: String? {
        if case .failure(let message) = refreshState {
            return message
        }
        return nil
    }

    public var connectionFailureMessage: String? {
        if case .failure(let message) = connectionTestState {
            return message
        }
        return nil
    }

    public init(
        endpointManager: any ModelEndpointManaging,
        catalog: any ModelCatalogProviding
    ) {
        self.endpointManager = endpointManager
        self.catalog = catalog
        self.autoRevertDelay = .seconds(3)
        reload()
    }

    init(
        endpointManager: any ModelEndpointManaging,
        catalog: any ModelCatalogProviding,
        autoRevertDelay: Duration
    ) {
        self.endpointManager = endpointManager
        self.catalog = catalog
        self.autoRevertDelay = autoRevertDelay
        reload()
    }

    public convenience init(
        endpointStore: ModelEndpointStore = ModelEndpointStore(),
        keychainService: any KeychainProvider,
        catalogService: ModelCatalogService? = nil
    ) {
        self.init(
            endpointManager: endpointStore,
            catalog: catalogService ?? ModelCatalogService(keychainService: keychainService)
        )
    }

    public func reload() {
        endpoints = (try? endpointManager.loadEndpoints()) ?? [ModelEndpointTemplate.openAI.makeEndpoint()]
        selectedEndpointID = endpointManager.activeEndpointID() ?? endpoints.first?.id
        refreshCandidatesFromCache()
    }

    public func selectEndpoint(id: UUID) {
        do {
            try endpointManager.setActiveEndpoint(id: id)
            selectedEndpointID = id
            autoRevertTask?.cancel()
            refreshState = .idle
            statusMessage = ""
            connectionTestState = .untested
            refreshCandidatesFromCache()
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    public func createEndpoint(from template: ModelEndpointTemplate) {
        let endpoint = template.makeEndpoint()
        do {
            try endpointManager.upsertEndpoint(endpoint, makeActive: true)
            reload()
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    public func updateSelectedEndpoint(_ update: (inout ModelEndpoint) -> Void) {
        guard var endpoint = selectedEndpoint else { return }
        update(&endpoint)
        endpoint.updatedAt = Date()
        do {
            try endpointManager.upsertEndpoint(endpoint, makeActive: true)
            reload()
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    public func deleteSelectedEndpoint() {
        guard let selectedEndpointID else { return }
        do {
            try endpointManager.deleteEndpoint(id: selectedEndpointID)
            reload()
        } catch {
            statusMessage = AppLocalization.string("settings.models.error.atLeastOneEndpoint")
        }
    }

    public func refreshModels() async {
        guard var endpoint = selectedEndpoint else { return }
        autoRevertTask?.cancel()
        refreshState = .refreshing
        do {
            let models = try await catalog.refreshModels(for: endpoint)
            endpoint.cachedModels = models
            endpoint.updatedAt = Date()
            try endpointManager.upsertEndpoint(endpoint, makeActive: true)
            if models.isEmpty {
                refreshState = .idle
            } else {
                refreshState = .success
                scheduleAutoRevert()
            }
            reload()
        } catch {
            refreshState = .failure(error.localizedDescription)
            scheduleAutoRevert()
        }
    }

    private func scheduleAutoRevert() {
        autoRevertTask?.cancel()
        let delay = autoRevertDelay
        autoRevertTask = Task { [weak self] in
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled, let self else { return }
            self.refreshState = .idle
        }
    }

    public func testConnection() async {
        guard let endpoint = selectedEndpoint else { return }
        connectionTestState = .testing
        endpointConnectionStatus[endpoint.id] = .testing
        let result = await catalog.testConnection(for: endpoint)
        switch result {
        case .success:
            connectionTestState = .success
            endpointConnectionStatus[endpoint.id] = .success
        case .failure(let error):
            connectionTestState = .failure(error.localizedDescription)
            endpointConnectionStatus[endpoint.id] = .failure(error.localizedDescription)
        }
    }

    public func connectionStatus(for endpointID: UUID) -> ConnectionState {
        endpointConnectionStatus[endpointID] ?? .untested
    }

    public func refreshCandidatesFromCache() {
        guard let selectedEndpoint else {
            modelCandidates = []
            return
        }
        modelCandidates = catalog.cachedCandidates(for: selectedEndpoint)
    }
}
