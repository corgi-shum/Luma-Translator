import Foundation
import Synchronization
import XCTest
@testable import LumaTranslatorAppCore
@testable import LumaTranslatorCore

@MainActor
final class TranslationSessionTests: XCTestCase {
    func testChangingTargetLanguageReturnsNewSnapshotAndPreservesOtherFields() {
        let original = makeSnapshot()

        let changed = original.changingTargetLanguage(to: "French")

        XCTAssertEqual(original, makeSnapshot())
        XCTAssertEqual(changed.text, original.text)
        XCTAssertEqual(changed.sourceLanguage, original.sourceLanguage)
        XCTAssertEqual(changed.targetLanguage, "French")
        XCTAssertEqual(changed.secondaryTargetLanguage, original.secondaryTargetLanguage)
        XCTAssertEqual(changed.modelName, original.modelName)
        XCTAssertEqual(changed.preserveTerms, original.preserveTerms)
    }

    func testChangingModelReturnsNewSnapshotAndPreservesOtherFields() {
        let original = makeSnapshot()

        let changed = original.changingModel(to: "model-b")

        XCTAssertEqual(original, makeSnapshot())
        XCTAssertEqual(changed.text, original.text)
        XCTAssertEqual(changed.sourceLanguage, original.sourceLanguage)
        XCTAssertEqual(changed.targetLanguage, original.targetLanguage)
        XCTAssertEqual(changed.secondaryTargetLanguage, original.secondaryTargetLanguage)
        XCTAssertEqual(changed.modelName, "model-b")
        XCTAssertEqual(changed.preserveTerms, original.preserveTerms)
    }

    func testRequestMapsEverySnapshotField() {
        let request = makeSnapshot().request

        XCTAssertEqual(request.text, "Hello")
        XCTAssertEqual(request.sourceLanguage, "English")
        XCTAssertEqual(request.targetLanguage, "Japanese")
        XCTAssertEqual(request.secondaryTargetLanguage, "Chinese")
        XCTAssertEqual(request.modelName, "model-a")
        XCTAssertEqual(request.preserveTerms, true)
        XCTAssertEqual(request.systemPrompt, "Frozen prompt")
        XCTAssertEqual(request.endpoint, frozenEndpoint)
    }

    func testStartAndRetrySendCurrentSnapshotRequest() async {
        let provider = RecordingSessionTranslationProvider()
        let session = TranslationSession(snapshot: makeSnapshot(), provider: provider)

        let first = session.start()
        await waitForRequestCount(1, provider: provider)
        let second = session.retry()
        await waitForRequestCount(2, provider: provider)
        _ = (first, second)

        XCTAssertEqual(provider.requests().map(\.targetLanguage), ["Japanese", "Japanese"])
        XCTAssertEqual(provider.requests().map(\.modelName), ["model-a", "model-a"])
    }

    func testChangeTargetLanguageUpdatesSnapshotAndStartsNewRequest() async {
        let provider = RecordingSessionTranslationProvider()
        let session = TranslationSession(snapshot: makeSnapshot(), provider: provider)

        let stream = session.changeTargetLanguage(to: "French")
        await waitForRequestCount(1, provider: provider)
        _ = stream

        XCTAssertEqual(session.snapshot.targetLanguage, "French")
        XCTAssertEqual(provider.requests().last?.targetLanguage, "French")
    }

    func testChangeModelUpdatesSnapshotAndStartsNewRequest() async {
        let provider = RecordingSessionTranslationProvider()
        let selector = StubSessionModelSelector(result: .success(true))
        let session = TranslationSession(
            snapshot: makeSnapshot(),
            provider: provider,
            modelSelectionProvider: selector
        )

        let stream = session.changeModel(to: "model-b")
        await waitForRequestCount(1, provider: provider)
        _ = stream

        XCTAssertEqual(session.snapshot.modelName, "model-b")
        XCTAssertEqual(provider.requests().last?.modelName, "model-b")
        XCTAssertEqual(selector.selectedModels, ["model-b"])
    }

    func testChangeTargetLanguagePersistsBeforeStartingNewRequest() async {
        let provider = RecordingSessionTranslationProvider()
        let writer = RecordingSessionPreferencesWriter()
        let session = TranslationSession(
            snapshot: makeSnapshot(),
            provider: provider,
            targetLanguageWriter: writer
        )

        _ = session.changeTargetLanguage(to: "French")
        await waitForRequestCount(1, provider: provider)

        XCTAssertEqual(writer.languages, ["French"])
        XCTAssertEqual(provider.requests().last?.targetLanguage, "French")
    }

    func testChangeModelNoChangeLeavesSnapshotAndDoesNotStartRequest() {
        let provider = RecordingSessionTranslationProvider()
        let selector = StubSessionModelSelector(result: .success(false))
        let session = TranslationSession(
            snapshot: makeSnapshot(),
            provider: provider,
            modelSelectionProvider: selector
        )

        let stream = session.changeModel(to: "model-b")

        XCTAssertNil(stream)
        XCTAssertEqual(session.snapshot.modelName, "model-a")
        XCTAssertTrue(provider.requests().isEmpty)
    }

    func testChangeModelErrorLeavesSnapshotAndDoesNotStartRequest() {
        let provider = RecordingSessionTranslationProvider()
        let selector = StubSessionModelSelector(result: .failure(SessionTestError.failed))
        let session = TranslationSession(
            snapshot: makeSnapshot(),
            provider: provider,
            modelSelectionProvider: selector
        )

        let stream = session.changeModel(to: "model-b")

        XCTAssertNil(stream)
        XCTAssertEqual(session.snapshot.modelName, "model-a")
        XCTAssertTrue(provider.requests().isEmpty)
    }

    func testCancelTerminatesBridgeWithoutSynthesizingFailure() async {
        let provider = RecordingSessionTranslationProvider()
        let session = TranslationSession(snapshot: makeSnapshot(), provider: provider)
        let stream = session.start()
        await waitForRequestCount(1, provider: provider)

        session.cancel()
        let events = await collect(stream)

        XCTAssertEqual(events, [])
        await waitForTermination(0, provider: provider)
        XCTAssertTrue(provider.wasTerminated(0))
    }

    func testOldStreamCannotLeakEventsAfterNewStart() async {
        let provider = RecordingSessionTranslationProvider()
        let session = TranslationSession(snapshot: makeSnapshot(), provider: provider)
        let oldStream = session.start()
        await waitForRequestCount(1, provider: provider)
        let newStream = session.retry()
        await waitForRequestCount(2, provider: provider)

        provider.yield(.token("stale"), to: 0)
        provider.yield(.token("current"), to: 1)
        provider.finish(1)

        let oldEvents = await collect(oldStream)
        let newEvents = await collect(newStream)
        XCTAssertEqual(oldEvents, [])
        XCTAssertEqual(newEvents, [.token("current")])
    }

    func testTerminatingOldConsumerDoesNotCancelNewGeneration() async {
        let provider = RecordingSessionTranslationProvider()
        let session = TranslationSession(snapshot: makeSnapshot(), provider: provider)
        var oldStream: AsyncStream<TranslationStreamEvent>? = session.start()
        await waitForRequestCount(1, provider: provider)
        let newStream = session.retry()
        await waitForRequestCount(2, provider: provider)

        oldStream = nil
        await Task.yield()
        provider.yield(.token("current"), to: 1)
        provider.finish(1)

        XCTAssertNil(oldStream)
        let events = await collect(newStream)
        XCTAssertEqual(events, [.token("current")])
    }

    func testSuccessfulCurrentGenerationReportsCompletedTranslationOnce() async {
        let provider = RecordingSessionTranslationProvider()
        var completions: [CompletedTranslation] = []
        let session = TranslationSession(
            snapshot: makeSnapshot(),
            provider: provider,
            onTranslationCompleted: { completions.append($0) }
        )
        let stream = session.start()
        await waitForRequestCount(1, provider: provider)

        provider.yield(.token("Kon"), to: 0)
        provider.yield(.token("nichiwa"), to: 0)
        provider.finish(0)
        _ = await collect(stream)

        XCTAssertEqual(
            completions,
            [
                CompletedTranslation(
                    originalText: "Hello",
                    translatedText: "Konnichiwa",
                    sourceLanguage: "English",
                    targetLanguage: "Japanese",
                    modelName: "model-a",
                    provider: "Frozen"
                )
            ]
        )
    }

    func testFailedAndEmptyTranslationsDoNotReportCompletion() async {
        let provider = RecordingSessionTranslationProvider()
        var completions: [CompletedTranslation] = []
        let session = TranslationSession(
            snapshot: makeSnapshot(),
            provider: provider,
            onTranslationCompleted: { completions.append($0) }
        )
        let failedStream = session.start()
        await waitForRequestCount(1, provider: provider)
        provider.yield(
            .failed(TranslationErrorPresentation(messageKey: "failed")),
            to: 0
        )
        provider.finish(0)
        _ = await collect(failedStream)

        let emptyStream = session.retry()
        await waitForRequestCount(2, provider: provider)
        provider.finish(1)
        _ = await collect(emptyStream)

        XCTAssertTrue(completions.isEmpty)
    }

    func testCancelledAndSupersededGenerationsDoNotReportCompletion() async {
        let provider = RecordingSessionTranslationProvider()
        var completions: [CompletedTranslation] = []
        let session = TranslationSession(
            snapshot: makeSnapshot(),
            provider: provider,
            onTranslationCompleted: { completions.append($0) }
        )
        let oldStream = session.start()
        await waitForRequestCount(1, provider: provider)
        provider.yield(.token("Old"), to: 0)

        let currentStream = session.retry()
        await waitForRequestCount(2, provider: provider)
        provider.yield(.token("Current"), to: 1)
        provider.finish(1)
        _ = await collect(oldStream)
        _ = await collect(currentStream)

        XCTAssertEqual(completions.map(\.translatedText), ["Current"])
    }

    func testEachSuccessfulRetryReportsASeparateCompletion() async {
        let provider = RecordingSessionTranslationProvider()
        var completions: [CompletedTranslation] = []
        let session = TranslationSession(
            snapshot: makeSnapshot(),
            provider: provider,
            onTranslationCompleted: { completions.append($0) }
        )

        let firstStream = session.start()
        await waitForRequestCount(1, provider: provider)
        provider.yield(.token("First"), to: 0)
        provider.finish(0)
        _ = await collect(firstStream)

        let retryStream = session.retry()
        await waitForRequestCount(2, provider: provider)
        provider.yield(.token("Second"), to: 1)
        provider.finish(1)
        _ = await collect(retryStream)

        XCTAssertEqual(completions.map(\.translatedText), ["First", "Second"])
    }

    private func makeSnapshot() -> TranslationSessionSnapshot {
        TranslationSessionSnapshot(
            text: "Hello",
            sourceLanguage: "English",
            targetLanguage: "Japanese",
            secondaryTargetLanguage: "Chinese",
            modelName: "model-a",
            preserveTerms: true,
            systemPrompt: "Frozen prompt",
            endpoint: frozenEndpoint
        )
    }

    private var frozenEndpoint: ModelEndpoint {
        ModelEndpoint(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!,
            displayName: "Frozen",
            providerKind: .openAICompatible,
            baseURL: "https://frozen.example/v1",
            defaultModel: "model-a",
            allowsEmptyAPIKey: true,
            createdAt: Date(timeIntervalSince1970: 0),
            updatedAt: Date(timeIntervalSince1970: 0)
        )
    }

    private func waitForRequestCount(
        _ count: Int,
        provider: RecordingSessionTranslationProvider
    ) async {
        for _ in 0..<100 where provider.requests().count < count {
            await Task.yield()
        }
        XCTAssertEqual(provider.requests().count, count)
    }

    private func waitForTermination(
        _ index: Int,
        provider: RecordingSessionTranslationProvider
    ) async {
        for _ in 0..<100 where !provider.wasTerminated(index) {
            await Task.yield()
        }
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

private final class RecordingSessionPreferencesWriter: TranslationPreferencesWriting, @unchecked Sendable {
    private(set) var languages: [String] = []
    func setPrimaryTargetLanguage(_ language: String) { languages.append(language) }
}

private enum SessionTestError: Error {
    case failed
}

private final class StubSessionModelSelector: TranslationModelSelectionProviding {
    let result: Result<Bool, Error>
    private(set) var selectedModels: [String] = []
    init(result: Result<Bool, Error>) { self.result = result }
    func modelMenuState() -> TranslationModelMenuState {
        TranslationModelMenuState(currentModelName: "model-a", candidateModelNames: ["model-b"])
    }
    func selectModel(named modelName: String) throws -> Bool {
        selectedModels.append(modelName)
        return try result.get()
    }
}

private final class RecordingSessionTranslationProvider: TranslationProvider {
    private struct State: ~Copyable {
        var requests: [TranslationRequest] = []
        var continuations: [AsyncStream<TranslationStreamEvent>.Continuation] = []
        var terminatedIndices: Set<Int> = []
    }

    private final class Storage: @unchecked Sendable {
        let state = Mutex(State())
    }

    private let storage = Storage()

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
                    _ = state.terminatedIndices.insert(index)
                }
            }
        }
    }

    func requests() -> [TranslationRequest] {
        storage.state.withLock { $0.requests }
    }

    func yield(_ event: TranslationStreamEvent, to index: Int) {
        let continuation = storage.state.withLock { $0.continuations[index] }
        continuation.yield(event)
    }

    func finish(_ index: Int) {
        let continuation = storage.state.withLock { $0.continuations[index] }
        continuation.finish()
    }

    func wasTerminated(_ index: Int) -> Bool {
        storage.state.withLock { $0.terminatedIndices.contains(index) }
    }
}
