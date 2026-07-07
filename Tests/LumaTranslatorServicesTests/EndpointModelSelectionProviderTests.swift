import XCTest
@testable import LumaTranslatorServices
import LumaTranslatorCore

final class EndpointModelSelectionProviderTests: XCTestCase {
    private var defaults: UserDefaults!
    private var suiteName: String!

    override func setUp() {
        super.setUp()
        suiteName = "EndpointModelSelectionProviderTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        suiteName = nil
        super.tearDown()
    }

    func testMenuStateUsesActiveEndpointDefaultModelAndCachedCandidates() throws {
        var endpoint = ModelEndpointTemplate.openAI.makeEndpoint()
        endpoint.defaultModel = "gpt-4.1"
        endpoint.cachedModels = ["gpt-4.1-mini", "gpt-4.1"]
        let store = ModelEndpointStore(defaults: defaults)
        try store.saveEndpoints([endpoint], activeID: endpoint.id)
        let provider = EndpointModelSelectionProvider(endpointStore: store)

        let state = provider.modelMenuState()

        XCTAssertEqual(state.currentModelName, "gpt-4.1")
        XCTAssertEqual(state.candidateModelNames, ["gpt-4.1", "gpt-4.1-mini"])
    }

    func testMenuStateFallsBackWhenEndpointCannotLoad() {
        let provider = EndpointModelSelectionProvider(endpointStore: ThrowingEndpointModelSelectingStore())

        let state = provider.modelMenuState()

        XCTAssertEqual(state.currentModelName, SettingsStore.Defaults.modelName)
        XCTAssertEqual(state.candidateModelNames, [SettingsStore.Defaults.modelName])
    }

    func testSelectModelUpdatesActiveEndpointDefaultModel() throws {
        var endpoint = ModelEndpointTemplate.openAI.makeEndpoint()
        endpoint.defaultModel = "gpt-4.1"
        let store = ModelEndpointStore(defaults: defaults)
        try store.saveEndpoints([endpoint], activeID: endpoint.id)
        let provider = EndpointModelSelectionProvider(endpointStore: store)

        let didChange = try provider.selectModel(named: "gpt-4.1-mini")

        XCTAssertTrue(didChange)
        XCTAssertEqual(try store.activeEndpoint().defaultModel, "gpt-4.1-mini")
    }

    func testSelectSameModelReturnsFalseAndDoesNotRewriteEndpoint() throws {
        var endpoint = ModelEndpointTemplate.openAI.makeEndpoint()
        endpoint.defaultModel = "gpt-4.1"
        let originalUpdatedAt = endpoint.updatedAt
        let store = ModelEndpointStore(defaults: defaults)
        try store.saveEndpoints([endpoint], activeID: endpoint.id)
        let provider = EndpointModelSelectionProvider(endpointStore: store)

        let didChange = try provider.selectModel(named: "gpt-4.1")

        XCTAssertFalse(didChange)
        XCTAssertEqual(try store.activeEndpoint().updatedAt, originalUpdatedAt)
    }

    func testSelectBlankModelReturnsFalse() throws {
        let endpoint = ModelEndpointTemplate.openAI.makeEndpoint()
        let store = ModelEndpointStore(defaults: defaults)
        try store.saveEndpoints([endpoint], activeID: endpoint.id)
        let provider = EndpointModelSelectionProvider(endpointStore: store)

        let didChange = try provider.selectModel(named: "  ")

        XCTAssertFalse(didChange)
        XCTAssertEqual(try store.activeEndpoint().defaultModel, endpoint.defaultModel)
    }
}

private final class ThrowingEndpointModelSelectingStore: EndpointModelSelectingStore {
    func activeEndpoint() throws -> ModelEndpoint {
        throw CocoaError(.fileReadCorruptFile)
    }

    func upsertEndpoint(_ endpoint: ModelEndpoint, makeActive: Bool) throws {
        XCTFail("upsertEndpoint should not be called")
    }
}
