import XCTest
@testable import LumaTranslatorServices
import LumaTranslatorCore

final class ModelEndpointStoreTests: XCTestCase {
    private var defaults: UserDefaults!
    private var suiteName: String!

    override func setUp() {
        super.setUp()
        suiteName = "ModelEndpointStoreTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        suiteName = nil
        super.tearDown()
    }

    func testCreatesMigratedDefaultWhenNoEndpointsExist() throws {
        defaults.set("OpenAI", forKey: SettingsStore.Keys.modelProvider)
        defaults.set("gpt-4.1-mini", forKey: SettingsStore.Keys.modelName)
        defaults.set("https://custom.example/v1", forKey: SettingsStore.Keys.baseURL)

        let store = ModelEndpointStore(defaults: defaults)
        let endpoints = try store.loadEndpoints()

        XCTAssertEqual(endpoints.count, 1)
        XCTAssertEqual(endpoints[0].displayName, "OpenAI")
        XCTAssertEqual(endpoints[0].providerKind, .openAICompatible)
        XCTAssertEqual(endpoints[0].baseURL, "https://custom.example/v1")
        XCTAssertEqual(endpoints[0].defaultModel, "gpt-4.1-mini")
        XCTAssertEqual(store.activeEndpointID(), endpoints[0].id)
    }

    func testMigratesAnthropicProvider() throws {
        defaults.set("Anthropic", forKey: SettingsStore.Keys.modelProvider)
        defaults.set("claude-sonnet-4-20250514", forKey: SettingsStore.Keys.modelName)

        let store = ModelEndpointStore(defaults: defaults)
        let endpoint = try XCTUnwrap(store.loadEndpoints().first)

        XCTAssertEqual(endpoint.providerKind, .anthropic)
        XCTAssertEqual(endpoint.baseURL, "https://api.anthropic.com/v1")
    }

    func testEmptyStoredEndpointListMigratesLegacySettings() throws {
        let store = ModelEndpointStore(defaults: defaults)
        try store.saveEndpoints([], activeID: nil)

        let endpoints = try store.loadEndpoints()

        XCTAssertEqual(endpoints.count, 1)
        XCTAssertEqual(endpoints[0].displayName, SettingsStore.Defaults.modelProvider)
        XCTAssertEqual(store.activeEndpointID(), endpoints[0].id)
    }

    func testMigratesLocalProviderToOllamaEndpoint() throws {
        defaults.set("Local", forKey: SettingsStore.Keys.modelProvider)

        let store = ModelEndpointStore(defaults: defaults)
        let endpoint = try XCTUnwrap(store.loadEndpoints().first)

        XCTAssertEqual(endpoint.displayName, "Local")
        XCTAssertEqual(endpoint.baseURL, "http://localhost:11434/v1")
        XCTAssertTrue(endpoint.allowsEmptyAPIKey)
    }

    func testMissingLegacyProviderDefaultsToOpenAI() throws {
        let store = ModelEndpointStore(defaults: defaults)
        let endpoint = try XCTUnwrap(store.loadEndpoints().first)

        XCTAssertEqual(endpoint.displayName, "OpenAI")
        XCTAssertEqual(endpoint.providerKind, .openAICompatible)
        XCTAssertEqual(endpoint.baseURL, "https://api.openai.com/v1")
    }

    func testSaveAndReloadRoundTripsEndpointsAndActiveID() throws {
        let first = ModelEndpointTemplate.openAI.makeEndpoint()
        let second = ModelEndpointTemplate.ollama.makeEndpoint()
        let store = ModelEndpointStore(defaults: defaults)

        try store.saveEndpoints([first, second], activeID: second.id)

        XCTAssertEqual(try store.loadEndpoints(), [first, second])
        XCTAssertEqual(store.activeEndpointID(), second.id)
    }

    func testDeleteActiveEndpointPromotesFirstRemainingEndpoint() throws {
        let first = ModelEndpointTemplate.openAI.makeEndpoint()
        let second = ModelEndpointTemplate.ollama.makeEndpoint()
        let store = ModelEndpointStore(defaults: defaults)
        try store.saveEndpoints([first, second], activeID: first.id)

        try store.deleteEndpoint(id: first.id)

        XCTAssertEqual(try store.loadEndpoints(), [second])
        XCTAssertEqual(store.activeEndpointID(), second.id)
    }

    func testActiveEndpointPromotesFirstWhenStoredActiveIDIsInvalid() throws {
        let first = ModelEndpointTemplate.openAI.makeEndpoint()
        let second = ModelEndpointTemplate.ollama.makeEndpoint()
        let store = ModelEndpointStore(defaults: defaults)
        try store.saveEndpoints([first, second], activeID: UUID())

        let active = try store.activeEndpoint()

        XCTAssertEqual(active, first)
        XCTAssertEqual(store.activeEndpointID(), first.id)
    }

    func testUpsertInsertsUpdatesAndCanMakeActive() throws {
        let first = ModelEndpointTemplate.openAI.makeEndpoint()
        var second = ModelEndpointTemplate.ollama.makeEndpoint()
        let store = ModelEndpointStore(defaults: defaults)
        try store.saveEndpoints([first], activeID: first.id)

        try store.upsertEndpoint(second, makeActive: true)
        second.defaultModel = "llama3.2"
        try store.upsertEndpoint(second, makeActive: false)

        XCTAssertEqual(try store.loadEndpoints(), [first, second])
        XCTAssertEqual(store.activeEndpointID(), second.id)
    }

    func testDeleteLastEndpointThrows() throws {
        let endpoint = ModelEndpointTemplate.openAI.makeEndpoint()
        let store = ModelEndpointStore(defaults: defaults)
        try store.saveEndpoints([endpoint], activeID: endpoint.id)

        XCTAssertThrowsError(try store.deleteEndpoint(id: endpoint.id)) { error in
            XCTAssertEqual(error as? ModelEndpointStoreError, .activeEndpointDeletionWouldLeaveNoEndpoints)
        }
        XCTAssertEqual(try store.loadEndpoints(), [endpoint])
    }

    func testSetActiveEndpointIgnoresUnknownID() throws {
        let endpoint = ModelEndpointTemplate.openAI.makeEndpoint()
        let store = ModelEndpointStore(defaults: defaults)
        try store.saveEndpoints([endpoint], activeID: endpoint.id)

        try store.setActiveEndpoint(id: UUID())

        XCTAssertEqual(store.activeEndpointID(), endpoint.id)
    }

    func testConcurrentUpsertsPreserveAllEndpoints() async throws {
        let seedStore = ModelEndpointStore(defaults: defaults)
        let seed = try XCTUnwrap(seedStore.loadEndpoints().first)
        let suiteName = try XCTUnwrap(suiteName)
        let endpoints = (0..<20).map { index in
            ModelEndpoint(
                displayName: "Endpoint \(index)",
                providerKind: .openAICompatible,
                baseURL: "https://example\(index).com/v1",
                defaultModel: "model-\(index)",
                allowsEmptyAPIKey: false
            )
        }

        await withTaskGroup(of: Void.self) { group in
            for endpoint in endpoints {
                group.addTask {
                    guard let defaults = UserDefaults(suiteName: suiteName) else { return }
                    let store = ModelEndpointStore(defaults: defaults)
                    try? store.upsertEndpoint(endpoint, makeActive: false)
                }
            }
        }

        let loaded = try seedStore.loadEndpoints()
        XCTAssertEqual(Set(loaded.map(\.id)), Set(([seed] + endpoints).map(\.id)))
    }
}
