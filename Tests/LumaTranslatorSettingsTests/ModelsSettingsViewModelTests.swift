import XCTest
@testable import LumaTranslatorSettings
import LumaTranslatorCore
import LumaTranslatorServices

final class ModelsSettingsViewModelTests: XCTestCase {
    @MainActor
    func testLoadsMigratedEndpointAndSelectsActive() throws {
        let suiteName = "ModelsSettingsViewModelTests.migration.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        defaults.removePersistentDomain(forName: suiteName)
        defaults.set("OpenAI", forKey: SettingsStore.Keys.modelProvider)
        defaults.set("gpt-4.1", forKey: SettingsStore.Keys.modelName)
        let store = ModelEndpointStore(defaults: defaults)

        let viewModel = ModelsSettingsViewModel(
            endpointStore: store,
            keychainService: CompositionKeychainProvider()
        )

        XCTAssertEqual(viewModel.endpoints.count, 1)
        XCTAssertEqual(viewModel.selectedEndpoint?.defaultModel, "gpt-4.1")
        XCTAssertEqual(viewModel.selectedEndpointID, store.activeEndpointID())
    }

    @MainActor
    func testCanBeConstructedUsingOnlyFocusedPorts() {
        let endpoint = ModelEndpointTemplate.openAI.makeEndpoint()
        let manager = InMemoryEndpointManager(endpoints: [endpoint], activeID: endpoint.id)
        let catalog = RecordingModelCatalog(cachedModels: ["cached-model"])

        let viewModel = ModelsSettingsViewModel(endpointManager: manager, catalog: catalog)

        XCTAssertEqual(viewModel.selectedEndpoint, endpoint)
        XCTAssertEqual(viewModel.modelCandidates, ["cached-model"])
    }

    @MainActor
    func testReloadLoadsEndpointsAndSelectsActiveEndpoint() {
        let first = ModelEndpointTemplate.openAI.makeEndpoint()
        let second = ModelEndpointTemplate.ollama.makeEndpoint()
        let manager = InMemoryEndpointManager(endpoints: [first, second], activeID: second.id)

        let viewModel = makeViewModel(manager: manager)

        XCTAssertEqual(viewModel.endpoints, [first, second])
        XCTAssertEqual(viewModel.selectedEndpoint, second)
    }

    @MainActor
    func testAddingTemplateCreatesAndSelectsEndpoint() {
        let manager = InMemoryEndpointManager()
        let viewModel = makeViewModel(manager: manager)

        viewModel.createEndpoint(from: .ollama)

        XCTAssertEqual(viewModel.selectedEndpoint?.displayName, "Ollama")
        XCTAssertEqual(viewModel.selectedEndpoint?.baseURL, "http://localhost:11434/v1")
        XCTAssertEqual(manager.upserts.last?.makeActive, true)
    }

    @MainActor
    func testManualModelEditPersists() {
        let manager = InMemoryEndpointManager()
        let viewModel = makeViewModel(manager: manager)

        viewModel.updateSelectedEndpoint { endpoint in
            endpoint.defaultModel = "custom-model"
        }

        XCTAssertEqual(manager.endpoints.first?.defaultModel, "custom-model")
        XCTAssertEqual(manager.upserts.last?.endpoint.defaultModel, "custom-model")
    }

    @MainActor
    func testDeleteSelectedEndpointUsesManagerAndSelectsRemainingEndpoint() {
        let first = ModelEndpointTemplate.openAI.makeEndpoint()
        let second = ModelEndpointTemplate.ollama.makeEndpoint()
        let manager = InMemoryEndpointManager(endpoints: [first, second], activeID: first.id)
        let viewModel = makeViewModel(manager: manager)

        viewModel.deleteSelectedEndpoint()

        XCTAssertEqual(manager.deletedIDs, [first.id])
        XCTAssertEqual(viewModel.selectedEndpoint, second)
    }

    @MainActor
    func testSelectEndpointPersistsSelectionAndResetsRefreshState() {
        let first = ModelEndpointTemplate.openAI.makeEndpoint()
        let second = ModelEndpointTemplate.ollama.makeEndpoint()
        let manager = InMemoryEndpointManager(endpoints: [first, second], activeID: first.id)
        let viewModel = makeViewModel(manager: manager)
        viewModel.refreshState = .failure("old failure")

        viewModel.selectEndpoint(id: second.id)

        XCTAssertEqual(manager.selectedIDs, [second.id])
        XCTAssertEqual(viewModel.selectedEndpointID, second.id)
        XCTAssertEqual(viewModel.refreshState, .idle)
    }

    @MainActor
    func testRefreshStateIsIdleInitially() {
        XCTAssertEqual(makeViewModel().refreshState, .idle)
    }

    @MainActor
    func testRefreshModelsPersistsModelsAndTransitionsToSuccessState() async {
        let manager = InMemoryEndpointManager()
        let catalog = RecordingModelCatalog()
        catalog.refreshResult = .success(["gpt-4", "gpt-3.5-turbo"])
        let viewModel = makeViewModel(manager: manager, catalog: catalog)

        await viewModel.refreshModels()

        XCTAssertEqual(viewModel.refreshState, .success)
        XCTAssertEqual(manager.endpoints.first?.cachedModels, ["gpt-4", "gpt-3.5-turbo"])
        XCTAssertEqual(catalog.refreshedEndpointIDs, [manager.activeID!])
    }

    @MainActor
    func testRefreshModelsTransitionsToFailureStateOnError() async {
        let catalog = RecordingModelCatalog()
        catalog.refreshResult = .failure(TestError.networkTimeout)
        let viewModel = makeViewModel(catalog: catalog)

        await viewModel.refreshModels()

        XCTAssertEqual(viewModel.refreshFailureMessage, "Connection timed out")
    }

    @MainActor
    func testActionFailureMessagesExposeInlineTextOnlyForFailures() async {
        let catalog = RecordingModelCatalog()
        catalog.refreshResult = .failure(TestError.networkTimeout)
        catalog.connectionResult = .failure(.missingAPIKey)
        let viewModel = makeViewModel(catalog: catalog)

        XCTAssertNil(viewModel.refreshFailureMessage)
        XCTAssertNil(viewModel.connectionFailureMessage)

        await viewModel.refreshModels()
        XCTAssertEqual(viewModel.refreshFailureMessage, "Connection timed out")
        XCTAssertNil(viewModel.connectionFailureMessage)

        await viewModel.testConnection()
        XCTAssertEqual(viewModel.connectionFailureMessage, "API key is required for this endpoint.")
    }

    @MainActor
    func testConnectionSuccessIsRecordedForSelectedEndpoint() async {
        let manager = InMemoryEndpointManager()
        let catalog = RecordingModelCatalog()
        catalog.connectionResult = .success(())
        let viewModel = makeViewModel(manager: manager, catalog: catalog)

        await viewModel.testConnection()

        XCTAssertEqual(viewModel.connectionTestState, .success)
        XCTAssertEqual(viewModel.connectionStatus(for: manager.activeID!), .success)
        XCTAssertEqual(catalog.testedEndpointIDs, [manager.activeID!])
    }

    @MainActor
    func testRefreshCandidatesUsesCatalogCache() {
        let catalog = RecordingModelCatalog(cachedModels: ["catalog-cache"])
        let viewModel = makeViewModel(catalog: catalog)

        XCTAssertEqual(viewModel.modelCandidates, ["catalog-cache"])
        XCTAssertEqual(catalog.cachedEndpointIDs.count, 1)
    }

    @MainActor
    func testRefreshStateAutoRevertsToIdleAfterSuccess() async throws {
        let catalog = RecordingModelCatalog()
        catalog.refreshResult = .success(["gpt-4"])
        let viewModel = makeViewModel(catalog: catalog, autoRevertDelay: .milliseconds(10))

        await viewModel.refreshModels()
        XCTAssertEqual(viewModel.refreshState, .success)

        let deadline = ContinuousClock.now.advanced(by: .seconds(1))
        while viewModel.refreshState != .idle, ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(10))
        }
        XCTAssertEqual(viewModel.refreshState, .idle)
    }

    @MainActor
    private func makeViewModel(
        manager: InMemoryEndpointManager = InMemoryEndpointManager(),
        catalog: RecordingModelCatalog = RecordingModelCatalog(),
        autoRevertDelay: Duration = .seconds(3)
    ) -> ModelsSettingsViewModel {
        ModelsSettingsViewModel(
            endpointManager: manager,
            catalog: catalog,
            autoRevertDelay: autoRevertDelay
        )
    }
}

private final class CompositionKeychainProvider: KeychainProvider, @unchecked Sendable {
    func contains(account: String) -> Bool { false }
    func retrieve() -> String? { nil }
    func retrieve(account: String) -> String? { nil }
}

private final class InMemoryEndpointManager: ModelEndpointManaging {
    private static func defaultEndpoint() -> ModelEndpoint {
        ModelEndpointTemplate.openAI.makeEndpoint()
    }

    var endpoints: [ModelEndpoint]
    var activeID: UUID?
    private(set) var selectedIDs: [UUID] = []
    private(set) var deletedIDs: [UUID] = []
    private(set) var upserts: [(endpoint: ModelEndpoint, makeActive: Bool)] = []

    init(endpoints: [ModelEndpoint]? = nil, activeID: UUID? = nil) {
        let endpoints = endpoints ?? [Self.defaultEndpoint()]
        self.endpoints = endpoints
        self.activeID = activeID ?? endpoints.first?.id
    }

    func loadEndpoints() throws -> [ModelEndpoint] {
        endpoints
    }

    func activeEndpointID() -> UUID? {
        activeID
    }

    func setActiveEndpoint(id: UUID) throws {
        selectedIDs.append(id)
        guard endpoints.contains(where: { $0.id == id }) else { return }
        activeID = id
    }

    func upsertEndpoint(_ endpoint: ModelEndpoint, makeActive: Bool) throws {
        upserts.append((endpoint, makeActive))
        if let index = endpoints.firstIndex(where: { $0.id == endpoint.id }) {
            endpoints[index] = endpoint
        } else {
            endpoints.append(endpoint)
        }
        if makeActive {
            activeID = endpoint.id
        }
    }

    func deleteEndpoint(id: UUID) throws {
        guard endpoints.count > 1 else {
            throw TestEndpointError.cannotDeleteLastEndpoint
        }
        deletedIDs.append(id)
        endpoints.removeAll { $0.id == id }
        if activeID == id {
            activeID = endpoints.first?.id
        }
    }
}

private final class RecordingModelCatalog: ModelCatalogProviding {
    var cachedModels: [String]?
    var refreshResult: Result<[String], Error> = .success([])
    var connectionResult: Result<Void, ModelCatalogError> = .success(())
    private(set) var cachedEndpointIDs: [UUID] = []
    private(set) var refreshedEndpointIDs: [UUID] = []
    private(set) var testedEndpointIDs: [UUID] = []

    init(cachedModels: [String]? = nil) {
        self.cachedModels = cachedModels
    }

    func cachedCandidates(for endpoint: ModelEndpoint) -> [String] {
        cachedEndpointIDs.append(endpoint.id)
        return cachedModels ?? endpoint.cachedModels
    }

    func refreshModels(for endpoint: ModelEndpoint) async throws -> [String] {
        refreshedEndpointIDs.append(endpoint.id)
        return try refreshResult.get()
    }

    func testConnection(for endpoint: ModelEndpoint) async -> Result<Void, ModelCatalogError> {
        testedEndpointIDs.append(endpoint.id)
        return connectionResult
    }
}

private enum TestError: LocalizedError {
    case networkTimeout

    var errorDescription: String? {
        "Connection timed out"
    }
}

private enum TestEndpointError: Error {
    case cannotDeleteLastEndpoint
}
