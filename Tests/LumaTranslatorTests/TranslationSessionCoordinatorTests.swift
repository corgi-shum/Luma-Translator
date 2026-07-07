import CoreGraphics
import Synchronization
import XCTest
@testable import LumaTranslatorAppCore
@testable import LumaTranslatorCore

@MainActor
final class TranslationSessionCoordinatorTests: XCTestCase {
    func testMissingModelConfigurationShowsErrorWithoutReadingPreferencesOrStartingTranslation() {
        let dependencies = makeDependencies(configurationMissing: true)

        dependencies.coordinator.start(captured: capture("Hello"))

        XCTAssertEqual(dependencies.errors.shown, [.modelSettingsIncomplete])
        XCTAssertEqual(dependencies.preferences.readCount, 0)
        XCTAssertTrue(dependencies.provider.requests.isEmpty)
        XCTAssertTrue(dependencies.panel.requests.isEmpty)
    }

    func testCapturedTextReadsOneSnapshotAndMapsEveryRequestField() async {
        let dependencies = makeDependencies()

        dependencies.coordinator.start(captured: capture("Hello"))
        await waitUntil { dependencies.provider.requests.count == 1 }

        XCTAssertEqual(dependencies.preferences.readCount, 1)
        let providerRequest = dependencies.provider.requests[0]
        XCTAssertEqual(providerRequest.text, "Hello")
        XCTAssertEqual(providerRequest.sourceLanguage, "English")
        XCTAssertEqual(providerRequest.targetLanguage, "Japanese")
        XCTAssertEqual(providerRequest.secondaryTargetLanguage, "Chinese")
        XCTAssertNil(dependencies.provider.freezeRequests[0].modelName)
        XCTAssertEqual(providerRequest.modelName, SettingsStore.Defaults.modelName)
        XCTAssertEqual(providerRequest.preserveTerms, true)
        XCTAssertEqual(providerRequest.systemPrompt, "prompt")
        XCTAssertEqual(dependencies.panel.requests.count, 1)
        XCTAssertEqual(dependencies.panel.requests[0].text, providerRequest.text)
        XCTAssertEqual(dependencies.panel.requests[0].sourceLanguage, providerRequest.sourceLanguage)
        XCTAssertEqual(dependencies.panel.requests[0].targetLanguage, providerRequest.targetLanguage)
    }

    func testFreezesRequestOnceBeforeSessionStartAndPanelResolution() async {
        let endpoint = ModelEndpoint(
            displayName: "Frozen",
            providerKind: .openAICompatible,
            baseURL: "https://frozen.example/v1",
            defaultModel: "frozen-model",
            allowsEmptyAPIKey: true
        )
        let frozen = TranslationRequest(
            text: "Hello",
            sourceLanguage: "English",
            targetLanguage: "Japanese",
            secondaryTargetLanguage: "Chinese",
            modelName: "frozen-model",
            preserveTerms: false,
            systemPrompt: "Frozen prompt",
            endpoint: endpoint
        )
        let dependencies = makeDependencies(frozenRequest: frozen)

        dependencies.coordinator.start(captured: capture("Hello"))
        await waitUntil { dependencies.provider.requests.count == 1 }

        XCTAssertEqual(dependencies.provider.freezeCount, 1)
        XCTAssertEqual(dependencies.provider.requests[0].endpoint, endpoint)
        XCTAssertEqual(dependencies.provider.requests[0].systemPrompt, "Frozen prompt")
        XCTAssertEqual(dependencies.panel.requests[0].endpoint, endpoint)
        XCTAssertEqual(dependencies.panel.requests[0].systemPrompt, "Frozen prompt")
    }

    func testResolvingProviderReceivesRawRequestWhilePanelReceivesResolvedRequest() async {
        let resolved = TranslationRequest(
            text: "Hello",
            sourceLanguage: "Detected English",
            targetLanguage: "Resolved Japanese",
            secondaryTargetLanguage: "Resolved Chinese",
            modelName: "resolved-model",
            preserveTerms: false
        )
        let dependencies = makeDependencies(resolvedRequest: resolved)

        dependencies.coordinator.start(captured: capture("Hello"))
        await waitUntil { dependencies.provider.requests.count == 1 }

        XCTAssertEqual(dependencies.provider.requests[0].sourceLanguage, "English")
        XCTAssertEqual(dependencies.provider.requests[0].targetLanguage, "Japanese")
        XCTAssertEqual(dependencies.panel.requests[0].sourceLanguage, "Detected English")
        XCTAssertEqual(dependencies.panel.requests[0].targetLanguage, "Resolved Japanese")
        XCTAssertEqual(dependencies.panel.requests[0].modelName, "resolved-model")
    }

    func testSuccessfulStartDismissesOperationErrorBeforeShowingPanel() {
        let eventRecorder = EventRecorder()
        let dependencies = makeDependencies(eventRecorder: eventRecorder)

        dependencies.coordinator.start(captured: capture("Hello"))

        XCTAssertEqual(eventRecorder.events, ["dismiss", "show"])
    }

    func testMalformedCaptureWithoutTextDoesNothing() {
        let dependencies = makeDependencies()
        let malformed = TextCaptureResult(
            text: nil,
            sourceAppName: nil,
            sourceBundleID: nil,
            source: "none",
            failureReason: nil
        )

        dependencies.coordinator.start(captured: malformed)

        XCTAssertEqual(dependencies.configuration.checkCount, 0)
        XCTAssertEqual(dependencies.preferences.readCount, 0)
        XCTAssertTrue(dependencies.provider.requests.isEmpty)
        XCTAssertTrue(dependencies.panel.requests.isEmpty)
    }

    func testSecondStartCancelsOldSessionSoOldStreamCannotLeak() async {
        let dependencies = makeDependencies()

        dependencies.coordinator.start(captured: capture("First"))
        await waitUntil { dependencies.provider.requests.count == 1 }
        dependencies.coordinator.start(captured: capture("Second"))
        await waitUntil { dependencies.provider.requests.count == 2 }

        dependencies.provider.yield(.token("stale"), to: 0)
        dependencies.provider.yield(.token("current"), to: 1)
        dependencies.provider.finish(1)

        let oldEvents = await collect(dependencies.panel.streams[0])
        let newEvents = await collect(dependencies.panel.streams[1])
        XCTAssertEqual(oldEvents, [])
        XCTAssertEqual(newEvents, [.token("current")])
        XCTAssertTrue(dependencies.provider.wasTerminated(0))
    }

    func testForwardsSuccessfulSessionCompletion() async {
        var completions: [CompletedTranslation] = []
        let dependencies = makeDependencies(
            onTranslationCompleted: { completions.append($0) }
        )
        dependencies.coordinator.start(captured: capture("Hello"))
        await waitUntil { dependencies.provider.requests.count == 1 }

        dependencies.provider.yield(.token("こんにちは"), to: 0)
        dependencies.provider.finish(0)
        _ = await collect(dependencies.panel.streams[0])

        XCTAssertEqual(completions.map(\.translatedText), ["こんにちは"])
    }

    private func makeDependencies(
        configurationMissing: Bool = false,
        resolvedRequest: TranslationRequest? = nil,
        frozenRequest: TranslationRequest? = nil,
        onTranslationCompleted: ((CompletedTranslation) -> Void)? = nil,
        eventRecorder: EventRecorder
    ) -> Dependencies {
        let preferences = CoordinatorPreferences()
        let provider = CoordinatorProvider(
            resolvedRequest: resolvedRequest,
            frozenRequest: frozenRequest
        )
        let panel = CoordinatorPanel(events: { eventRecorder.events.append($0) })
        let errors = CoordinatorErrors(events: { eventRecorder.events.append($0) })
        let configuration = CoordinatorConfiguration(missing: configurationMissing)
        let coordinator = TranslationSessionCoordinator(
            translationProvider: provider,
            translationPreferences: preferences,
            modelConfigurationChecker: configuration,
            operationErrorPresenter: errors,
            panel: panel,
            onTranslationCompleted: onTranslationCompleted
        )
        return Dependencies(
            coordinator: coordinator,
            preferences: preferences,
            provider: provider,
            panel: panel,
            errors: errors,
            configuration: configuration
        )
    }

    private func makeDependencies(
        configurationMissing: Bool = false,
        resolvedRequest: TranslationRequest? = nil,
        frozenRequest: TranslationRequest? = nil,
        onTranslationCompleted: ((CompletedTranslation) -> Void)? = nil
    ) -> Dependencies {
        return makeDependencies(
            configurationMissing: configurationMissing,
            resolvedRequest: resolvedRequest,
            frozenRequest: frozenRequest,
            onTranslationCompleted: onTranslationCompleted,
            eventRecorder: EventRecorder()
        )
    }

    private func capture(_ text: String) -> TextCaptureResult {
        .success(text: text, sourceAppName: "Notes", sourceBundleID: "notes", source: "accessibility")
    }

    private func waitUntil(_ condition: @escaping @MainActor () -> Bool) async {
        for _ in 0..<100 where !condition() {
            await Task.yield()
        }
        XCTAssertTrue(condition())
    }

    private func collect(
        _ stream: AsyncStream<TranslationStreamEvent>
    ) async -> [TranslationStreamEvent] {
        var events: [TranslationStreamEvent] = []
        for await event in stream {
            events.append(event)
        }
        return events
    }
}

@MainActor
private final class EventRecorder {
    var events: [String] = []
}

@MainActor
private struct Dependencies {
    let coordinator: TranslationSessionCoordinator
    let preferences: CoordinatorPreferences
    let provider: CoordinatorProvider
    let panel: CoordinatorPanel
    let errors: CoordinatorErrors
    let configuration: CoordinatorConfiguration
}

private final class CoordinatorPreferences: TranslationPreferencesReading {
    private let count = Mutex(0)

    var readCount: Int {
        count.withLock { $0 }
    }

    func translationSnapshot() -> TranslationPreferencesSnapshot {
        count.withLock { $0 += 1 }
        return TranslationPreferencesSnapshot(
            sourceLanguage: "English",
            primaryTargetLanguage: "Japanese",
            secondaryTargetLanguage: "Chinese",
            modelName: "model-a",
            preserveTerms: true,
            systemPrompt: "prompt"
        )
    }
}

private final class CoordinatorConfiguration: ModelConfigurationChecking {
    let missing: Bool
    private let count = Mutex(0)

    var checkCount: Int {
        count.withLock { $0 }
    }

    init(missing: Bool) {
        self.missing = missing
    }

    func activeEndpointMissingRequiredAPIKey() -> Bool {
        count.withLock { $0 += 1 }
        return missing
    }
}

@MainActor
private final class CoordinatorErrors: OperationErrorPresenting {
    private let events: (String) -> Void
    private(set) var shown: [AppOperationErrorPresentation] = []

    init(events: @escaping (String) -> Void) {
        self.events = events
    }

    func showOperationError(_ error: AppOperationErrorPresentation) {
        shown.append(error)
    }

    func dismissOperationError() {
        events("dismiss")
    }
}

@MainActor
private final class CoordinatorPanel: TranslationPanelProtocol {
    private let events: (String) -> Void
    private(set) var requests: [TranslationRequest] = []
    private(set) var streams: [AsyncStream<TranslationStreamEvent>] = []

    init(events: @escaping (String) -> Void) {
        self.events = events
    }

    func showTranslation(
        session: any TranslationSessionControlling,
        stream: AsyncStream<TranslationStreamEvent>,
        anchor: CGPoint?
    ) {
        streams.append(stream)
        requests.append(session.request)
        events("show")
    }

    func hide() {}
    func retranslateCurrentSession() {}
}

private final class CoordinatorProvider:
    TranslationProvider,
    TranslationRequestResolving,
    TranslationRequestFreezing,
    @unchecked Sendable
{
    private struct State: ~Copyable {
        var requests: [TranslationRequest] = []
        var continuations: [AsyncStream<TranslationStreamEvent>.Continuation] = []
        var terminated: Set<Int> = []
    }

    private final class Storage: @unchecked Sendable {
        let state = Mutex(State())
    }

    private let storage = Storage()
    private let resolvedRequestOverride: TranslationRequest?
    private let frozenRequestOverride: TranslationRequest?
    private(set) var freezeCount = 0
    private(set) var freezeRequests: [TranslationRequest] = []

    init(
        resolvedRequest: TranslationRequest?,
        frozenRequest: TranslationRequest? = nil
    ) {
        self.resolvedRequestOverride = resolvedRequest
        self.frozenRequestOverride = frozenRequest
    }

    var requests: [TranslationRequest] {
        storage.state.withLock { $0.requests }
    }

    func resolvedRequest(_ request: TranslationRequest) -> TranslationRequest {
        resolvedRequestOverride ?? request
    }

    func frozenRequest(_ request: TranslationRequest) -> TranslationRequest {
        freezeCount += 1
        freezeRequests.append(request)
        return frozenRequestOverride ?? request
    }

    func translate(_ request: TranslationRequest) -> AsyncStream<TranslationStreamEvent> {
        AsyncStream { continuation in
            let index = storage.state.withLock { state in
                let index = state.requests.count
                state.requests.append(request)
                state.continuations.append(continuation)
                return index
            }
            continuation.onTermination = { [storage] _ in
                storage.state.withLock { state in
                    _ = state.terminated.insert(index)
                }
            }
        }
    }

    func yield(_ event: TranslationStreamEvent, to index: Int) {
        storage.state.withLock { $0.continuations[index] }.yield(event)
    }

    func finish(_ index: Int) {
        storage.state.withLock { $0.continuations[index] }.finish()
    }

    func wasTerminated(_ index: Int) -> Bool {
        storage.state.withLock { $0.terminated.contains(index) }
    }
}
